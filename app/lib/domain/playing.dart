import 'package:collection/collection.dart';

import 'activation.dart';
import 'routine.dart';

/// The routine that plays at a moment, and what comes after it.
class Playing {
  const Playing({required this.routine, this.until, this.next});

  final Routine routine;

  /// The last day it plays, or null while it has no end.
  final DateTime? until;

  /// What plays after [until]. Null when nothing does, and without an end.
  final Routine? next;
}

/// A routine that plays again, once the day [after] is over.
typedef Return = ({Routine routine, DateTime after});

/// Which of the [routines] is the next to play by itself when nothing plays at
/// [now], as when the one that did is deleted and not among them any more.
/// Null when none does until the person plays one.
Return? returnAfter(
  List<Activation> history,
  List<Routine> routines,
  DateTime now,
) {
  // From one activation in the way to the next, until one is of a routine that
  // is there. One without an end stays in the way.
  var active = activeAt(history, now);
  while (true) {
    final end = active?.endsAt;
    if (end == null) return null;
    final after = active!.until!;
    active = activeAt(history, end);
    final routine = routines.firstWhereOrNull((r) => r.id == active?.routineId);
    if (routine != null) return (routine: routine, after: after);
  }
}

/// What plays at [now], or null when nothing does. [history] holds every
/// activation and [routines] the routines that exist.
Playing? playingAt(
  List<Activation> history,
  List<Routine> routines,
  DateTime now,
) {
  Routine? routineOf(Activation? activation) =>
      routines.firstWhereOrNull((r) => r.id == activation?.routineId);

  final active = activeAt(history, now);
  final routine = routineOf(active);
  if (routine == null) return null;
  final end = active!.endsAt;
  return Playing(
    routine: routine,
    until: active.until,
    next: end == null ? null : routineOf(activeAt(history, end)),
  );
}
