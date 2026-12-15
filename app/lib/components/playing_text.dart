import 'package:intl/intl.dart';

import '../domain/playing.dart';
import '../domain/routine.dart';
import '../l10n/texts.dart';

/// Such as "Tuesday, December 15", with the year when it is not that of [now].
/// In Spanish it has no capital, as inside a sentence.
String dayText(DateTime day, {required DateTime now, required AppTexts t}) =>
    (day.year == now.year
            ? DateFormat.MMMMEEEEd(t.localeName)
            : DateFormat.yMMMMEEEEd(t.localeName))
        .format(day);

/// What deleting the [routine] that plays does to what plays. [next] is what
/// returns then, see [returnAfter].
String deletingPlayingText(
  Routine routine,
  Return? next, {
  required DateTime now,
  required AppTexts t,
}) => next == null
    ? t.deletingPlaying(routine.name)
    : t.deletingPlayingUntil(
        routine.name,
        dayText(next.after, now: now, t: t),
        next.routine.name,
      );

extension PlayingText on Playing {
  /// Such as "Vacation is playing until Friday, December 18".
  String status(DateTime now, AppTexts t) => switch (until) {
    null => t.routinePlays(routine.name),
    final until => t.routinePlaysUntil(
      routine.name,
      dayText(until, now: now, t: t),
    ),
  };

  /// What happens after the last day, or null when there is none.
  String? afterwards(AppTexts t) => until == null ? null : _afterwards(t);

  /// How long it plays, in a few words of its own.
  String duration(DateTime now, AppTexts t) => switch (until) {
    null => t.untilYouChangeIt,
    final until => t.untilDay(dayText(until, now: now, t: t), _afterwards(t)),
  };

  String _afterwards(AppTexts t) => switch (next) {
    null => t.thenNoRoutine,
    final next when next.id == routine.id => t.thenItKeepsPlaying,
    final next => t.thenRoutineReturns(next.name),
  };
}
