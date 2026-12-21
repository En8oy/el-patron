import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/sync_store.dart';
import 'sync_api.dart';

/// Whether [error] of a [SupabaseClient] means that the server was not reached.
bool isOffline(Object error) => switch (error) {
  TimeoutException() || ClientException() || IOException() => true,
  // Of the session: without a status there was no answer.
  AuthRetryableFetchException(:final statusCode) => statusCode == null,
  _ => false,
};

/// Whether [error] of a server function means that the account of the session
/// no longer exists.
bool isAccountDeleted(Object error) =>
    error is PostgrestException &&
    error.code == 'PT401' &&
    error.message == 'unknown_person';

/// Whether [error] of [requestAs] means that the session ended.
bool isSessionRefused(Object error) => switch (error) {
  SessionEnded() => true,
  // The client only gives the HTTP status when the body has no code.
  PostgrestException(code: '401' || 'PT401' || 'PGRST301' || 'PGRST302') =>
    !isAccountDeleted(error),
  // Of renewing the session.
  AuthException() => error is! AuthRetryableFetchException,
  _ => false,
};

/// Sends a request to a server function with the session of [person], and only
/// theirs. Without it, throws [SessionEnded].
///
/// [send] gets the value of the header `Authorization`. When the server finds
/// the token expired it is called again with a new one: with a clock that is
/// behind, the client renews it too late.
Future<T> requestAs<T>(
  SupabaseClient client,
  String? person,
  Future<T> Function(String authorization) send,
) async {
  // Renewing it takes a while, in which another person may sign in. So the
  // session is checked last, and the request carries that one.
  Future<String> token() async {
    final session = await client.auth.getSession();
    if (session == null || session.user.id != person) {
      throw const SessionEnded();
    }
    return session.accessToken;
  }

  final first = await token();
  try {
    return await send('Bearer $first');
  } on PostgrestException catch (error) {
    if (error.code != 'PGRST303') rethrow;
  }
  // Unless something else renewed it meanwhile.
  if (client.auth.currentSession?.accessToken == first) {
    await client.auth.refreshSession();
  }
  return send('Bearer ${await token()}');
}

/// The server functions, for the person signed in to the client.
class SupabaseSyncApi implements SyncApi {
  /// [owner] gives the id of whose the data of this device is. A session of
  /// anyone else counts as ended.
  SupabaseSyncApi(
    this._client, {
    this._owner,
    this._timeout = const Duration(seconds: 30),
  });

  final SupabaseClient _client;
  final Future<String?> Function()? _owner;
  final Duration _timeout;

  late final _changes = _AccountChanges(_client);

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<SyncRows> push(SyncRows changes) =>
      _call('push_changes', {'p_changes': changes}, _toRows);

  @override
  Future<Pulled> pull(int since) => _call(
    'pull_changes',
    {'p_since': since},
    (answer) => Pulled(
      rows: _toRows(answer['rows'] as Map<String, dynamic>),
      revision: answer['revision'] as int,
      more: answer['more'] as bool,
      now: DateTime.parse(answer['now'] as String),
    ),
  );

  Future<T> _call<T>(
    String function,
    Map<String, dynamic> params,
    T Function(Map<String, dynamic> answer) read,
  ) async {
    final abort = Completer<void>();
    try {
      return read(
        await _request(function, params, abort.future)
        // Of all of it, also of renewing the session.
        .timeout(_timeout),
      );
    } on SyncFailure {
      rethrow;
    } catch (error, stack) {
      if (error is TimeoutException) abort.complete();
      Error.throwWithStackTrace(_toFailure(error), stack);
    }
  }

  Future<Map<String, dynamic>> _request(
    String function,
    Map<String, dynamic> params,
    Future<void> abort,
  ) async {
    // Without a session the request would go as nobody, to be refused.
    final person = _client.auth.currentSession?.user.id;
    if (person == null) throw const SessionEnded();
    return requestAs(
      _client,
      _owner == null ? person : await _owner(),
      (authorization) => _client
          .rpc<Map<String, dynamic>>(
            function,
            params: {'p_version': dataVersion, ...params},
          )
          .setHeader('Authorization', authorization)
          .abortSignal(abort),
    );
  }

  SyncFailure _toFailure(Object error) => switch (error) {
    _ when isOffline(error) => const Offline(),
    _ when isAccountDeleted(error) => const AccountDeleted(),
    _ when isSessionRefused(error) => const SessionEnded(),
    // The session ended on the way, so it went as nobody.
    PostgrestException(code: '42501')
        when _client.auth.currentSession == null =>
      const SessionEnded(),
    PostgrestException(code: '426' || 'PT426') => const AppTooOld(),
    _ => ServerFailure(error),
  };

  static SyncRows _toRows(Map<String, dynamic> answer) => {
    for (final MapEntry(key: table, value: rows) in answer.entries)
      table: List<SyncRow>.from(rows as List),
  };
}

const _firstRejoin = Duration(seconds: 5);
const _longestRejoin = Duration(minutes: 1);

/// Listens with Realtime to the row of the account, whose number moves with
/// each change, while someone listens to [stream].
///
/// The client connects again by itself when the connection is lost. It does not
/// come back when the server refuses or closes the channel, as with an expired
/// token: then this opens another one.
class _AccountChanges {
  _AccountChanges(this._client);

  final SupabaseClient _client;

  late final _controller = StreamController<void>.broadcast(
    onListen: _join,
    onCancel: _leave,
  );

  Stream<void> get stream => _controller.stream;

  RealtimeChannel? _channel;

  /// Moves when the channel changes or is left, to ignore what comes late from
  /// the one before.
  int _turn = 0;

  /// Whether the server is telling the changes.
  bool _live = false;
  int _failures = 0;
  Timer? _rejoin;

  Future<void> _join() async {
    _drop();
    final turn = _turn;
    try {
      // Renews the token if it expired.
      final session = await _client.auth.getSession();
      if (turn != _turn) return;
      if (session == null) return _joinLater();
      await _client.realtime.setAuth(session.accessToken);
      if (turn != _turn) return;

      final user = session.user.id;
      // A name of its own: the client closes a channel with a repeated one.
      final channel = _channel = _client.channel('account-$user-$turn');
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'accounts',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: user,
            ),
            callback: (_) {
              if (turn == _turn) _controller.add(null);
            },
          )
          .onSystemEvents((payload) {
            if (turn == _turn) _onSystem(payload);
          })
          .subscribe((status, _) {
            // Joining is not listening yet: _onSystem tells that.
            if (turn != _turn || status == RealtimeSubscribeStatus.subscribed) {
              return;
            }
            _live = false;
            _joinLater();
          });
    } catch (_) {
      // Listening is a help: without it the other triggers are left.
      if (turn == _turn) _joinLater();
    }
  }

  void _onSystem(dynamic payload) {
    if (payload case {'extension': 'postgres_changes', 'status': 'ok'}) {
      _live = true;
      _failures = 0;
      _rejoin?.cancel();
      // What moved until now was not told.
      _controller.add(null);
    }
  }

  void _joinLater() {
    if (_rejoin?.isActive ?? false) return;
    var delay = _firstRejoin * (1 << _failures.clamp(0, 10));
    if (delay > _longestRejoin) delay = _longestRejoin;
    _failures++;
    _rejoin = Timer(delay, () {
      if (_live) return;
      if (_channel != null && !_client.realtime.isConnected) {
        // The client is on it, and joins the channel again when it connects.
        _joinLater();
      } else {
        unawaited(_join());
      }
    });
  }

  void _leave() {
    _drop();
    _failures = 0;
  }

  void _drop() {
    _turn++;
    _live = false;
    _rejoin?.cancel();
    final channel = _channel;
    _channel = null;
    // Without waiting: it may take as long as the network does.
    if (channel != null) unawaited(_client.removeChannel(channel));
  }
}
