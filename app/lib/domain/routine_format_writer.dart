part of 'routine_format.dart';

class _Writer {
  const _Writer(this._routine, this._weekdays);

  final Routine _routine;

  /// Null for every day.
  final Set<int>? _weekdays;

  /// The file, also when the app would refuse it.
  String write() => const JsonEncoder.withIndent('  ').convert({
    'format': _format,
    'version': _version,
    'name': _routine.name,
    'tasks': [
      for (final entry in _routine.entries)
        if (_isWritten(entry) && !_goesInside(entry))
          {
            ..._task(entry.task, _routine.scheduleOf(entry)),
            if (entry.isBlock) ..._tasksIn(entry),
          },
    ],
  });

  Map<String, Object> _tasksIn(RoutineEntry block) {
    final tasks = [
      for (final entry in _routine.entriesIn(block))
        if (_isWritten(entry) && _goesInside(entry))
          _task(entry.task, entry.baseSchedule),
    ];
    return {if (tasks.isNotEmpty) 'tasks': tasks};
  }

  bool _isWritten(RoutineEntry entry) {
    final weekdays = _weekdays;
    if (weekdays == null) return true;
    final schedule = _routine.scheduleOf(entry);
    return schedule != null && schedule.weekdays.any(weekdays.contains);
  }

  /// Whether the file has [entry] inside its block. A block inside another is
  /// not allowed, and on a day that the block lacks nothing surrounds the entry.
  bool _goesInside(RoutineEntry entry) {
    final block = _routine.blockOf(entry);
    if (block == null || !block.isBlock || entry.isBlock) return false;
    final days = entry.baseSchedule?.weekdays ?? const <int>{};
    return _routine.scheduleOf(block)!.weekdays.containsAll(days);
  }

  Map<String, Object> _task(Task task, Schedule? schedule) {
    final supervision = task.supervision;
    return {
      'name': task.name,
      if (task.type != TaskType.other) 'type': _nameOf(_types, task.type),
      if (task.closing != defaultClosing(task.type))
        'closing': _nameOf(_closings, task.closing),
      if (task.alert case final alert?) 'alert': _nameOf(_alerts, alert),
      if (supervision == null) ...{
        'goal': ?switch (task.goal) {
          Minutes(:final value) => {'minutes': value},
          Repetitions(:final value) => {'reps': value},
          null => null,
        },
        if (task.steps.isNotEmpty) 'steps': task.steps,
      },
      if (task.messages.isNotEmpty) 'messages': task.messages,
      if (schedule != null) 'schedule': _schedule(schedule),
      if (supervision != null) 'supervision': _supervision(supervision),
    };
  }

  Map<String, Object> _schedule(Schedule schedule) {
    final days = [
      for (final MapEntry(key: name, value: day) in _days.entries)
        if (schedule.weekdays.contains(day) &&
            (_weekdays?.contains(day) ?? true))
          name,
    ];
    return {
      if (days.isNotEmpty) 'days': days,
      ...switch (schedule.frequency) {
        ExactTimes(:final times) => {
          'times': [for (final time in times) '$time'],
        },
        Every(:final minutes, :final window) => {
          'everyMinutes': minutes,
          ..._hours(window),
        },
        TimesPerDay(:final count, :final window) => {
          'timesPerDay': count,
          ..._hours(window),
        },
        Block(:final window) => {'block': true, ..._hours(window)},
      },
      'reminderMinutes': ?schedule.reminderMinutes,
    };
  }

  Map<String, Object> _hours(Window? window) => {
    if (window != null) ...{'from': '${window.from}', 'to': '${window.to}'},
  };

  Map<String, Object> _supervision(Supervision supervision) => {
    // The forms ignore a total that no part needs, so it can be any number.
    if (supervision.parts.any((part) => part.seconds == null))
      'totalSeconds': ?supervision.totalSeconds,
    if (supervision.restSeconds != 0) 'restSeconds': supervision.restSeconds,
    if (supervision.whenTimeEnds != WhenTimeEnds.advance)
      'whenTimeEnds': _nameOf(_timeEndings, supervision.whenTimeEnds),
    'parts': [
      for (final part in supervision.parts)
        {
          if (part.name case final name? when name.trim().isNotEmpty)
            'name': name,
          'reps': ?part.reps,
          'seconds': ?part.seconds,
          'restSeconds': ?part.restSeconds,
        },
    ],
  };

  String _nameOf<T>(Map<String, T> names, T value) =>
      names.entries.firstWhere((entry) => entry.value == value).key;
}
