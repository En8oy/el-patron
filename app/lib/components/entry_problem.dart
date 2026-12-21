import '../domain/routine.dart';
import '../domain/schedule.dart';
import '../l10n/texts.dart';
import 'schedule_editor.dart';

/// Why the task cannot stop being a time block, see `BlockInUse`.
String blockInUseText(String taskName, List<String> routines, AppTexts t) =>
    t.blockInUse(taskName, listed(routines, t));

/// What to tell the person about entries that do not work. The plan of a day
/// leaves out those with a schedule problem without a word.
extension EntryProblems on Routine {
  /// What is wrong with how [entry] and its block fit together, if anything.
  String? fitProblemOf(RoutineEntry entry, AppTexts t) {
    final block = blockOf(entry);
    if (block != null && entry.isBlock) {
      return t.blockInsideBlock(block.task.name);
    }
    if (block != null && !block.isBlock) {
      return t.noLongerABlock(block.task.name);
    }
    if (!entry.isBlock && entriesIn(entry).isNotEmpty) {
      return t.mustBeABlock;
    }
    return null;
  }

  /// Whether [entry] has a schedule that it can follow.
  bool canAlert(RoutineEntry entry) {
    final schedule = scheduleOf(entry);
    return schedule != null && validate(schedule).isEmpty;
  }

  /// Whether [entry] lacks days or hours once its block fills in what it can,
  /// as after a sync that took them away. Only the person can choose them.
  bool needsWhen(RoutineEntry entry) {
    final schedule = scheduleOf(entry);
    if (schedule == null) return true;
    return validate(schedule).any(
      (problem) =>
          problem == ScheduleProblem.noDays ||
          problem == ScheduleProblem.noWindow,
    );
  }

  /// Everything wrong with [entry], for the list of the routine.
  String? warningFor(RoutineEntry entry, AppTexts t) {
    final fit = fitProblemOf(entry, t);
    if (canAlert(entry)) return fit;
    final schedule = scheduleOf(entry);
    final reason =
        fit ??
        (schedule == null
            ? t.taskWithoutSchedule
            : '${validate(schedule).first.messageIn(t)}.');
    return t.willNotAlert(reason);
  }
}
