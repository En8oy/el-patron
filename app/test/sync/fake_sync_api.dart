import 'dart:async';
import 'dart:convert';

import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/sync/sync_api.dart';

/// The account of one person on the server, with the rules of push_changes and
/// pull_changes.
class FakeServer {
  FakeServer({this.now = DateTime.now, this.pageSize = 500});

  DateTime Function() now;
  int pageSize;
  int revision = 0;

  final _rows = <String, Map<String, ({int revision, SyncRow row})>>{
    for (final table in SyncStore.syncedTables) table: {},
  };
  final _changes = StreamController<void>.broadcast(sync: true);

  SyncRow? row(String table, String id) => _rows[table]![id]?.row;

  SyncRows push(SyncRows changes) {
    // As the server refuses a request over its limits, with 22023.
    final count = changes.values.fold(0, (sum, rows) => sum + rows.length);
    if (count > maxRowsPerPush) {
      throw ServerFailure(StateError('too many rows in one request: $count'));
    }
    final time = now().toUtc();
    final next = revision + 1;
    var stored = false;
    final back = <String, List<SyncRow>>{};
    for (final MapEntry(key: table, value: rows) in changes.entries) {
      for (final sent in rows) {
        final id = sent['id']! as String;
        final current = row(table, id);
        final merged = {...?current, ...sent};
        final updated = _notAfter(time, merged['updated_at'])!;
        final deleted = _notAfter(time, merged['deleted_at']);
        merged['updated_at'] = _text(updated);
        merged['deleted_at'] = _text(deleted);
        final before = _moment(current?['updated_at']);

        final bool store;
        if (before == null) {
          store = true;
        } else if (current!['deleted_at'] != null) {
          store = false;
        } else if (deleted != null) {
          store = true;
          if (before.isAfter(updated)) merged['updated_at'] = _text(before);
        } else {
          store = updated.isAfter(before);
        }
        if (store) {
          _rows[table]![id] = (revision: next, row: merged);
          stored = true;
        }
        final kept = store ? merged : current!;
        if (sent.keys.any((key) => !_same(key, kept[key], sent[key]))) {
          back.putIfAbsent(table, () => []).add(kept);
        }
      }
    }
    if (stored) {
      revision = next;
      _changes.add(null);
    }
    return back;
  }

  Pulled pull(int since) {
    final revisions = [
      for (final ofTable in _rows.values)
        for (final stored in ofTable.values)
          if (stored.revision > since) stored.revision,
    ]..sort();
    final last = revisions.isEmpty
        ? since
        : revisions[revisions.length < pageSize
              ? revisions.length - 1
              : pageSize - 1];
    return Pulled(
      rows: {
        for (final MapEntry(key: table, value: ofTable) in _rows.entries)
          table: [
            for (final stored in ofTable.values)
              if (stored.revision > since && stored.revision <= last)
                stored.row,
          ],
      },
      revision: last,
      more: revisions.isNotEmpty && revisions.last > last,
      now: now().toUtc(),
    );
  }

  static DateTime? _moment(Object? text) =>
      text == null ? null : DateTime.parse(text as String).toUtc();

  /// As Postgres writes it.
  static String? _text(DateTime? time) =>
      time?.toUtc().toIso8601String().replaceFirst('Z', '+00:00');

  static DateTime? _notAfter(DateTime limit, Object? text) {
    final time = _moment(text);
    return time != null && time.isAfter(limit) ? limit : time;
  }

  static bool _same(String key, Object? a, Object? b) =>
      key.endsWith('_at') ? _moment(a) == _moment(b) : a == b;
}

/// One device in front of a [FakeServer].
class FakeSyncApi implements SyncApi {
  FakeSyncApi(this.server);

  final FakeServer server;

  /// What was sent, also when the request or its answer was lost.
  final pushes = <SyncRows>[];
  int pulls = 0;

  /// Thrown instead of reaching the server, while it is not null.
  Object? failure;

  /// How many of the next pushes are stored but lose their answer.
  int answersToLose = 0;

  /// Run around each request: on its way there, and on its way back.
  Future<void> Function()? beforePush, afterPush, beforePull, afterPull;

  @override
  Future<SyncRows> push(SyncRows changes) async {
    pushes.add(changes);
    await beforePush?.call();
    if (failure case final failure?) throw failure;
    final back = server.push(_travel(changes));
    await afterPush?.call();
    if (answersToLose > 0) {
      answersToLose--;
      throw const Offline();
    }
    return _travel(back);
  }

  @override
  Future<Pulled> pull(int since) async {
    pulls++;
    await beforePull?.call();
    if (failure case final failure?) throw failure;
    final page = server.pull(since);
    await afterPull?.call();
    return Pulled(
      rows: _travel(page.rows),
      revision: page.revision,
      more: page.more,
      now: page.now,
    );
  }

  /// Whether nothing is told when the server changes.
  bool silent = false;

  @override
  Stream<void> get changes =>
      silent ? const Stream.empty() : server._changes.stream;

  /// Copies [rows] as JSON does.
  static SyncRows _travel(SyncRows rows) => {
    for (final MapEntry(:key, :value)
        in (jsonDecode(jsonEncode(rows)) as Map<String, dynamic>).entries)
      key: List<SyncRow>.from(value as List),
  };
}
