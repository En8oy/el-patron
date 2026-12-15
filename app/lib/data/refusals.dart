/// The routine to change or copy was deleted.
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
