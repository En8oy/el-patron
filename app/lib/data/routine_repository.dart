import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../domain/activation.dart';
import '../domain/id.dart';
import '../domain/names.dart';
import '../domain/routine.dart';
import '../domain/schedule.dart';
import '../domain/task.dart';
import 'database.dart';
import 'refusals.dart';
import 'task_repository.dart';

/// The weekly plans, and which one is active.
class RoutineRepository {
  /// [now] gives the start of each activation.
  RoutineRepository(this._db, {this._now = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _now;

  late final _ownSchedules = _db.alias(_db.schedules, 'own_schedules');
  late final _usualSchedules = _db.alias(_db.schedules, 'usual_schedules');

  /// Every routine, by name.
  Stream<List<Routine>> watchAll() =>
      _select().watch().map((rows) => _byName(_toRoutines(rows)));

  /// The routine, or null while there is none with this [id].
  Stream<Routine?> watch(String id) =>
      _select(id: id).watch().map((rows) => _toRoutines(rows).singleOrNull);

  /// Inserts or updates [routine] and its entries, in their order, and deletes
  /// the entries it no longer has. Tasks are only referenced: they must be
  /// saved already. Entries of a deleted task, and those already deleted, are
  /// left out. The stored entries whose task has not arrived yet, which nobody
  /// saw, stay after the entry they followed. An entry whose block is gone
  /// leaves it, once what the block has is known. Throws [RoutineGone] when the
  /// routine was deleted.
  Future<void> save(Routine routine) => _db.saving(() async {
    final stored = await (_db.select(
      _db.routines,
    )..where((r) => r.id.equals(routine.id))).getSingleOrNull();
    if (stored?.deletedAt != null) throw const RoutineGone();
    final deleted = await _deletedEntries({
      for (final e in routine.entries) e.id,
    });
    final tasks = await _liveTasks({
      for (final e in routine.entries) e.task.id,
    });
    final kept = [
      for (final entry in routine.entries)
        if (!deleted.contains(entry.id))
          if (tasks[entry.task.id] case final task?) entry.copyWithTask(task),
    ];
    final live = await _liveEntries(routine.id);
    final unseen = {
      for (final (:entry, :hasTask, hasOwnSchedule: _) in live)
        if (!hasTask && !routine.entries.any((e) => e.id == entry.id))
          entry.id: entry,
    };
    final entries = _releaseFromMissingBlocks(
      kept,
      unseen: unseen.keys.toSet(),
      waiting: _waitingForOwn(live),
      blocks: {
        ...await _storedBlocks(routine.id, {
          for (final e in kept) ?e.blockEntryId,
        }),
        for (final e in routine.entries) e.id: (schedule: e.baseSchedule),
      },
    );

    await _db.put(
      _db.routines,
      routine.id,
      RoutinesCompanion(name: Value(routine.name)),
    );
    await _deleteEntries(
      routine.id,
      except: {for (final e in entries) e.id, ...unseen.keys},
    );
    final positions = _positions(
      _withUnseen([for (final e in entries) e.id], live),
      stored: {for (final row in live) row.entry.id: row.entry.position},
    );
    for (final entry in entries) {
      await _putEntry(routine.id, positions[entry.id]!, entry);
    }
    for (final entry in unseen.values) {
      await _db.put(
        _db.routineEntries,
        entry.id,
        entry.copyWith(position: positions[entry.id]!),
      );
    }
  });

  /// Saves [routine], which is new with all its tasks, together with them: all
  /// of it is kept, or nothing.
  Future<void> add(Routine routine) => _db.saving(() async {
    final tasks = {for (final e in routine.entries) e.task.id: e.task};
    for (final task in tasks.values) {
      await TaskRepository(_db).save(task);
    }
    await save(routine);
  });

  /// Saves what [change] makes of the routine as it is stored now, so that it
  /// never undoes a change made elsewhere. What [afterwards] writes to the
  /// database is kept or lost together with it. Throws [RoutineGone] when the
  /// routine was deleted.
  Future<void> update(
    String id,
    Routine Function(Routine latest) change, {
    Future<void> Function()? afterwards,
  }) => _db.saving(() async {
    final latest = await _find(id);
    if (latest == null) throw const RoutineGone();
    await save(change(latest));
    await afterwards?.call();
  });

  /// The names of the routines where the usual schedule of the task has to
  /// stay a block, see [Routine.needsBlock], in alphabetical order. A [draft]
  /// counts instead of the stored routine with its id.
  Future<List<String>> routinesNeedingBlock(
    String taskId, {
    Routine? draft,
  }) async {
    final needing = [
      for (final stored in _toRoutines(await _select().get()))
        if (stored.id == draft?.id ? draft! : stored case final routine
            when routine.needsBlock(taskId))
          routine,
    ];
    return [for (final routine in _byName(needing)) routine.name];
  }

  /// Copies the routine under a new [name] and returns the id of the copy. Both
  /// share the same tasks, but not their entries. Throws [RoutineGone] when the
  /// routine was deleted.
  Future<String> duplicate(String id, {required String name}) =>
      _db.saving(() async {
        final original = await _find(id);
        if (original == null) {
          throw const RoutineGone();
        }
        final newIds = {for (final e in original.entries) e.id: newId()};
        final copy = Routine(
          id: newId(),
          name: name,
          entries: [
            for (final entry in original.entries)
              RoutineEntry(
                id: newIds[entry.id]!,
                task: entry.task,
                blockEntryId: newIds[entry.blockEntryId],
                ownSchedule: entry.ownSchedule,
              ),
          ],
        );
        await save(copy);
        return copy.id;
      });

  /// Gives every entry that inherits the usual schedule of the task a copy of
  /// it as its own. For before the task loses it: the routines go on as they
  /// were. An entry whose own schedule has not arrived does not inherit it.
  Future<void> keepUsualSchedule(String taskId) => _db.saving(() async {
    bool inherits(RoutineEntry e) => e.task.id == taskId && e.inherits;
    for (final routine in _toRoutines(await _select().get())) {
      if (!routine.entries.any(inherits)) continue;
      final waiting = _waitingForOwn(await _liveEntries(routine.id));
      await save(
        routine.copyWith(
          entries: [
            for (final entry in routine.entries)
              inherits(entry) && !waiting.contains(entry.id)
                  ? RoutineEntry(
                      id: entry.id,
                      task: entry.task,
                      blockEntryId: entry.blockEntryId,
                      ownSchedule: entry.task.usualSchedule,
                    )
                  : entry,
          ],
        ),
      );
    }
  });

  /// Takes one entry out of its routine.
  Future<void> removeEntry(String entryId) =>
      _removeWhere(_db.routineEntries.id.equals(entryId));

  /// Takes a task out of every routine.
  Future<void> removeTask(String taskId) =>
      _removeWhere(_db.routineEntries.taskId.equals(taskId));

  /// Deletes the routine. Its activations stay, without a routine.
  Future<void> delete(String id) => _db.saving(() async {
    await _deleteEntries(id);
    await _db.softDelete(_db.routines, [id]);
  });

  /// Makes the routine the active one, through the day of [until] if given.
  /// Throws [RoutineGone] when there is no such routine.
  Future<void> play(String routineId, {DateTime? until}) =>
      _db.saving(() async {
        if (await _find(routineId) == null) throw const RoutineGone();
        await _activate(routineId, until);
      });

  /// Leaves no routine active.
  Future<void> pause() => _activate(null, null);

  /// Every activation, oldest first. Those of a deleted routine have a null
  /// [Activation.routineId], the same as a pause.
  Stream<List<Activation>> watchActivations() {
    final query =
        _db.select(_db.activations).join([
            leftOuterJoin(
              _db.routines,
              _db.routines.id.equalsExp(_db.activations.routineId) &
                  _db.routines.deletedAt.isNull(),
            ),
          ])
          ..where(_db.activations.deletedAt.isNull())
          // The order they were added in, which breaks ties below.
          ..orderBy([OrderingTerm(expression: _db.activations.rowId)]);
    return query.watch().map((rows) {
      final history = [
        for (final row in rows)
          if (row.readTable(_db.activations) case final activation)
            Activation(
              id: activation.id,
              routineId: row.readTableOrNull(_db.routines)?.id,
              startedAt: activation.startedAt.toLocal(),
              until: activation.until,
            ),
      ];
      // Not List.sort, which is not stable. Not in SQL either: older rows were
      // stored with a zone offset, and their text does not sort by moment.
      mergeSort(history, compare: (a, b) => a.startedAt.compareTo(b.startedAt));
      return history;
    });
  }

  Future<void> _activate(String? routineId, DateTime? until) => _db.put(
    _db.activations,
    newId(),
    ActivationsCompanion(
      routineId: Value(routineId),
      startedAt: Value(_now().toUtc()),
      until: Value(until),
    ),
  );

  /// One row per entry, or a single one for a routine without entries.
  JoinedSelectStatement<HasResultSet, dynamic> _select({String? id}) {
    final routines = _db.routines;
    final entries = _db.routineEntries;
    final tasks = _db.tasks;
    final query =
        _db.select(routines).join([
            leftOuterJoin(
              entries,
              entries.routineId.equalsExp(routines.id) &
                  entries.deletedAt.isNull(),
            ),
            leftOuterJoin(
              tasks,
              tasks.id.equalsExp(entries.taskId) & tasks.deletedAt.isNull(),
            ),
            leftOuterJoin(
              _ownSchedules,
              _ownSchedules.id.equalsExp(entries.ownScheduleId),
            ),
            leftOuterJoin(
              _usualSchedules,
              _usualSchedules.id.equalsExp(tasks.usualScheduleId),
            ),
          ])
          ..where(routines.deletedAt.isNull())
          ..orderBy([
            // Together, for _toRoutines.
            OrderingTerm(expression: routines.id),
            OrderingTerm(expression: entries.position),
            OrderingTerm(expression: entries.id),
          ]);
    if (id != null) query.where(routines.id.equals(id));
    return query;
  }

  List<Routine> _byName(List<Routine> routines) => sortedByName(
    routines,
    name: (routine) => routine.name,
    id: (routine) => routine.id,
  );

  List<Routine> _toRoutines(List<TypedResult> rows) => [
    for (final ofRoutine in rows.splitBetween(
      (a, b) => a.readTable(_db.routines).id != b.readTable(_db.routines).id,
    ))
      Routine(
        id: ofRoutine.first.readTable(_db.routines).id,
        name: ofRoutine.first.readTable(_db.routines).name,
        entries: [for (final row in ofRoutine) ?_toEntry(row)],
      ),
  ];

  RoutineEntry? _toEntry(TypedResult row) {
    final entry = row.readTableOrNull(_db.routineEntries);
    final task = row.readTableOrNull(_db.tasks);
    if (entry == null || task == null) return null;
    return RoutineEntry(
      id: entry.id,
      task: task.toDomain(row.readTableOrNull(_usualSchedules)),
      blockEntryId: entry.blockEntryId,
      ownSchedule: row.readTableOrNull(_ownSchedules)?.toDomain(),
    );
  }

  Future<Routine?> _find(String id) async =>
      _toRoutines(await _select(id: id).get()).singleOrNull;

  /// The entries of the routine that are not deleted, in their order, and
  /// whether their task and their own schedule are stored, deleted or not.
  Future<List<_LiveEntry>> _liveEntries(String routineId) async {
    final entries = _db.routineEntries;
    final tasks = _db.tasks;
    final query =
        _db.select(entries).join([
            leftOuterJoin(tasks, tasks.id.equalsExp(entries.taskId)),
            leftOuterJoin(
              _ownSchedules,
              _ownSchedules.id.equalsExp(entries.ownScheduleId),
            ),
          ])
          ..where(
            entries.routineId.equals(routineId) & entries.deletedAt.isNull(),
          )
          ..orderBy([
            OrderingTerm(expression: entries.position),
            OrderingTerm(expression: entries.id),
          ]);
    return [
      for (final row in await query.get())
        (
          entry: row.readTable(entries),
          hasTask: row.readTableOrNull(tasks) != null,
          hasOwnSchedule: row.readTableOrNull(_ownSchedules) != null,
        ),
    ];
  }

  /// The base schedules of the entries of the routine with these [ids], deleted
  /// or not, without those that need a row that has not arrived. A removed block
  /// is still needed when a routine that points to it is saved again.
  Future<Map<String, _BlockSchedule>> _storedBlocks(
    String routineId,
    Set<String> ids,
  ) async {
    final entries = _db.routineEntries;
    final tasks = _db.tasks;
    final query = _db.select(entries).join([
      leftOuterJoin(tasks, tasks.id.equalsExp(entries.taskId)),
      leftOuterJoin(
        _ownSchedules,
        _ownSchedules.id.equalsExp(entries.ownScheduleId),
      ),
      leftOuterJoin(
        _usualSchedules,
        _usualSchedules.id.equalsExp(tasks.usualScheduleId),
      ),
    ])..where(entries.routineId.equals(routineId) & entries.id.isIn(ids));
    final blocks = <String, _BlockSchedule>{};
    for (final row in await query.get()) {
      final entry = row.readTable(entries);
      final task = row.readTableOrNull(tasks);
      final inherits = entry.ownScheduleId == null;
      final schedule = row.readTableOrNull(
        inherits ? _usualSchedules : _ownSchedules,
      );
      final hasNone = inherits && task != null && task.usualScheduleId == null;
      if (schedule != null || hasNone) {
        blocks[entry.id] = (schedule: schedule?.toDomain());
      }
    }
    return blocks;
  }

  /// Those of these entry [ids] that are deleted.
  Future<Set<String>> _deletedEntries(Set<String> ids) async {
    final rows = await (_db.select(
      _db.routineEntries,
    )..where((e) => e.id.isIn(ids) & e.deletedAt.isNotNull())).get();
    return {for (final row in rows) row.id};
  }

  /// The stored tasks with these [ids], without the deleted ones. Throws when
  /// one was never saved.
  Future<Map<String, Task>> _liveTasks(Set<String> ids) async {
    final rows = await (_db.select(_db.tasks).join([
      leftOuterJoin(
        _usualSchedules,
        _usualSchedules.id.equalsExp(_db.tasks.usualScheduleId),
      ),
    ])..where(_db.tasks.id.isIn(ids))).get();
    final found = {for (final row in rows) row.readTable(_db.tasks).id};
    final unknown = ids.difference(found);
    if (unknown.isNotEmpty) {
      throw ArgumentError.value(unknown, 'task ids', 'Save these tasks first');
    }
    return {
      for (final row in rows)
        if (row.readTable(_db.tasks) case final task
            when task.deletedAt == null)
          task.id: task.toDomain(row.readTableOrNull(_usualSchedules)),
    };
  }

  Future<void> _removeWhere(Expression<bool> condition) => _db.saving(() async {
    final rows = await (_db.select(
      _db.routineEntries,
    )..where((e) => condition & e.deletedAt.isNull())).get();
    final removed = {for (final row in rows) row.id};
    for (final routineId in {for (final row in rows) row.routineId}) {
      final routine = await _find(routineId);
      if (routine == null) continue;
      await save(
        routine.copyWith(
          entries: [
            for (final entry in routine.entries)
              if (!removed.contains(entry.id)) entry,
          ],
        ),
      );
    }
  });

  /// Stores [entry]. Its block and its own schedule count as one: a change to
  /// either is a change to both rows, at the same time, so that on another
  /// device they win or lose together. A new position is only of the entry.
  Future<void> _putEntry(
    String routineId,
    int position,
    RoutineEntry entry,
  ) async {
    final found = await (_db.select(_db.routineEntries).join([
      leftOuterJoin(
        _ownSchedules,
        _ownSchedules.id.equalsExp(_db.routineEntries.ownScheduleId),
      ),
    ])..where(_db.routineEntries.id.equals(entry.id))).getSingleOrNull();
    final stored = found?.readTable(_db.routineEntries);
    final own = found?.readTableOrNull(_ownSchedules);
    final changed =
        stored == null ||
        stored.blockEntryId != entry.blockEntryId ||
        own?.toDomain() != entry.ownSchedule;
    final at = changed
        ? timeOfChange([stored?.updatedAt, own?.updatedAt])
        : null;

    var ownScheduleId = stored?.ownScheduleId;
    if (entry.ownSchedule case final schedule? when changed) {
      ownScheduleId = await _db.putSchedule(
        ownScheduleId,
        schedule,
        at: at,
        evenIfSame: true,
      );
    } else if (entry.inherits && own != null) {
      // Only unlinked, see [AppDatabase.putSchedule]. One that has not arrived
      // yet stays linked.
      ownScheduleId = null;
    }
    await _db.put(
      _db.routineEntries,
      entry.id,
      RoutineEntriesCompanion(
        routineId: Value(routineId),
        taskId: Value(entry.task.id),
        blockEntryId: Value(entry.blockEntryId),
        ownScheduleId: Value(ownScheduleId),
        position: Value(position),
      ),
      at: at,
      evenIfSame: changed,
    );
  }

  /// Deletes the routine's entries and their own schedules.
  Future<void> _deleteEntries(
    String routineId, {
    Set<String> except = const {},
  }) async {
    final rows =
        await (_db.select(_db.routineEntries)..where(
              (e) =>
                  e.routineId.equals(routineId) &
                  e.deletedAt.isNull() &
                  e.id.isNotIn(except),
            ))
            .get();
    await _db.softDelete(_db.routineEntries, [for (final row in rows) row.id]);
    await _db.softDelete(_db.schedules, [
      for (final row in rows) ?row.ownScheduleId,
    ]);
  }
}

typedef _LiveEntry = ({
  RoutineEntryRow entry,
  bool hasTask,
  bool hasOwnSchedule,
});

/// The ids of the [live] entries whose own schedule has not arrived yet. They
/// look as if they inherited the usual one.
Set<String> _waitingForOwn(List<_LiveEntry> live) => {
  for (final (:entry, :hasOwnSchedule, hasTask: _) in live)
    if (entry.ownScheduleId != null && !hasOwnSchedule) entry.id,
};

/// The [ids] to save, in their order, with those of the [live] entries without
/// a task in between: each after the entry it followed that is still there.
List<String> _withUnseen(List<String> ids, List<_LiveEntry> live) {
  final order = [...ids];
  String? previous;
  for (final (:entry, :hasTask, hasOwnSchedule: _) in live) {
    if (!order.contains(entry.id)) {
      if (hasTask) continue;
      order.insert(
        previous == null ? 0 : order.indexOf(previous) + 1,
        entry.id,
      );
    }
    previous = entry.id;
  }
  return order;
}

/// The position of each of these [ids], in their order. Each keeps its [stored]
/// one while the order allows it, so that saving does not write the entries that
/// nobody touched: they would beat what another device changed in them.
Map<String, int> _positions(
  List<String> ids, {
  required Map<String, int> stored,
}) {
  final positions = <String, int>{};
  var last = -1;
  String? previous;
  for (final id in ids) {
    final current = stored[id];
    final keeps =
        current != null &&
        (current > last ||
            // Two devices added them. The id orders them, as in the queries.
            current == last && previous != null && _isIdAfter(id, previous));
    last = keeps ? current : last + 1;
    positions[id] = last;
    previous = id;
  }
  return positions;
}

/// Whether SQLite puts the id [a] after [b]. It compares the UTF-8 bytes, which
/// is not the order of [String.compareTo] for every character.
bool _isIdAfter(String a, String b) {
  final (ofA, ofB) = (utf8.encode(a), utf8.encode(b));
  for (var i = 0; i < ofA.length && i < ofB.length; i++) {
    if (ofA[i] != ofB[i]) return ofA[i] > ofB[i];
  }
  return ofA.length > ofB.length;
}

/// The base schedule of a block, or that it has none.
typedef _BlockSchedule = ({Schedule? schedule});

/// Takes out of their block the [entries] whose block is not among them, nor
/// among the [unseen] ones. Those that borrowed its days or window keep them in
/// a schedule of their own; the rest go on as they were. [blocks] is where the
/// missing ones are looked up. One that is not there has something on its way,
/// so its entries wait inside, and so do those [waiting] for their own schedule.
List<RoutineEntry> _releaseFromMissingBlocks(
  List<RoutineEntry> entries, {
  required Set<String> unseen,
  required Set<String> waiting,
  required Map<String, _BlockSchedule> blocks,
}) {
  final present = {for (final e in entries) e.id, ...unseen};
  return [
    for (final entry in entries)
      if (blocks[entry.blockEntryId] case final block?
          when !present.contains(entry.blockEntryId) &&
              !(entry.inherits && waiting.contains(entry.id)))
        RoutineEntry(
          id: entry.id,
          task: entry.task,
          ownSchedule:
              borrowedFrom(block.schedule, by: entry.baseSchedule) ??
              entry.ownSchedule,
        )
      else
        entry,
  ];
}

/// The schedule of its own that an entry needs when it leaves its block: the
/// one it follows, with what it took from the one of the [block]. Null when it
/// took nothing.
Schedule? borrowedFrom(Schedule? block, {required Schedule? by}) {
  final resolved = by?.within(block);
  return resolved == by ? null : resolved;
}

extension on RoutineEntry {
  RoutineEntry copyWithTask(Task task) => RoutineEntry(
    id: id,
    task: task,
    blockEntryId: blockEntryId,
    ownSchedule: ownSchedule,
  );
}
