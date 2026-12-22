import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/id.dart';
import '../domain/schedule.dart';
import '../domain/supervision.dart';
import '../domain/task.dart';
import 'converters.dart';
import 'refusals.dart';

part 'database.g.dart';

/// The columns every table needs to be synced between devices.
abstract class SyncedTable extends Table {
  TextColumn get id => text()();

  /// In UTC, like [deletedAt]. Set by [AppDatabase.put] and
  /// [AppDatabase.softDelete].
  DateTimeColumn get updatedAt => dateTime()();

  /// Set when the row is deleted. Rows are never removed.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TaskRow')
class Tasks extends SyncedTable {
  TextColumn get name => text()();
  TextColumn get type => textEnum<TaskType>()();
  TextColumn get closing => textEnum<Closing>()();
  TextColumn get goal => text().map(const GoalConverter()).nullable()();
  TextColumn get messages => text().map(const TextListConverter())();
  TextColumn get steps => text().map(const TextListConverter())();
  TextColumn get usualScheduleId => text().nullable()();

  /// Null for a simple task.
  TextColumn get supervision =>
      text().map(const SupervisionConverter()).nullable()();

  /// Null to follow the type.
  TextColumn get alert => textEnum<AlertStyle>().nullable()();
}

/// Each row belongs to one task, as its usual schedule, or to one entry.
@DataClassName('ScheduleRow')
class Schedules extends SyncedTable {
  IntColumn get weekdays => integer().map(const WeekdaysConverter())();
  TextColumn get frequency => text().map(const FrequencyConverter())();
  IntColumn get reminderMinutes => integer().nullable()();
}

@DataClassName('RoutineRow')
class Routines extends SyncedTable {
  TextColumn get name => text()();
}

@DataClassName('RoutineEntryRow')
class RoutineEntries extends SyncedTable {
  TextColumn get routineId => text()();
  TextColumn get taskId => text()();
  TextColumn get blockEntryId => text().nullable()();

  /// Null when the entry inherits the task's usual schedule.
  TextColumn get ownScheduleId => text().nullable()();

  /// The place in the routine: the lowest goes first. There may be gaps, and
  /// two devices can give the same one, where the id decides.
  IntColumn get position => integer()();
}

@DataClassName('ActivationRow')
class Activations extends SyncedTable {
  TextColumn get routineId => text().nullable()();

  /// In UTC. Rows of the first versions have a zone offset instead.
  DateTimeColumn get startedAt => dateTime()();
  TextColumn get until => text().map(const DayConverter()).nullable()();
}

/// The choices that belong to this device. They are never synced.
@DataClassName('DeviceSettingRow')
class DeviceSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// The rows that changed here and wait to be sent.
@DataClassName('PendingChangeRow')
class PendingChanges extends Table {
  /// The SQL name of a [SyncedTable]. Not `tableName`, which drift takes.
  TextColumn get changedTable => text().named('table_name')();
  TextColumn get rowId => text()();

  /// Rows with the same number were saved together and are sent together. The
  /// lowest goes first.
  IntColumn get batch => integer()();

  @override
  Set<Column> get primaryKey => {changedTable, rowId};
}

/// The key in [SyncState] of how far the account was downloaded.
const revisionKey = 'revision';

/// What the sync remembers between runs, such as whose the data is.
@DataClassName('SyncStateRow')
class SyncState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Tasks,
    Schedules,
    Routines,
    RoutineEntries,
    Activations,
    DeviceSettings,
    PendingChanges,
    SyncState,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'el_patron',
              native: const DriftNativeOptions(
                // Private to the app. By default it would be in Documents,
                // where people see, sync or delete it.
                databaseDirectory: getApplicationSupportDirectory,
              ),
            ),
      );

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      // drift also calls this for a newer file, and then marks it as this
      // version.
      if (from > to) throw NewerDatabase(from);
      // drift stores the new version afterwards. If the app is closed before
      // that, all of this runs again over its own result.
      if (from < 2) await m.createTable(deviceSettings);
      if (from < 3 && !await _hasColumn('tasks', 'supervision')) {
        await m.addColumn(tasks, tasks.supervision);
      }
      if (from < 4) {
        await transaction(() async {
          await m.createTable(pendingChanges);
          await m.createTable(syncState);
          await _listStoredRows();
        });
      }
      if (from < 5) {
        if (!await _hasColumn('tasks', 'alert')) {
          await m.addColumn(tasks, tasks.alert);
        }
        // The rows downloaded until now lack the column: all is asked again.
        await (delete(syncState)..where((s) => s.key.equals(revisionKey))).go();
      }
    },
  );

  Future<bool> _hasColumn(String table, String column) async {
    final found = await customSelect(
      'SELECT 1 FROM pragma_table_info(?) WHERE name = ?',
      variables: [Variable<String>(table), Variable<String>(column)],
    ).get();
    return found.isNotEmpty;
  }

  /// Lists every row as waiting: nothing was ever sent. Those already listed
  /// stay in their batch.
  Future<void> _listStoredRows() async {
    // One batch for each row that is not in one yet.
    Future<void> listEach(String table) => customStatement('''
      INSERT INTO pending_changes (table_name, row_id, batch)
      SELECT '$table', id,
        (SELECT COALESCE(MAX(batch), 0) FROM pending_changes)
          + ROW_NUMBER() OVER (ORDER BY updated_at, id)
      FROM $table
      WHERE id NOT IN (
        SELECT row_id FROM pending_changes WHERE table_name = '$table')
    ''');
    // Adds the schedules that [column] of the rows of [owner] points to.
    Future<void> listSchedules(String owner, String column) =>
        customStatement('''
      INSERT OR IGNORE INTO pending_changes (table_name, row_id, batch)
      SELECT 'schedules', s.id, p.batch
      FROM $owner o
      JOIN schedules s ON s.id = o.$column
      JOIN pending_changes p ON p.table_name = '$owner' AND p.row_id = o.id
    ''');

    await listEach('tasks');
    await listSchedules('tasks', 'usual_schedule_id');
    await listEach('routines');
    await customStatement('''
      INSERT OR IGNORE INTO pending_changes (table_name, row_id, batch)
      SELECT 'routine_entries', e.id, p.batch
      FROM routine_entries e
      JOIN pending_changes p
        ON p.table_name = 'routines' AND p.row_id = e.routine_id
    ''');
    // Before their schedules, which go with them.
    await listEach('routine_entries');
    await listSchedules('routine_entries', 'own_schedule_id');
    await listEach('activations');
    await listEach('schedules');
  }

  /// The zone value with the batch of the [saving] under way in this database.
  final _batchKey = Object();

  /// Runs [action] in a transaction whose changes travel together. Inside
  /// another [saving], they join its batch.
  Future<T> saving<T>(Future<T> Function() action) =>
      Zone.current[_batchKey] == null
      ? runZoned(() => transaction(action), zoneValues: {_batchKey: _Batch()})
      : transaction(action);

  /// Lists a row of [table] as waiting, in the batch of the [saving] under way.
  /// The batch it waited in joins this one, so that no save is split.
  Future<void> _list(TableInfo table, String id) async {
    final batch = Zone.current[_batchKey] as _Batch;
    final number = batch.number ??= await _nextBatch();
    final waiting =
        await (select(pendingChanges)..where(
              (p) =>
                  p.changedTable.equals(table.actualTableName) &
                  p.rowId.equals(id),
            ))
            .getSingleOrNull();
    if (waiting == null) {
      await into(pendingChanges).insert(
        PendingChangesCompanion.insert(
          changedTable: table.actualTableName,
          rowId: id,
          batch: number,
        ),
      );
    } else if (waiting.batch != number) {
      await (update(pendingChanges)
            ..where((p) => p.batch.equals(waiting.batch)))
          .write(PendingChangesCompanion(batch: Value(number)));
    }
  }

  Future<int> _nextBatch() async {
    final last = pendingChanges.batch.max();
    final query = selectOnly(pendingChanges)..addColumns([last]);
    return ((await query.getSingle()).read(last) ?? 0) + 1;
  }

  /// Inserts [row], or updates the row with the same [id], and lists it as
  /// waiting to be sent. Writes nothing when the row would stay the same, so
  /// that [SyncedTable.updatedAt] only moves on real changes. Throws when the
  /// row is deleted: a deletion is final.
  ///
  /// The time of the change is now, unless [at] gives another: the one of a
  /// repair, or the one that several rows share. With [evenIfSame] the row
  /// takes that time although nothing else changes, for rows that count as one.
  Future<void> put<T extends SyncedTable, R extends Insertable<R>>(
    TableInfo<T, R> table,
    String id,
    Insertable<R> row, {
    DateTime? at,
    bool evenIfSame = false,
  }) => saving(() async {
    final (idName, updatedName, deletedName) = _syncedNames(table);
    final columns = {...row.toColumns(false), idName: Variable<String>(id)};
    final stored = await (select(
      table,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    DateTime? storedTime;
    if (stored?.toColumns(false) case final storedColumns?) {
      if ((storedColumns[deletedName] as Variable?)?.value != null) {
        throw StateError('The row $id of ${table.actualTableName} is deleted');
      }
      if (!evenIfSame &&
          columns.entries.every((c) => storedColumns[c.key] == c.value)) {
        return;
      }
      storedTime = (storedColumns[updatedName]! as Variable<DateTime>).value;
    }
    await into(table).insertOnConflictUpdate(
      RawValuesInsertable({
        ...columns,
        updatedName: Variable(at?.toUtc() ?? timeOfChange([storedTime])),
      }),
    );
    await _list(table, id);
  });

  /// Marks the rows with these [ids] as deleted, unless they already are, and
  /// lists them as waiting to be sent. [at] is as in [put].
  Future<void> softDelete<T extends SyncedTable, R>(
    TableInfo<T, R> table,
    Iterable<String> ids, {
    DateTime? at,
  }) => saving(() async {
    final (_, updatedName, deletedName) = _syncedNames(table);
    final t = table.asDslTable;
    final live =
        await (selectOnly(table)
              ..addColumns([t.id, t.updatedAt])
              ..where(t.id.isIn(ids) & t.deletedAt.isNull()))
            .get();
    for (final row in live) {
      final id = row.read(t.id)!;
      final time = Variable(
        at?.toUtc() ?? timeOfChange([row.read(t.updatedAt)]),
      );
      await (update(table)..where((t) => t.id.equals(id))).write(
        RawValuesInsertable({updatedName: time, deletedName: time}),
      );
      await _list(table, id);
    }
  });

  /// Stores the [schedule] of a task or entry whose current one is
  /// [currentId], and returns the id to keep. A current one that is already
  /// deleted is replaced by a new one. [at] and [evenIfSame] are as in [put].
  ///
  /// A task or entry that no longer has one is only unlinked from it: a deletion
  /// is final, and would win over a change that another device makes later. It
  /// is deleted together with its task or entry.
  Future<String> putSchedule(
    String? currentId,
    Schedule schedule, {
    DateTime? at,
    bool evenIfSame = false,
  }) => saving(() async {
    final current = currentId == null
        ? null
        : await (select(
            schedules,
          )..where((s) => s.id.equals(currentId))).getSingleOrNull();
    final id = currentId == null || current?.deletedAt != null
        ? newId()
        : currentId;
    await put(
      schedules,
      id,
      SchedulesCompanion(
        weekdays: Value(schedule.weekdays),
        frequency: Value(schedule.frequency),
        reminderMinutes: Value(schedule.reminderMinutes),
      ),
      at: at,
      evenIfSame: evenIfSame,
    );
    return id;
  });
}

/// The number of the batch of one [AppDatabase.saving], once it has one.
class _Batch {
  int? number;
}

/// The SQL names of the id, the time of the last change and the deletion.
(String, String, String) _syncedNames<T extends SyncedTable>(
  TableInfo<T, dynamic> table,
) => (
  table.asDslTable.id.name,
  table.asDslTable.updatedAt.name,
  table.asDslTable.deletedAt.name,
);

/// The time of a change to rows that changed last at [stored]: now, or a bit
/// after the latest of them when that is later. With a slow clock the change
/// would look older than what it changes, and lose. The bit is longer than what
/// repairs add, a microsecond each, so that the change also beats a repair of
/// those rows made on another device.
DateTime timeOfChange(Iterable<DateTime?> stored) {
  var time = DateTime.now().toUtc();
  for (final last in stored) {
    final next = last?.toUtc().add(const Duration(milliseconds: 1));
    if (next != null && next.isAfter(time)) time = next;
  }
  return time;
}

extension ScheduleRowToDomain on ScheduleRow {
  Schedule toDomain() => Schedule(
    weekdays: weekdays,
    frequency: frequency,
    reminderMinutes: reminderMinutes,
  );
}

extension TaskRowToDomain on TaskRow {
  Task toDomain(ScheduleRow? usualSchedule) => Task(
    id: id,
    name: name,
    type: type,
    closing: closing,
    goal: goal,
    messages: messages,
    steps: steps,
    usualSchedule: usualSchedule?.toDomain(),
    supervision: supervision,
    alert: alert,
  );
}
