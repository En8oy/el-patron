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
