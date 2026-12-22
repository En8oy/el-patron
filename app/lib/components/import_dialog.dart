import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/routine.dart';
import '../domain/routine_format.dart';
import '../l10n/texts.dart';
import 'confirm_dialog.dart';
import 'growing_button.dart';
import 'schedule_text.dart';

/// How many problems of a file are shown; the others are only counted.
const _shownProblems = 5;

/// Says what [routine], read from a file, has, and asks whether to save it.
/// Closing the dialog in any other way than with its button means no.
Future<bool> askImport(
  BuildContext context,
  Routine routine, {
  required bool nameTaken,
}) async {
  final texts = context.texts;
  final tasks = texts.taskCount(routine.entries.length);
  final days = daysText({
    for (final entry in routine.entries)
      ...?routine.scheduleOf(entry)?.weekdays,
  }, texts);
  final wanted = await showAppDialog<bool>(
    context,
    title: texts.importQuestion(routine.name),
    message: [
      days == null ? '$tasks.' : texts.importSummary(tasks, days),
      texts.importAdds,
      if (nameTaken) texts.importNameTaken,
    ].join('\n'),
    cancel: texts.cancel,
    builder: (context) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        GrowingButton(
          label: texts.cancel,
          onPressed: () => Navigator.pop(context, false),
        ),
        GrowingButton(
          label: texts.importRoutine,
          variant: ShadButtonVariant.primary,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return wanted ?? false;
}

/// Says why a file cannot be imported.
Future<void> showNotRead(BuildContext context, List<FormatProblem> problems) {
  final texts = context.texts;
  final more = problems.length - _shownProblems;
  return showAppDialog<void>(
    context,
    title: texts.fileNotUsable,
    message: [
      for (final problem in problems.take(_shownProblems))
        switch (problem.issue) {
          // About the whole file: a place would not help.
          FormatIssue.notJson ||
          FormatIssue.tooLarge ||
          FormatIssue.notARoutine ||
          FormatIssue.newerVersion => issueText(problem.issue, texts),
          _ => '${problem.place}: ${issueText(problem.issue, texts)}',
        },
      if (more > 0) texts.moreProblems(more),
    ].join('\n'),
    cancel: texts.close,
    builder: (context) => Wrap(
      children: [
        GrowingButton(
          label: texts.close,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}

/// What is wrong, in the words of the person.
String issueText(FormatIssue issue, AppTexts t) => switch (issue) {
  FormatIssue.notJson => t.issueNotJson,
  FormatIssue.tooLarge => t.issueTooLarge,
  FormatIssue.notARoutine => t.issueNotARoutine,
  FormatIssue.newerVersion => t.issueNewerVersion,
  FormatIssue.missing => t.issueMissing,
  FormatIssue.wrongType => t.issueWrongType,
  FormatIssue.unknownValue => t.issueUnknownValue,
  FormatIssue.outOfRange => t.issueOutOfRange,
  FormatIssue.tooLong => t.issueTooLong,
  FormatIssue.tooMany => t.issueTooMany,
  FormatIssue.notAllowedHere => t.issueNotAllowedHere,
  FormatIssue.badSchedule => t.issueBadSchedule,
  FormatIssue.badSupervision => t.issueBadSupervision,
};
