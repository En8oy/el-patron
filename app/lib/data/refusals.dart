/// The routine to change, copy or play does not exist.
class RoutineGone implements Exception {
  const RoutineGone();
}

/// A task cannot stop being a time block: entries that inherit its schedule
/// have tasks inside.
class BlockInUse implements Exception {
  const BlockInUse(this.taskName, this.routines);

  final String taskName;

  /// The names of the routines with those entries.
  final List<String> routines;
}
