import 'package:drift/drift.dart';

import '../domain/names.dart';
import '../domain/schedule.dart';
import '../domain/task.dart';
import 'database.dart';
import 'refusals.dart';
import 'routine_repository.dart';

/// The library of tasks.
class TaskRepository {
  TaskRepository(this._db);

  final AppDatabase _db;

  /// Every task, by name.
  Stream<List<Task>> watchAll() {
    final query = _db.select(_db.tasks).join([
      leftOuterJoin(
        _db.schedules,
        _db.schedules.id.equalsExp(_db.tasks.usualScheduleId),
      ),
    ])..where(_db.tasks.deletedAt.isNull());
    return query.watch().map(
      (rows) => sortedByName(
        [
          for (final row in rows)
            row
                .readTable(_db.tasks)
                .toDomain(row.readTableOrNull(_db.schedules)),
        ],
        name: (task) => task.name,
        id: (task) => task.id,
      ),
    );
  }

  /// Inserts or updates [task] and its usual schedule. When it has none any
  /// more, the entries that inherited it keep it as their own. Throws
  /// [BlockInUse] when the schedule changes to one that is no block, while
  /// entries that inherit it have tasks inside, and [TaskGone] when the task was
  /// deleted.
  Future<void> save(Task task) => _db.saving(() async {
    final stored = await _rowOf(task.id);
    if (stored?.deletedAt != null) throw const TaskGone();
    if (stored != null && task.usualSchedule?.frequency is! Block) {
      await _checkBlockNotInUse(stored, task.usualSchedule);
    }
    var scheduleId = stored?.usualScheduleId;
    if (task.usualSchedule case final schedule?) {
      scheduleId = await _db.putSchedule(scheduleId, schedule);
    } else if (await _usualScheduleOf(stored) != null) {
      await RoutineRepository(_db).keepUsualSchedule(task.id);
      // Only unlinked, see [AppDatabase.putSchedule]. One that has not arrived
      // yet stays linked.
      scheduleId = null;
    }
    await _db.put(
      _db.tasks,
      task.id,
      TasksCompanion(
        name: Value(task.name),
        type: Value(task.type),
        closing: Value(task.closing),
        goal: Value(task.goal),
        messages: Value(task.messages),
        steps: Value(task.steps),
        usualScheduleId: Value(scheduleId),
        supervision: Value(task.supervision),
        alert: Value(task.alert),
      ),
    );
  });

  /// Saves what [change] makes of the task as it is stored now, or of null when
  /// it was never saved, so that it keeps what changed elsewhere. Throws like
  /// [save].
  Future<Task> update(String id, Task Function(Task? latest) change) =>
      _db.saving(() async {
        final stored = await _rowOf(id);
        if (stored?.deletedAt != null) throw const TaskGone();
        final latest = stored?.toDomain(await _usualScheduleOf(stored));
        final next = change(latest);
        await save(next);
        return next;
      });

  /// Changes when the task usually happens, and nothing else about it. Does
  /// nothing when the task is gone. Throws [BlockInUse] like [save].
  Future<void> saveUsualSchedule(String taskId, Schedule schedule) =>
      _db.saving(() async {
        final stored = await _rowOf(taskId);
        if (stored == null || stored.deletedAt != null) return;
        await save(stored.toDomain(null).copyWith(usualSchedule: schedule));
      });

  /// How many routines have the task at least once.
  Future<int> routinesUsing(String taskId) async {
    final entries = _db.routineEntries;
    final count = entries.routineId.count(distinct: true);
    final query = _db.selectOnly(entries)
      ..addColumns([count])
      ..where(entries.taskId.equals(taskId) & entries.deletedAt.isNull());
    return (await query.getSingle()).read(count)!;
  }

  /// Deletes the task and takes it out of every routine.
  Future<void> delete(String taskId) => _db.saving(() async {
    final stored = await _rowOf(taskId);
    if (stored == null) return;
    await RoutineRepository(_db).removeTask(taskId);
    await _db.softDelete(_db.tasks, [taskId]);
    await _db.softDelete(_db.schedules, [?stored.usualScheduleId]);
  });

  Future<void> _checkBlockNotInUse(TaskRow stored, Schedule? next) async {
    final current = await _usualScheduleOf(stored);
    if (current?.toDomain() == next) return;
    final routines = await RoutineRepository(_db)
        .routinesNeedingBlock(stored.id);
    if (routines.isNotEmpty) throw BlockInUse(stored.name, routines);
  }

  Future<ScheduleRow?> _usualScheduleOf(TaskRow? task) async {
    final id = task?.usualScheduleId;
    if (id == null) return null;
    return (_db.select(
      _db.schedules,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
  }

  Future<TaskRow?> _rowOf(String id) =>
      (_db.select(_db.tasks)..where((t) => t.id.equals(id))).getSingleOrNull();
}
