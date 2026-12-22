part of 'routine_format.dart';

/// A task as the file has it, before equal ones become one.
typedef _Found = ({
  String entryId,
  String? blockEntryId,
  Task content,
  Schedule? schedule,
});

class _Reader {
  final _problems = _Problems();
  final _found = <_Found>[];

  ReadResult read(String text) {
    _Fields? file;
    try {
      file = _open(text);
    } on FormatException catch (e) {
      _problems.add('', FormatIssue.notJson, _notJson(text, e.offset));
    }
    final name = file == null ? null : _file(file);
    return _problems.count > 0
        ? NotRead(_problems.kept, total: _problems.count)
        : ReadRoutine(_routine(name!));
  }

  /// The file, if it is a routine that this version can read.
  _Fields? _open(String text) {
    if (text.length > maxRoutineBytes ||
        utf8.encode(text).length > maxRoutineBytes) {
      _problems.add(
        '',
        FormatIssue.tooLarge,
        'must have at most $maxRoutineBytes bytes',
      );
      return null;
    }
    final root = jsonDecode(text);
    if (root is! Map<String, dynamic>) {
      _problems.add(
        '',
        FormatIssue.notARoutine,
        'must be an object, between { and }, with "format": "$_format"',
      );
      return null;
    }
    final file = _Fields('', root, _problems);
    if (file['format'] != _format) {
      file.refuse('format', FormatIssue.notARoutine, 'must be "$_format"');
      return null;
    }
    if (file['version'] case final int version when version > _version) {
      file.refuse(
        'version',
        FormatIssue.newerVersion,
        'is newer than this app, which reads up to $_version: update the app',
      );
      return null;
    }
    return file;
  }

  String _notJson(String text, int? offset) {
    var where = '';
    if (offset != null) {
      final before = text.substring(0, offset.clamp(0, text.length));
      final line = '\n'.allMatches(before).length + 1;
      final column = before.length - before.lastIndexOf('\n');
      where = ' The mistake is near line $line, column $column.';
    }
    return 'must be only valid JSON, without any other text around it.$where';
  }

  /// Reads the tasks, and gives the name of the routine.
  String? _file(_Fields file) {
    if (file.demand('version')) file.whole('version', _version, _version);
    file.demand('name');
    final name = file.text('name');
    if (_countTasks(file['tasks']) > _maxTasks) {
      file.refuse(
        'tasks',
        FormatIssue.tooMany,
        'must be at most $_maxTasks, counting the ones inside blocks',
      );
    }
    file.list('tasks', _topTask);
    return name;
  }

  /// Blocks have one level, so it does not look further.
  int _countTasks(Object? tasks) {
    if (tasks is! List) return 0;
    var count = tasks.length;
    for (final task in tasks) {
      if (task case {'tasks': final List inside}) count += inside.length;
    }
    return count;
  }

  _Found? _topTask(String place, Object? value) {
    final task = _object(place, value, _problems);
    if (task == null) return null;
    final found = _task(task);
    _found.add(found);
    if (task.has('tasks')) {
      if (!_meansBlock(task['schedule'])) {
        task.refuse(
          'tasks',
          FormatIssue.notAllowedHere,
          'can only be in a task whose schedule has "block": true',
        );
      }
      // Read all the same, to find every problem.
      task.list('tasks', (place, value) => _taskInside(place, value, found));
    }
    return found;
  }

  _Found? _taskInside(String place, Object? value, _Found block) {
    final task = _object(place, value, _problems);
    if (task == null) return null;
    final found = _task(task, block: block);
    _found.add(found);
    if (task.has('tasks')) {
      task.refuse(
        'tasks',
        FormatIssue.notAllowedHere,
        'cannot be in a task that is already inside a block',
      );
    }
    return found;
  }

  bool _meansBlock(Object? schedule) =>
      schedule is Map && (schedule['block'] ?? false) != false;

  _Found _task(_Fields task, {_Found? block}) {
    task.demand('name');
    final name = task.text('name');
    final type = task.oneOf('type', _types) ?? TaskType.other;
    final closing = task.oneOf('closing', _closings) ?? defaultClosing(type);
    if (task.has('supervision')) {
      for (final simple in ['goal', 'steps']) {
        if (!task.has(simple)) continue;
        task.refuse(
          simple,
          FormatIssue.notAllowedHere,
          'cannot be together with supervision: leave one of them out',
        );
      }
    }
    final content = Task(
      id: '',
      name: name ?? '',
      type: type,
      closing: closing,
      goal: _goal(task.object('goal')),
      messages: _texts(task, 'messages', newLines: true),
      steps: _texts(task, 'steps'),
      supervision: _supervision(task.object('supervision')),
      alert: task.oneOf('alert', _alerts),
    );
    return (
      entryId: newId(),
      blockEntryId: block?.entryId,
      content: content,
      schedule: _schedule(task.object('schedule'), block),
    );
  }

  List<String> _texts(_Fields task, String name, {bool newLines = false}) =>
      task.list(
        name,
        (place, value) => _text(
          place,
          value,
          _problems,
          max: _maxTextLength,
          newLines: newLines,
        ),
        max: _maxTexts,
      ) ??
      const [];

  Goal? _goal(_Fields? goal) {
    if (goal == null) return null;
    final minutes = goal.whole('minutes', 1, _maxAmount);
    final reps = goal.whole('reps', 1, _maxAmount);
    if (goal.has('minutes') == goal.has('reps')) {
      _problems.add(
        goal.place,
        goal.has('reps') ? FormatIssue.notAllowedHere : FormatIssue.missing,
        'must have either minutes or reps, and only one of them',
      );
    }
    if (minutes != null) return Minutes(minutes);
    return reps == null ? null : Repetitions(reps);
  }

  /// What is wrong is replaced by something right until the end, so that the
  /// rest can be checked without blaming it for the same mistake.
  Schedule? _schedule(_Fields? fields, _Found? block) {
    if (fields == null) return null;
    final before = _problems.count;
    final days = fields.list(
      'days',
      (place, value) => _known(place, value, _days, _problems),
    );
    final badDays = _problems.count > before;
    final schedule = Schedule(
      weekdays: badDays ? const {1} : {...?days},
      frequency: _frequency(fields, insideBlock: block != null),
      reminderMinutes: fields.whole('reminderMinutes', 1, _maxReminderMinutes),
    );
    final wrong = validate(schedule, insideBlock: block != null);
    for (final problem in wrong) {
      _refuseSchedule(fields, problem);
    }
    // As in the forms, the hours that the block lends also count.
    final lender = block?.schedule;
    if (wrong.isEmpty && lender?.frequency is Block) {
      for (final problem in validate(schedule.within(lender))) {
        _refuseSchedule(fields, problem);
      }
    }
    return _problems.count > before ? null : schedule;
  }

  static const _kinds = ['times', 'everyMinutes', 'timesPerDay', 'block'];
  static const _anyTime = ExactTimes([ClockTime(0, 0)]);

  Frequency _frequency(_Fields fields, {required bool insideBlock}) {
    final before = _problems.count;
    final times = fields.list(
      'times',
      (place, value) => _clock(place, value, _problems),
    );
    final every = fields.whole('everyMinutes', _minGapMinutes, _maxAmount);
    final count = fields.whole('timesPerDay', 1, _maxAmount);
    if (fields.has('block') && fields['block'] is! bool) {
      fields.refuse('block', FormatIssue.wrongType, 'must be true');
    }
    final from = fields.clock('from');
    final to = fields.clock('to');

    final given = [
      for (final kind in _kinds)
        if (fields.has(kind) && (kind != 'block' || fields[kind] != false))
          kind,
    ];
    final kind = given.length == 1 ? given.single : null;
    if (kind == null) {
      _problems.add(
        fields.place,
        FormatIssue.badSchedule,
        'must have exactly one of times, everyMinutes, timesPerDay or '
        '"block": true',
      );
    }
    if (kind == 'block' && insideBlock) {
      fields.refuse(
        'block',
        FormatIssue.notAllowedHere,
        'cannot be in a task inside a block: move it outside',
      );
    }
    if (kind == 'times') {
      for (final hour in ['from', 'to']) {
        if (!fields.has(hour)) continue;
        fields.refuse(
          hour,
          FormatIssue.notAllowedHere,
          'cannot be together with times: leave it out',
        );
      }
    } else if (fields.has('from') != fields.has('to') ||
        kind == 'block' && !fields.has('from')) {
      _problems.add(
        fields.place,
        FormatIssue.badSchedule,
        'must have both from and to',
      );
    }
    if (_problems.count > before) {
      // Nothing else will look at these hours.
      if (from != null && to != null && from.minutes >= to.minutes) {
        _refuseSchedule(fields, ScheduleProblem.windowBackwards);
      }
      return _anyTime;
    }

    final window = from == null ? null : Window(from, to!);
    return switch (kind) {
      'everyMinutes' => Every(every!, window: window),
      'timesPerDay' => TimesPerDay(count!, window: window),
      'block' => Block(window!),
      _ => ExactTimes(times!.toSet().toList()),
    };
  }

  void _refuseSchedule(_Fields fields, ScheduleProblem problem) {
    final (name, detail) = switch (problem) {
      ScheduleProblem.noDays => (
        'days',
        'must have at least one day, such as ["mon"]',
      ),
      ScheduleProblem.noTimes => (
        'times',
        'must have at least one time, such as ["08:00"]',
      ),
      ScheduleProblem.noWindow => (null, 'must have both from and to'),
      ScheduleProblem.windowBackwards => (
        'to',
        'must be later than from, on the same day',
      ),
      ScheduleProblem.tooOften => (
        fields.has('times') ? 'times' : 'timesPerDay',
        'must leave at least $_minGapMinutes minutes between alerts',
      ),
    };
    _problems.add(
      name == null ? fields.place : fields.at(name),
      FormatIssue.badSchedule,
      detail,
    );
  }

  /// As in [_schedule], what is wrong is replaced by something right. It also
  /// keeps numbers without sense away from the sums.
  Supervision? _supervision(_Fields? fields) {
    if (fields == null) return null;
    final before = _problems.count;
    final total = fields.whole(
      'totalSeconds',
      _minPartSeconds,
      _maxTotalSeconds,
    );
    final rest = fields.whole('restSeconds', 0, _maxRestSeconds);
    final whenTimeEnds = fields.oneOf('whenTimeEnds', _timeEndings);
    fields.demand('parts');
    final parts = fields.list('parts', _part);
    final supervision = Supervision(
      parts: parts ?? const [_anyPart],
      totalSeconds: fields.has('totalSeconds')
          ? total ?? _maxTotalSeconds
          : null,
      restSeconds: rest ?? 0,
      whenTimeEnds: whenTimeEnds ?? WhenTimeEnds.advance,
    );
    final sure = _problems.count == before;
    for (final (:problem, :part) in problemsOf(supervision)) {
      // The shares mean nothing while a number is wrong.
      if (sure || _apartFromShares.contains(problem)) {
        _refuseSupervision(fields, problem, part);
      }
    }
    return _problems.count > before ? null : supervision;
  }

  static const _anyPart = Part(name: 'x', seconds: 60);
  static const _apartFromShares = {
    SupervisionProblem.noParts,
    SupervisionProblem.tooManyParts,
    SupervisionProblem.namelessPart,
    SupervisionProblem.missingTime,
  };

  /// Never null, so that the parts keep their places.
  Part _part(String place, Object? value) {
    final part = _object(place, value, _problems);
    if (part == null) return _anyPart;
    final name = part.text('name');
    final reps = part.whole('reps', 1, _maxAmount);
    final seconds = part.whole('seconds', _minPartSeconds, _maxPartSeconds);
    return Part(
      name: part.has('name') ? name ?? _anyPart.name : null,
      reps: part.has('reps') ? reps ?? 1 : null,
      seconds: part.has('seconds') ? seconds ?? _anyPart.seconds : null,
      restSeconds: part.whole('restSeconds', 0, _maxRestSeconds),
    );
  }

  void _refuseSupervision(
    _Fields fields,
    SupervisionProblem problem,
    int? part,
  ) {
    final parts = fields.at('parts');
    final detail = switch (problem) {
      SupervisionProblem.noParts => 'must have at least one part',
      SupervisionProblem.tooManyParts => 'must have at most $_maxParts parts',
      SupervisionProblem.namelessPart => 'must have a name or reps',
      SupervisionProblem.badReps => 'must have reps from 1 to $_maxAmount',
      SupervisionProblem.missingTime =>
        'must have seconds, because the supervision has no totalSeconds',
      SupervisionProblem.tooShort =>
        'gets less than $_minPartSeconds seconds: raise totalSeconds, or '
            'lower the rests or the seconds of other parts',
      SupervisionProblem.tooLong =>
        'gets more than $_maxPartSeconds seconds: lower totalSeconds, or add '
            'parts',
      SupervisionProblem.badRest =>
        'must have rests from 0 to $_maxRestSeconds seconds',
      SupervisionProblem.totalTooLong =>
        'must take at most $_maxTotalSeconds seconds, parts and rests together',
    };
    _problems.add(
      switch (problem) {
        SupervisionProblem.noParts || SupervisionProblem.tooManyParts => parts,
        _ => part == null ? fields.place : '$parts[$part]',
      },
      problem == SupervisionProblem.tooManyParts
          ? FormatIssue.tooMany
          : FormatIssue.badSupervision,
      detail,
    );
  }

  Routine _routine(String name) {
    final tasks = {
      for (final MapEntry(key: content, value: equal) in groupBy(
        _found,
        (found) => found.content,
      ).entries)
        content: _withSchedule(content, _usualOf(equal)),
    };
    return Routine(
      id: newId(),
      name: name,
      entries: [
        for (final found in _found)
          RoutineEntry(
            id: found.entryId,
            task: tasks[found.content]!,
            blockEntryId: found.blockEntryId,
            ownSchedule: found.schedule == tasks[found.content]!.usualSchedule
                ? null
                : found.schedule,
          ),
      ],
    );
  }

  /// The first schedule that needs no block. None when one of the [equal] tasks
  /// has no schedule, because it would follow the usual one.
  Schedule? _usualOf(List<_Found> equal) {
    final schedules = [for (final found in equal) ?found.schedule];
    if (schedules.length < equal.length) return null;
    return schedules.firstWhereOrNull((s) => validate(s).isEmpty);
  }

  Task _withSchedule(Task content, Schedule? usual) => Task(
    id: newId(),
    name: content.name,
    type: content.type,
    closing: content.closing,
    goal: content.goal,
    messages: content.messages,
    steps: content.steps,
    usualSchedule: usual,
    supervision: content.supervision,
    alert: content.alert,
  );
}
