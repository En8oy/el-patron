/// The routine to change, copy or play does not exist, or the one to save was
/// deleted.
class RoutineGone implements Exception {
  const RoutineGone();
}

/// The task to save was deleted. It stays deleted.
class TaskGone implements Exception {
  const TaskGone();
}

/// A task cannot stop being a time block: entries that inherit its schedule
/// have tasks inside.
class BlockInUse implements Exception {
  const BlockInUse(this.taskName, this.routines);

  final String taskName;

  /// The names of the routines with those entries.
  final List<String> routines;
}

/// The database was written by a newer version of the app, with tables that
/// this one does not know. It stays as it is.
class NewerDatabase implements Exception {
  const NewerDatabase(this.version);

  /// The version of its tables.
  final int version;

  @override
  String toString() =>
      'The database has version $version, which is newer than this app';
}
