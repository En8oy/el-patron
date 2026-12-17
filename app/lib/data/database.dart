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

  /// The place in the routine, from 0.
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

@DriftDatabase(
  tables: [
    Tasks,
    Schedules,
    Routines,
    RoutineEntries,
    Activations,
    DeviceSettings,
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
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      // drift also calls this for a newer file, and then marks it as this
      // version.
      if (from > to) throw NewerDatabase(from);
      if (from < 2) await m.createTable(deviceSettings);
      if (from < 3) await m.addColumn(tasks, tasks.supervision);
    },
  );

  /// Inserts [row], or updates the row with the same [id]. Bringing back a
  /// deleted row counts as an update. Writes nothing when the row would stay
  /// the same, so that [SyncedTable.updatedAt] only moves on real changes.
  Future<void> put<T extends SyncedTable, R extends Insertable<R>>(
    TableInfo<T, R> table,
    String id,
    Insertable<R> row,
  ) async {
    final columns = {
      ...row.toColumns(false),
      table.asDslTable.id.name: Variable<String>(id),
      table.asDslTable.deletedAt.name: const Variable<DateTime>(null),
    };
    final stored = await (select(
      table,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    final storedColumns = stored?.toColumns(false);
    if (storedColumns != null &&
        columns.entries.every((c) => storedColumns[c.key] == c.value)) {
      return;
    }
    await into(table).insertOnConflictUpdate(
      RawValuesInsertable({
        ...columns,
        table.asDslTable.updatedAt.name: Variable(_utcNow()),
      }),
    );
  }

  /// Marks the rows with these [ids] as deleted, unless they already are.
  Future<void> softDelete<T extends SyncedTable, R>(
    TableInfo<T, R> table,
    Iterable<String> ids,
  ) async {
    final now = Variable(_utcNow());
    await (update(
      table,
    )..where((t) => t.id.isIn(ids) & t.deletedAt.isNull())).write(
      RawValuesInsertable({
        table.asDslTable.updatedAt.name: now,
        table.asDslTable.deletedAt.name: now,
      }),
    );
  }

  /// Stores the [schedule] of a task or entry whose current one is
  /// [currentId], and returns the id to keep. A null [schedule] deletes it.
  Future<String?> putSchedule(String? currentId, Schedule? schedule) async {
    if (schedule == null) {
      if (currentId != null) await softDelete(schedules, [currentId]);
      return null;
    }
    final id = currentId ?? newId();
    await put(
      schedules,
      id,
      SchedulesCompanion(
        weekdays: Value(schedule.weekdays),
        frequency: Value(schedule.frequency),
        reminderMinutes: Value(schedule.reminderMinutes),
      ),
    );
    return id;
  }
}

DateTime _utcNow() => DateTime.now().toUtc();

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
  );
}
