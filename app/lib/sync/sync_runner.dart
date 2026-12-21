import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../data/sync_store.dart';
import 'sync_api.dart';
import 'sync_engine.dart';

/// How the sync is going, for the person.
@immutable
sealed class SyncStatus {
  const SyncStatus();
}

/// Everything is up to date since [at], or since an unknown time when null.
class Synced extends SyncStatus {
  const Synced(this.at);

  final DateTime? at;

  @override
  bool operator ==(Object other) => other is Synced && other.at == at;

  @override
  int get hashCode => Object.hash(Synced, at);
}

class Syncing extends SyncStatus {
  const Syncing();
}

/// The server cannot be reached and [pending] changes wait.
class WaitingForInternet extends SyncStatus {
  const WaitingForInternet(this.pending);

  final int pending;

  @override
  bool operator ==(Object other) =>
      other is WaitingForInternet && other.pending == pending;

  @override
  int get hashCode => Object.hash(WaitingForInternet, pending);
}

class SignInAgain extends SyncStatus {
  const SignInAgain({this.accountDeleted = false});

  /// Whether the server said that the account no longer exists.
  final bool accountDeleted;

  @override
  bool operator ==(Object other) =>
      other is SignInAgain && other.accountDeleted == accountDeleted;

  @override
  int get hashCode => Object.hash(SignInAgain, accountDeleted);
}

class UpdateApp extends SyncStatus {
  const UpdateApp();
}

/// It failed for another reason, and will be tried again.
class SyncFailed extends SyncStatus {
  const SyncFailed();
}

const _firstRetry = Duration(seconds: 5);
const _longestRetry = Duration(minutes: 5);

/// Decides when to sync: at the start, after the changes, when something moves
/// on the server, when the app returns to the foreground, and after a failure.
class SyncRunner {
  /// [settle] is how long the person has to be without changes before they are
  /// sent. [repair] is the one of [SyncEngine].
  SyncRunner(
    this._store,
    this._api, {
    this._settle = const Duration(seconds: 3),
    this._repair,
  });

  final SyncStore _store;
  final SyncApi _api;
  final Duration _settle;
  final Future<bool> Function()? _repair;

  final _status = ValueNotifier<SyncStatus>(const Synced(null));
  _Session? _session;
  Future<void> _stopped = Future.value();

  /// [Synced] without a time while it is stopped.
  ValueListenable<SyncStatus> get status => _status;

  /// Syncs now, and from now on by itself. When it was already started, it only
  /// syncs now, also after [SessionEnded] or [AppTooOld].
  void start() {
    final session = _session ??= _Session(this);
    unawaited(session.syncNow());
  }

  /// Syncs all that was saved until now. Completes when it ends, well or not:
  /// [status] tells. Does nothing while it is stopped.
  Future<void> syncNow() async => _session?.syncNow();

  /// Completes when nothing is running and nothing else will be written, without
  /// waiting for the network.
  Future<void> stop() {
    if (_session case final session?) {
      _session = null;
      _status.value = const Synced(null);
      _stopped = Future.wait([_stopped, session.close()]);
    }
    return _stopped;
  }
}

/// What happens between a start and its stop.
class _Session {
  _Session(this._runner)
    : _engine = SyncEngine(
        _runner._store,
        _runner._api,
        repair: _runner._repair,
      ) {
    _pendingChanges = _runner._store.watchPending().listen(
      _onPending,
      // A sync finds the same error, and tells it.
      onError: (_) {},
    );
    _serverChanges = _runner._api.changes.listen(
      (_) {
        if (!_unsettled) _onTrigger();
      },
      // The other triggers still work.
      onError: (_) {},
    );
    _lifecycle = AppLifecycleListener(onResume: _onTrigger);
  }

  final SyncRunner _runner;
  final SyncEngine _engine;
  late final StreamSubscription<int> _pendingChanges;
  late final StreamSubscription<void> _serverChanges;
  late final AppLifecycleListener _lifecycle;

  bool _closed = false;

  /// Whether only the person can make it sync again.
  bool _blocked = false;

  Future<void>? _running;

  /// Whether something asked for a sync while one was running, which may have
  /// come too late for it.
  bool _again = false;

  /// The same, when it was the person: they may have just signed in, so a
  /// failure of the one running does not count.
  bool _asked = false;

  /// Whether the last sync left repairs without end. What it sends and changes
  /// itself would start another at once, so those wait for the retry.
  bool _unsettled = false;

  /// How many rows wait, once known.
  int? _pending;
  Timer? _settling;
  Timer? _retry;
  int _failures = 0;

  Future<void> syncNow() {
    _blocked = false;
    _asked = true;
    return _sync();
  }

  Future<void> close() async {
    _closed = true;
    _engine.stop();
    _settling?.cancel();
    _retry?.cancel();
    _lifecycle.dispose();
    // They write nothing, and the second may wait for the network.
    unawaited(_pendingChanges.cancel());
    unawaited(_serverChanges.cancel());
    await _running;
  }

  void _onTrigger() {
    if (!_closed && !_blocked) unawaited(_sync());
  }

  void _onPending(int count) {
    final before = _pending;
    _pending = count;
    if (_runner.status.value is WaitingForInternet) {
      _show(WaitingForInternet(count));
    }
    if (count == 0) {
      _settling?.cancel();
    } else if (before != null) {
      // The first number is no change: the sync of the start takes those.
      _waitToSettle();
    }
  }

  void _waitToSettle() {
    _settling?.cancel();
    if (_closed || _blocked || _unsettled) return;
    _settling = Timer(_runner._settle, () {
      // The one running looks at what is left when it ends.
      if (_running == null) _onTrigger();
    });
  }

  Future<void> _sync() {
    if (_closed) return Future.value();
    _settling?.cancel();
    _retry?.cancel();
    if (_running case final running?) {
      _again = true;
      return running;
    }
    return _running = _run();
  }

  /// Syncs until nobody asked for more, and tells how it ended.
  Future<void> _run() async {
    _show(const Syncing());
    SyncStatus status;
    do {
      _again = _asked = false;
      _unsettled = false;
      status = await _syncOnce();
    } while (!_closed && _isNeededAfter(status));
    // Before telling it: who listens may ask for another.
    _running = null;
    if (_closed) return;
    switch (status) {
      case Synced():
        _failures = 0;
        final settling = _settling?.isActive ?? false;
        if ((_pending ?? 0) > 0 && !settling) _waitToSettle();
      case SignInAgain() || UpdateApp():
        _blocked = true;
        _settling?.cancel();
      case _:
        _retryLater();
    }
    _show(status);
  }

  /// Whether what was asked during a sync that ended in [status] needs another.
  /// After the other failures, the retry takes it.
  bool _isNeededAfter(SyncStatus status) => switch (status) {
    Synced() => _again || _asked,
    SignInAgain() || UpdateApp() => _asked,
    _ => false,
  };

  Future<SyncStatus> _syncOnce() async {
    try {
      try {
        await _engine.sync();
        if (_closed) return const Synced(null);
        return Synced(await _runner._store.lastSync());
      } on Offline {
        if (_closed) return const Synced(null);
        return WaitingForInternet(await _runner._store.pending());
      }
    } on SessionEnded {
      return const SignInAgain();
    } on AccountDeleted {
      return const SignInAgain(accountDeleted: true);
    } on AppTooOld {
      return const UpdateApp();
    } catch (error, stack) {
      // Of the server, or of the database of this device.
      final cause = error is ServerFailure ? error.cause : error;
      _unsettled = cause is RepairsUnsettled;
      log('The sync failed', name: 'sync', error: cause, stackTrace: stack);
      return const SyncFailed();
    }
  }

  void _retryLater() {
    // The retry takes the changes made during the sync that failed.
    _settling?.cancel();
    var delay = _firstRetry * (1 << _failures.clamp(0, 10));
    if (delay > _longestRetry) delay = _longestRetry;
    _failures++;
    _retry = Timer(delay, _onTrigger);
  }

  void _show(SyncStatus status) {
    if (!_closed) _runner._status.value = status;
  }
}
