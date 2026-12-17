import '../domain/supervision.dart';
import '../l10n/texts.dart';

extension PartText on Part {
  /// What to do, such as "Squats, 10 reps".
  String textIn(AppTexts t) => [
    if (name case final name? when name.trim().isNotEmpty) name.trim(),
    if (reps case final reps?) t.shortRepetitions(reps),
  ].join(', ');
}

/// A duration as a clock shows it, such as "0:36" or "1:05:00".
String clockText(int seconds) {
  String two(int number) => '$number'.padLeft(2, '0');
  final minutes = seconds ~/ 60;
  final rest = two(seconds % 60);
  return minutes < 60
      ? '$minutes:$rest'
      : '${minutes ~/ 60}:${two(minutes % 60)}:$rest';
}

extension SupervisionText on Supervision {
  /// Its parts and its time, such as "5 parts, 6 min". Without the time while
  /// a part has none.
  String summaryIn(AppTexts t) => [
    t.partCount(parts.length),
    if (knownTotal(this) case final total?) _durationText(total, t),
  ].join(', ');
}

String _durationText(int seconds, AppTexts t) => [
  if (seconds >= 3600) '${seconds ~/ 3600} ${t.hoursUnit}',
  if (seconds ~/ 60 % 60 != 0) '${seconds ~/ 60 % 60} ${t.minutesUnit}',
  if (seconds % 60 != 0) '${seconds % 60} ${t.secondsUnit}',
].join(' ');

extension SupervisionProblemMessage on FoundProblem {
  /// What to tell the person, and how to fix it. Parts count from 1.
  String messageIn(AppTexts t) {
    final number = (part ?? 0) + 1;
    return switch (problem) {
      SupervisionProblem.noParts => t.partsMissing,
      SupervisionProblem.tooManyParts => t.tooManyParts,
      SupervisionProblem.namelessPart => t.partNameless(number),
      SupervisionProblem.badReps => t.partBadRepetitions(number),
      SupervisionProblem.missingTime => t.partWithoutTime(number),
      SupervisionProblem.tooShort => t.partTooShort(number),
      SupervisionProblem.tooLong => t.partTooLong(number),
      SupervisionProblem.badRest when part == null => t.restTooLong,
      SupervisionProblem.badRest => t.partRestTooLong(number),
      SupervisionProblem.totalTooLong => t.supervisionTooLong,
    };
  }
}
