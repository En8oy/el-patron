import 'package:collection/collection.dart';

import 'routine.dart';
import 'schedule.dart';

/// A task of one day, with all its alerts.
class DayTask {
  const DayTask({
    required this.entry,
    required this.alerts,
    this.blockEnd,
    this.inside = const [],
  });

  final RoutineEntry entry;

  /// When it alerts, sorted. There is at least one.
  final List<DateTime> alerts;

  /// When a block ends. Null for other tasks.
  final DateTime? blockEnd;

  /// The tasks inside a block.
  final List<DayTask> inside;

  /// The first alert after [now], if any is left.
  DateTime? nextAlert(DateTime now) =>
      alerts.firstWhereOrNull((at) => at.isAfter(now));

  /// The alert to show at [now]: the next one, or the last when all passed.
  DateTime alertToShow(DateTime now) => nextAlert(now) ?? alerts.last;

  /// Whether nothing of it is left at [now].
  bool isOver(DateTime now) =>
      nextAlert(now) == null && !(blockEnd?.isAfter(now) ?? false);
}

/// What [routine] asks for on the day of [now], one item per task, in the
/// order of the alerts to show. The tasks of a block that is due that day are
/// inside it.
List<DayTask> dayOf(Routine routine, DateTime now) {
  final alerts = <RoutineEntry, List<DateTime>>{};
  for (final planned in planFor(routine, now)) {
    alerts.putIfAbsent(planned.entry, () => []).add(planned.at);
  }

  /// The block that [entry] is shown in, if any. A block is never inside
  /// another.
  RoutineEntry? blockOf(RoutineEntry entry) {
    if (entry.isBlock) return null;
    final block = routine.blockOf(entry);
    return block != null && block.isBlock && alerts.containsKey(block)
        ? block
        : null;
  }

  DayTask item(RoutineEntry entry) => DayTask(
    entry: entry,
    alerts: alerts[entry]!,
    blockEnd: switch (routine.scheduleOf(entry)!.frequency) {
      Block(:final window) => DateTime(
        now.year,
        now.month,
        now.day,
        window.to.hour,
        window.to.minute,
      ),
      _ => null,
    },
    inside: _inOrder([
      for (final other in alerts.keys)
        if (blockOf(other) == entry) item(other),
    ], now),
  );

  return _inOrder([
    for (final entry in alerts.keys)
      if (blockOf(entry) == null) item(entry),
  ], now);
}

List<DayTask> _inOrder(List<DayTask> tasks, DateTime now) {
  // A block goes where the next alert in it goes.
  DateTime place(DayTask task) {
    final all = [task, ...task.inside];
    return all.map((t) => t.nextAlert(now)).nonNulls.minOrNull ??
        all.map((t) => t.alertToShow(now)).max;
  }

  // Not List.sort, which is not stable.
  mergeSort(tasks, compare: (a, b) => place(a).compareTo(place(b)));
  return tasks;
}

/// The next moment after [now] when the day of [routine] looks different: an
/// alert passes, a block ends or the day changes.
DateTime nextChange(Routine? routine, DateTime now) {
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  if (routine == null) return tomorrow;
  return [
    for (final task in dayOf(routine, now))
      for (final t in [task, ...task.inside]) ...[
        ?t.nextAlert(now),
        if (t.blockEnd case final end? when end.isAfter(now)) end,
      ],
    tomorrow,
  ].min;
}
