import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../domain/schedule.dart';
import 'database.dart';
import 'routine_repository.dart';

/// Fixes what the changes of two devices can break together: entries of a task
/// or routine that was deleted, and entries in a block that is gone, is no
/// longer a block, or cannot hold them.
///
/// Every device has to reach the same rows by itself, so what it writes depends
/// only on the stored rows, times and ids included. A row that is missing may
/// still be on its way: what depends on it is left for when it arrives.
class Repair {
  Repair(this._db);

  final AppDatabase _db;

  /// Repairs all there is, as one change to send. Returns whether there was
  /// something.
  Future<bool> run() => _db.saving(() async {
    // All of it is decided from what was stored before the first write.
    final rows = await _Rows.read(_db);
    final deleted = rows.entriesToDelete();
    final released = rows.entriesToRelease();
    for (final entry in deleted) {
      await _delete(entry, rows.schedules[entry.ownScheduleId]);
    }
    for (final (:entry, :ownSchedule) in released) {
      await _release(entry, ownSchedule, rows.schedules);
    }
    return deleted.isNotEmpty || released.isNotEmpty;
  });

  Future<void> _delete(RoutineEntryRow entry, ScheduleRow? own) async {
    await _db.softDelete(_db.routineEntries, [
      entry.id,
    ], at: _justAfter(entry.updatedAt));
    if (own != null) {
      await _db.softDelete(_db.schedules, [
        own.id,
      ], at: _justAfter(own.updatedAt));
    }
  }

  /// Takes [entry] out of its block. [ownSchedule] is the new one of its own,
  /// or null when the entry stays with what it has.
  Future<void> _release(
    RoutineEntryRow entry,
    Schedule? ownSchedule,
    Map<String, ScheduleRow> schedules,
  ) async {
    final scheduleId = ownSchedule == null
        ? entry.ownScheduleId
        : await _putOwnSchedule(entry, ownSchedule, schedules);
    await _db.put(
      _db.routineEntries,
      entry.id,
      entry.copyWith(
        blockEntryId: const Value(null),
        ownScheduleId: Value(scheduleId),
      ),
      at: _justAfter(entry.updatedAt),
    );
  }

  /// Stores [schedule] as the own one of [entry] and returns its id.
  Future<String> _putOwnSchedule(
    RoutineEntryRow entry,
    Schedule schedule,
    Map<String, ScheduleRow> schedules,
  ) async {
    final own = schedules[entry.ownScheduleId];
    if (own != null && own.deletedAt == null) {
      await _put(own.id, schedule, at: _justAfter(own.updatedAt));
      return own.id;
    }
    var id = _ownScheduleId(entry.id);
    // A deletion is final, so a deleted one cannot be used again.
    for (var n = 2; schedules[id]?.deletedAt != null; n++) {
      id = _ownScheduleId(entry.id, n);
    }
    // A device that never had this row creates it with the time of the entry.
    // One that has it, from an earlier repair, must end the same: the newer
    // wins, as on the server. It may be an edit that a person made later.
    final at = _justAfter(entry.updatedAt);
    final existing = schedules[id];
    if (existing == null || existing.updatedAt.isBefore(at)) {
      await _put(id, schedule, at: at);
    }
    return id;
  }

  Future<void> _put(String id, Schedule schedule, {required DateTime at}) =>
      _db.put(
        _db.schedules,
        id,
        SchedulesCompanion(
          weekdays: Value(schedule.weekdays),
          frequency: Value(schedule.frequency),
          reminderMinutes: Value(schedule.reminderMinutes),
        ),
        at: at,
      );
}

/// The time of a repair: it beats the row it fixes, and loses to any edit that
/// a person made after it. See [AppDatabase.put] for theirs.
DateTime _justAfter(DateTime stored) =>
    stored.toUtc().add(const Duration(microseconds: 1));

/// The id of the [n]th schedule that repairs create for an entry, the same on
/// every device.
String _ownScheduleId(String entryId, [int n = 1]) => const Uuid().v5(
  Namespace.url.value,
  'el-patron:own-schedule:$entryId${n == 1 ? '' : ':$n'}',
);

/// A schedule, or that there is none. Null instead of this means that it is not
/// known: a row is missing.
typedef _Known = ({Schedule? schedule});

/// The stored rows that repairs depend on, deleted ones too, by id.
class _Rows {
  _Rows._(this._tasks, this.schedules, this._routines, this._entries);

  static Future<_Rows> read(AppDatabase db) async => _Rows._(
    {for (final row in await db.select(db.tasks).get()) row.id: row},
    {for (final row in await db.select(db.schedules).get()) row.id: row},
    {for (final row in await db.select(db.routines).get()) row.id: row},
    {for (final row in await db.select(db.routineEntries).get()) row.id: row},
  );

  final Map<String, TaskRow> _tasks;
  final Map<String, ScheduleRow> schedules;
  final Map<String, RoutineRow> _routines;
  final Map<String, RoutineEntryRow> _entries;

  List<RoutineEntryRow> entriesToDelete() => [
    for (final entry in _entries.values)
      if (entry.deletedAt == null && _isGone(entry)) entry,
  ];

  /// The entries that have to leave their block, with the new schedule of their
  /// own of those that borrowed from it.
  List<({RoutineEntryRow entry, Schedule? ownSchedule})> entriesToRelease() => [
    for (final entry in _entries.values)
      if (!_isGone(entry) && _routines.containsKey(entry.routineId))
        ?_released(entry),
  ];

  ({RoutineEntryRow entry, Schedule? ownSchedule})? _released(
    RoutineEntryRow entry,
  ) {
    final block = _entries[entry.blockEntryId];
    final base = _baseSchedule(entry);
    if (block == null || base == null) return null;
    final blockBase = _baseSchedule(block);
    if (!_isGone(block)) {
      if (blockBase == null) return null;
      final holds = blockBase.schedule?.frequency is Block;
      if (holds && base.schedule?.frequency is! Block) return null;
    }
    final schedule = base.schedule;
    if (schedule == null || !schedule.borrows) {
      return (entry: entry, ownSchedule: null);
    }
    if (blockBase == null) return null;
    return (
      entry: entry,
      ownSchedule: borrowedFrom(blockBase.schedule, by: schedule),
    );
  }

  /// Whether the entry is deleted, or will be by this repair.
  bool _isGone(RoutineEntryRow entry) =>
      entry.deletedAt != null ||
      _tasks[entry.taskId]?.deletedAt != null ||
      _routines[entry.routineId]?.deletedAt != null;

  /// As in the app: its own, else the usual one of its task. The schedule of
  /// something deleted is deleted too, but still says the days and hours.
  _Known? _baseSchedule(RoutineEntryRow entry) {
    var id = entry.ownScheduleId;
    if (id == null) {
      final task = _tasks[entry.taskId];
      if (task == null) return null;
      id = task.usualScheduleId;
      if (id == null) return (schedule: null);
    }
    final row = schedules[id];
    return row == null ? null : (schedule: row.toDomain());
  }
}
