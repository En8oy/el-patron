/// A moment when a routine was played, or when everything was paused.
class Activation {
  const Activation({
    required this.id,
    required this.routineId,
    required this.startedAt,
    this.until,
  });

  final String id;

  /// Null means paused.
  final String? routineId;
  final DateTime startedAt;

  /// The last day it is active. Its time of day is ignored.
  final DateTime? until;

  /// The first moment it is no longer active, if it ever ends.
  DateTime? get _endsAt {
    final last = until;
    // Not a 24 hour step: a day can last 23 or 25 hours.
    return last == null ? null : DateTime(last.year, last.month, last.day + 1);
  }

  @override
  bool operator ==(Object other) =>
      other is Activation &&
      other.id == id &&
      other.routineId == routineId &&
      other.startedAt == startedAt &&
      other.until == until;

  @override
  int get hashCode => Object.hash(id, routineId, startedAt, until);

  bool _isActiveAt(DateTime now) {
    final end = _endsAt;
    return !startedAt.isAfter(now) && (end == null || now.isBefore(end));
  }
}

/// The latest activation that has started and has not passed its end, or null
/// when there is none. A null [Activation.routineId] in the result is a pause.
Activation? activeAt(List<Activation> history, DateTime now) {
  Activation? active;
  for (final candidate in history) {
    if (!candidate._isActiveAt(now)) continue;
    if (active == null || !candidate.startedAt.isBefore(active.startedAt)) {
      active = candidate;
    }
  }
  return active;
}
