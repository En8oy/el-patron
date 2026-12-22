import 'dart:collection';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import 'database.dart';

/// A row as it travels: the SQL names of its columns and their raw values, with
/// the times as text.
typedef SyncRow = Map<String, Object?>;

/// Rows by the SQL name of their table.
typedef SyncRows = Map<String, List<SyncRow>>;

const _revision = 'revision';
const _owner = 'owner';
const _ownerEmail = 'owner_email';
const _lastSync = 'last_sync';
const _emptied = 'emptied';
const _leaving = 'leaving';
const _deleting = 'deleting';

const _sameRow = MapEquality<String, Object?>();

/// The most rows that the server takes in one request, and the most bytes of
/// one field in UTF-8. The same as in
/// supabase/migrations/20261222000003_write_limits.sql, which says why.
const maxRowsPerPush = 5000;
const maxFieldBytes = 1024 * 1024;

/// The local side of the sync: gives the changes that wait to be sent and
/// stores the downloaded ones. Its methods also work inside a transaction.
class SyncStore {
  SyncStore(this._db);

  static const syncedTables = [
    'tasks',
    'schedules',
    'routines',
    'routine_entries',
    'activations',
  ];

  final AppDatabase _db;

  late final Map<String, TableInfo> _tables = {
    for (final table in _db.allTables)
      if (syncedTables.contains(table.actualTableName))
        table.actualTableName: table,
  };

  /// Runs [action] so that all it writes is kept, or nothing when it throws.
  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  /// How many rows wait to be sent. Emits after each save, also when the number
  /// stays the same because a waiting row changed again.
  Stream<int> watchPending() => _countPending().watchSingle();

  /// How many rows wait to be sent now.
  Future<int> pending() => _countPending().getSingle();

  Selectable<int> _countPending() {
    final count = countAll();
    final query = _db.selectOnly(_db.pendingChanges)..addColumns([count]);
    return query.map((row) => row.read(count)!);
  }

  /// The oldest batches that wait, whole, until there are [atLeast] rows or no
  /// more. Only has the tables with rows, so it is empty when nothing waits.
  ///
  /// It never has more than [atMost] rows: a batch that would pass it waits for
  /// the next request, and only a batch that alone passes it is split. A row
  /// with a field of more than [maxFieldBytes] is never given, and keeps
  /// waiting: the server would refuse the whole request.
  Future<SyncRows> nextToSend({
    int atLeast = 500,
    int atMost = maxRowsPerPush,
    int maxFieldBytes = maxFieldBytes,
  }) => _db.transaction(() async {
    final byBatch = SplayTreeMap<int, List<(String, SyncRow)>>();
    for (final table in syncedTables) {
      for (final (batch, row) in await _waitingInBatches(table)) {
        if (_fits(row, maxFieldBytes)) {
          byBatch.putIfAbsent(batch, () => []).add((table, row));
        }
      }
    }
    final chosen = <(String, SyncRow)>[];
    for (final rows in byBatch.values) {
      if (chosen.length >= atLeast) break;
      if (chosen.isNotEmpty && chosen.length + rows.length > atMost) break;
      chosen.addAll(rows);
    }
    final rows = <String, List<SyncRow>>{
      for (final table in syncedTables) table: [],
    };
    for (final (table, row) in chosen.take(atMost)) {
      rows[table]!.add(row);
    }
    return rows..removeWhere((_, ofTable) => ofTable.isEmpty);
  });

  /// Whether no field of [row] has more than [maxBytes] in UTF-8.
  static bool _fits(SyncRow row, int maxBytes) => row.values.every(
    (value) =>
        value is! String ||
        // No character takes more than three bytes for each unit.
        value.length * 3 <= maxBytes ||
        utf8.encode(value).length <= maxBytes,
  );

  /// Stops listing the rows of [sent] that are still as they were sent.
  Future<void> markSent(SyncRows sent) => _db.transaction(() async {
    for (final MapEntry(key: table, value: rows) in sent.entries) {
      for (final row in rows) {
        final id = row['id']! as String;
        final stored = await _read(table, id);
        if (stored != null && _sameRow.equals(stored, _toLocal(table, row))) {
          await _forget(table, id);
        }
      }
    }
  });

  /// Stores [rows] of the server and the [revision] they reach, without listing
  /// them as waiting.
  ///
  /// A row that waits here is a conflict. A deletion wins, on either side;
  /// otherwise the newer one does, and the server's when they are equal. The
  /// local row stops waiting when it loses. Tables and columns that this
  /// version does not know are ignored.
  Future<void> applyDownloaded(SyncRows rows, {int? revision}) =>
      _db.transaction(() async {
        for (final table in syncedTables) {
          final downloaded = rows[table] ?? const [];
          if (downloaded.isEmpty) continue;
          final waiting = await _waitingIds(table);
          for (final row in downloaded) {
            final theirs = _toLocal(table, row);
            final id = theirs['id']! as String;
            final ours = await _read(table, id);
            if (waiting.contains(id)) {
              if (ours != null && _staysOver(theirs, ours)) continue;
              await _forget(table, id);
            }
            await _write(table, {...?ours, ...theirs});
          }
        }
        if (revision != null) await _set(_revision, '$revision');
      });

  /// Whether the waiting row [ours] wins over the downloaded [theirs].
  bool _staysOver(SyncRow theirs, SyncRow ours) {
    if (theirs['deleted_at'] != null) return false;
    if (ours['deleted_at'] != null) return true;
    return _moment(ours['updated_at'])!.isAfter(_moment(theirs['updated_at'])!);
  }

  /// How far the changes of the account were downloaded. 0 at first.
  Future<int> revision() async => int.parse(await _get(_revision) ?? '0');

  /// Moves back by [ahead] the waiting rows whose time is after [now], the time
  /// of the server, and to [now] those that would still be after it: the clock
  /// may have been further ahead when they were saved. They stay in their
  /// batches.
  Future<void> correctClock({required Duration ahead, required DateTime now}) =>
      _db.transaction(() async {
        String? movedBack(Object? time) {
          final moved = _moment(time)?.subtract(ahead);
          return _text(moved != null && moved.isAfter(now) ? now : moved);
        }

        for (final table in syncedTables) {
          for (final (_, row) in await _waitingInBatches(table)) {
            if (!_moment(row['updated_at'])!.isAfter(now)) continue;
            await _write(table, {
              ...row,
              'updated_at': movedBack(row['updated_at']),
              'deleted_at': movedBack(row['deleted_at']),
            });
          }
        }
      });

  /// The id of the person whose data this is, or null without an account.
  Future<String?> owner() => _get(_owner);

  Future<String?> ownerEmail() => _get(_ownerEmail);

  /// Gives the data of this device to a person. Without an owner before, they
  /// take what was made without an account, but never what was left behind by
  /// someone who signed out.
  Future<void> setOwner(String userId, String email) =>
      _db.transaction(() async {
        if (await _get(_emptied) != null) await _empty();
        await _set(_owner, userId);
        await _set(_ownerEmail, email);
      });

  /// When the last sync ended well, in UTC.
  Future<DateTime?> lastSync() async => _moment(await _get(_lastSync));

  Future<void> setLastSync(DateTime at) => _set(_lastSync, _text(at)!);

  /// Removes the data of the account from this device. The choices of the
  /// device stay. [leaving] is the person whose session is still to be dropped:
  /// it stays written until [forgetLeaving].
  Future<void> clearAccount({String? leaving}) => _db.transaction(() async {
    await _empty();
    await _set(_emptied, '1');
    if (leaving != null) await _set(_leaving, leaving);
  });

  Future<String?> leaving() => _get(_leaving);

  Future<void> forgetLeaving() => _unset(_leaving);

  /// Whether the server was asked to delete the account, without knowing yet
  /// if it did.
  Future<bool> isDeleting() async => await _get(_deleting) != null;

  Future<void> setDeleting(bool value) =>
      value ? _set(_deleting, '1') : _unset(_deleting);

  Future<void> _empty() async {
    for (final table in [
      ..._tables.values,
      _db.pendingChanges,
      _db.syncState,
    ]) {
      await _db.delete(table).go();
    }
  }

  /// The waiting rows of [table], with their batch, oldest first.
  Future<List<(int, SyncRow)>> _waitingInBatches(String table) async {
    final rows = await _db
        .customSelect(
          'SELECT t.*, p.batch AS pending_batch FROM $table t '
          'JOIN pending_changes p ON p.table_name = ?1 AND p.row_id = t.id '
          'ORDER BY p.batch, t.id',
          variables: [Variable<String>(table)],
        )
        .get();
    return [
      for (final row in rows)
        (row.read<int>('pending_batch'), _toLocal(table, row.data)),
    ];
  }

  Future<Set<String>> _waitingIds(String table) async {
    final rows = await (_db.select(
      _db.pendingChanges,
    )..where((p) => p.changedTable.equals(table))).get();
    return {for (final row in rows) row.rowId};
  }

  Future<void> _forget(String table, String id) => (_db.delete(
    _db.pendingChanges,
  )..where((p) => p.changedTable.equals(table) & p.rowId.equals(id))).go();

  Future<SyncRow?> _read(String table, String id) async {
    final row = await _db
        .customSelect(
          'SELECT * FROM $table WHERE id = ?',
          variables: [Variable<String>(id)],
        )
        .getSingleOrNull();
    return row == null ? null : _toLocal(table, row.data);
  }

  /// Inserts or replaces a whole [row], without listing it.
  Future<void> _write(String table, SyncRow row) {
    final columns = row.keys;
    return _db.customInsert(
      'INSERT INTO $table (${columns.join(', ')}) '
      'VALUES (${columns.map((_) => '?').join(', ')}) '
      'ON CONFLICT (id) DO UPDATE SET '
      '${columns.map((c) => '$c = excluded.$c').join(', ')}',
      variables: [for (final value in row.values) Variable<Object>(value)],
      updates: {_tables[table]!},
    );
  }

  /// The columns of [row] that this version knows, with the times as drift
  /// writes them in UTC. Two rows are the same when these are equal.
  SyncRow _toLocal(String table, SyncRow row) => {
    for (final column in _tables[table]!.$columns)
      if (row.containsKey(column.name))
        column.name: column.type == DriftSqlType.dateTime
            ? _text(_moment(row[column.name]))
            : row[column.name],
  };

  /// Reads a time as stored here, also with the offset of old versions, or as
  /// the server writes it.
  DateTime? _moment(Object? text) =>
      _db.typeMapping.read(DriftSqlType.dateTime, text)?.toUtc();

  String? _text(DateTime? time) =>
      _db.typeMapping.mapToSqlVariable(time?.toUtc()) as String?;

  Future<String?> _get(String key) async {
    final row = await (_db.select(
      _db.syncState,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _unset(String key) =>
      (_db.delete(_db.syncState)..where((s) => s.key.equals(key))).go();

  Future<void> _set(String key, String value) => _db
      .into(_db.syncState)
      .insertOnConflictUpdate(
        SyncStateCompanion.insert(key: key, value: value),
      );
}
