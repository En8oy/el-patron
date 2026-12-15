import '../domain/routine.dart';
import '../domain/schedule.dart';
import 'schedule_editor.dart';
import 'schedule_text.dart';

/// Why the task cannot stop being a time block, see `BlockInUse`.
String blockInUseText(String taskName, List<String> routines) =>
    '$taskName has tasks inside in ${listed(routines)}. Its usual schedule must '
    'stay a time block until they are taken out.';

/// What to tell the person about entries that do not work. The plan of a day
/// leaves out those with a schedule problem without a word.
extension EntryProblems on Routine {
  /// What is wrong with how [entry] and its block fit together, if anything.
  String? fitProblemOf(RoutineEntry entry) {
    final block = blockOf(entry);
    if (block != null && entry.isBlock) {
      return 'A time block cannot go inside another. Take it out of '
          '${block.task.name}.';
    }
    if (block != null && !block.isBlock) {
      return '${block.task.name} is not a time block any more. Make it one '
          'again, or take this task out of it.';
    }
    if (!entry.isBlock && entriesIn(entry).isNotEmpty) {
      return 'It has tasks inside, so it must be a time block. Take them out '
          'first to change that.';
    }
    return null;
  }

  /// Whether [entry] has a schedule that it can follow.
  bool canAlert(RoutineEntry entry) {
    final schedule = scheduleOf(entry);
    return schedule != null && validate(schedule).isEmpty;
  }

  /// Everything wrong with [entry], for the list of the routine.
  String? warningFor(RoutineEntry entry) {
    final fit = fitProblemOf(entry);
    if (canAlert(entry)) return fit;
    final schedule = scheduleOf(entry);
    final reason =
        fit ??
        (schedule == null
            ? 'It has no schedule. Open it and set one.'
            : '${validate(schedule).first.message}.');
    return 'It will not alert. $reason';
  }
}
