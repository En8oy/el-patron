import 'package:collection/collection.dart';

import 'schedule.dart';
import 'task.dart';

/// A task placed in a routine.
class RoutineEntry {
  const RoutineEntry({
    required this.id,
    required this.task,
    this.blockEntryId,
    this.ownSchedule,
  });

  final String id;
  final Task task;

  /// The entry of the same routine whose block this one sits in.
  final String? blockEntryId;

  /// Replaces the task's usual schedule in this routine.
  final Schedule? ownSchedule;

  /// Whether the schedule comes from the task.
  bool get inherits => ownSchedule == null;

  /// The schedule before its block fills in what it lacks.
  Schedule? get baseSchedule => ownSchedule ?? task.usualSchedule;

  /// Whether other entries can go inside this one.
  bool get isBlock => baseSchedule?.frequency is Block;

  @override
  bool operator ==(Object other) =>
      other is RoutineEntry &&
      other.id == id &&
      other.task == task &&
      other.blockEntryId == blockEntryId &&
      other.ownSchedule == ownSchedule;

  @override
  int get hashCode => Object.hash(id, task, blockEntryId, ownSchedule);
}

/// A weekly plan: the tasks to do and when.
class Routine {
  const Routine({required this.id, required this.name, required this.entries});

  final String id;
  final String name;
  final List<RoutineEntry> entries;

  Routine copyWith({String? name, List<RoutineEntry>? entries}) => Routine(
    id: id,
    name: name ?? this.name,
    entries: entries ?? this.entries,
  );

  /// The entry that [entry] sits inside of, if any.
  RoutineEntry? blockOf(RoutineEntry entry) =>
      entries.firstWhereOrNull((e) => e.id == entry.blockEntryId);

  /// The entries that sit inside [block].
  List<RoutineEntry> entriesIn(RoutineEntry block) => [
    for (final entry in entries)
      if (entry.blockEntryId == block.id) entry,
  ];

  /// Whether the usual schedule of the task has to stay a block here: an entry
  /// that inherits it has others inside.
  bool needsBlock(String taskId) => entries.any(
    (e) => e.task.id == taskId && e.inherits && entriesIn(e).isNotEmpty,
  );

  /// The schedule [entry] follows in this routine: its own, else the task's
  /// usual one, with the days and window of its block filled in. A block is
  /// never inside another block, so only one level is resolved. Null when
  /// there is no schedule at all.
  Schedule? scheduleOf(RoutineEntry entry) =>
      entry.baseSchedule?.within(blockOf(entry)?.baseSchedule);

  /// Whether [entry] sits in a block and alerts on a day that the block does
  /// not have, or before it starts or after it ends.
  bool alertsOutsideBlock(RoutineEntry entry) {
    final block = blockOf(entry)?.baseSchedule;
    final schedule = scheduleOf(entry);
    if (block == null || schedule == null || entry.isBlock) return false;
    final frequency = block.frequency;
    if (frequency is! Block || validate(schedule).isNotEmpty) return false;
    final Window(:from, :to) = frequency.window;
    return !block.weekdays.containsAll(schedule.weekdays) ||
        timesFor(schedule.frequency)
            .any((t) => t.compareTo(from) < 0 || t.compareTo(to) > 0);
  }

  @override
  bool operator ==(Object other) =>
      other is Routine &&
      other.id == id &&
      other.name == name &&
      const ListEquality<RoutineEntry>().equals(other.entries, entries);

  @override
  int get hashCode =>
      Object.hash(id, name, const ListEquality<RoutineEntry>().hash(entries));
}

/// One alert of an entry on a given day.
class PlannedTask {
  const PlannedTask({required this.entry, required this.at});

  final RoutineEntry entry;
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is PlannedTask && other.entry == entry && other.at == at;

  @override
  int get hashCode => Object.hash(entry, at);
}

/// Everything [routine] asks for on [day], sorted by time. An entry whose
/// schedule is missing or incomplete (no days, no window) is never due.
List<PlannedTask> planFor(Routine routine, DateTime day) {
  final planned = <PlannedTask>[];
  for (final entry in routine.entries) {
    final schedule = routine.scheduleOf(entry);
    if (schedule == null || validate(schedule).isNotEmpty) continue;
    for (final at in dueOn(schedule, day)) {
      planned.add(PlannedTask(entry: entry, at: at));
    }
  }
  // List.sort is not stable, so break ties by the entry order.
  final order = {for (final (i, e) in routine.entries.indexed) e.id: i};
  planned.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0
        ? byTime
        : order[a.entry.id]!.compareTo(order[b.entry.id]!);
  });
  return planned;
}
