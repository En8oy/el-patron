import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/routine_format.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

const everyDay = {1, 2, 3, 4, 5, 6, 7};

/// The `json` blocks of a page of the repository.
List<String> examplesOf(String page) => [
  for (final match in RegExp(
    r'```json\r?\n(.*?)```',
    dotAll: true,
  ).allMatches(File('../$page').readAsStringSync()))
    match[1]!,
];

final guideExamples = examplesOf('docs/routine-format.md');
final specExample = examplesOf(
  'docs/superpowers/specs/2026-12-17-supervised-tasks-design.md',
).single;

Routine read(String text) => switch (readRoutine(text)) {
  ReadRoutine(:final routine) => routine,
  NotRead(:final problems) => fail('Not read: ${described(problems)}'),
};

String write(Routine routine, {Set<int>? weekdays}) => switch (writeRoutine(
  routine,
  weekdays: weekdays,
)) {
  WrittenRoutine(:final text) => text,
  NotWritten(:final problems) => fail('Not written: ${described(problems)}'),
};

List<String> described(List<FormatProblem> problems) => [
  for (final p in problems) '${p.place}: ${p.issue.name}',
];

/// The place and issue of each problem in [file], which is text or JSON.
List<String> problemsIn(Object? file) =>
    switch (readRoutine(file is String ? file : jsonEncode(file))) {
      ReadRoutine() => [],
      NotRead(:final problems) => described(problems),
    };

List<String> problemsWriting(Routine routine, {Set<int>? weekdays}) =>
    switch (writeRoutine(routine, weekdays: weekdays)) {
      WrittenRoutine() => [],
      NotWritten(:final problems) => described(problems),
    };

/// The [routine] with its identifiers replaced by their order.
Routine withoutIds(Routine routine) {
  final entries = [for (final e in routine.entries) e.id];
  final tasks = <String>[];
  String taskId(Task task) {
    if (!tasks.contains(task.id)) tasks.add(task.id);
    return 'task ${tasks.indexOf(task.id)}';
  }

  return Routine(
    id: '',
    name: routine.name,
    entries: [
      for (final e in routine.entries)
        RoutineEntry(
          id: 'entry ${entries.indexOf(e.id)}',
          task: Task(
            id: taskId(e.task),
            name: e.task.name,
            type: e.task.type,
            closing: e.task.closing,
            goal: e.task.goal,
            messages: e.task.messages,
            steps: e.task.steps,
            usualSchedule: e.task.usualSchedule,
            supervision: e.task.supervision,
            alert: e.task.alert,
          ),
          blockEntryId: e.blockEntryId == null
              ? null
              : 'entry ${entries.indexOf(e.blockEntryId!)}',
          ownSchedule: e.ownSchedule,
        ),
    ],
  );
}

/// What is due on each day of a week. Ties have no order of their own.
List<List<String>> weekOf(Routine routine) => [
  for (var day = 14; day <= 20; day++)
    [
      for (final p in planFor(routine, DateTime(2026, 12, day)))
        '${p.at.hour}:${p.at.minute} ${p.entry.task.name}',
    ]..sort(),
];

Map<String, dynamic> file([List<Object?> tasks = const []]) => {
  'format': 'el-patron-routine',
  'version': 1,
  'name': 'Week',
  'tasks': tasks,
};

Map<String, dynamic> named(Map<String, Object?> fields) => {
  'name': 'A',
  ...fields,
};

/// The problems of a file with one task that has a name and [fields].
List<String> inTask(Map<String, Object?> fields) =>
    problemsIn(file([named(fields)]));

List<String> inSchedule(Map<String, Object?> fields) =>
    inTask({'schedule': fields});

List<String> inSupervision(Map<String, Object?> fields) =>
    inTask({'supervision': fields});

/// The problems of a task with [schedule] inside a block from 8:00 to 9:00.
List<String> inBlock(Map<String, Object?> schedule) => inTask({
  'schedule': {
    'days': ['mon'],
    'block': true,
    'from': '08:00',
    'to': '09:00',
  },
  'tasks': [
    {'name': 'B', 'schedule': schedule},
  ],
});

Task task(
  String name, {
  Schedule? usual,
  Goal? goal,
  List<String> steps = const [],
  Supervision? supervision,
}) => Task(
  id: name,
  name: name,
  type: TaskType.other,
  closing: Closing.optionalNote,
  goal: goal,
  steps: steps,
  usualSchedule: usual,
  supervision: supervision,
);

Schedule at(int hour, Set<int> days) =>
    Schedule(weekdays: days, frequency: ExactTimes([ClockTime(hour, 0)]));

Schedule blockOn(Set<int> days) => Schedule(
  weekdays: days,
  frequency: const Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
);

const twice = Schedule(weekdays: {}, frequency: TimesPerDay(2));

Routine routineOf(List<RoutineEntry> entries) =>
    Routine(id: 'r', name: 'Week', entries: entries);

List<dynamic> tasksIn(String text) =>
    (jsonDecode(text) as Map<String, dynamic>)['tasks'] as List<dynamic>;

void main() {
  group('the examples', () {
    test('the guide has three, and the spec one', () {
      expect(guideExamples, hasLength(3));
      expect(specExample, contains('Escalón'));
    });

    for (final (i, example) in [...guideExamples, specExample].indexed) {
      test('example $i is read, and the same after writing it', () {
        final routine = read(example);
        expect(routine.entries, isNotEmpty);
        expect(withoutIds(read(write(routine))), withoutIds(routine));
      });
    }

    test('the one of the spec means what the spec says', () {
      final routine = read(specExample);
      expect(routine.name, 'Mi semana');
      final [water, ladder, work, stretch] = routine.entries;

      expect(
        water.task.usualSchedule,
        const Schedule(
          weekdays: {1, 2},
          frequency: Every(
            60,
            window: Window(ClockTime(9, 0), ClockTime(16, 0)),
          ),
        ),
      );
      expect(ladder.task.name, 'Escalón');
      expect(ladder.task.type, TaskType.exercise);
      expect(ladder.task.closing, Closing.quantity);
      expect(ladder.task.messages, ['El piso te espera.']);
      expect(ladder.task.usualSchedule!.reminderMinutes, 10);
      expect(
        ladder.task.supervision,
        const Supervision(
          totalSeconds: 360,
          restSeconds: 15,
          parts: [
            Part(reps: 3),
            Part(reps: 4),
            Part(reps: 5),
            Part(reps: 6),
            Part(reps: 7),
          ],
        ),
      );
      expect(work.isBlock, isTrue);
      expect(stretch.blockEntryId, work.id);
      expect(stretch.task.goal, const Minutes(5));
      expect(stretch.task.usualSchedule, isNull);
      expect(
        stretch.ownSchedule,
        const Schedule(weekdays: {}, frequency: TimesPerDay(3)),
      );
      expect(
        weekOf(routine).first,
        [
          for (var hour = 10; hour <= 16; hour++) '$hour:0 Tomar agua',
          '12:0 Estirarme',
          '16:0 Estirarme',
          '8:0 Estirarme',
          '8:0 Trabajo',
          '9:0 Tomar agua',
        ]..sort(),
      );
    });
  });

  group('reading', () {
    test('two readings never share an identifier', () {
      List<String> ids(Routine r) => [
        r.id,
        for (final e in r.entries) ...[e.id, e.task.id],
      ];
      final all = [...ids(read(specExample)), ...ids(read(specExample))];
      expect(all.toSet(), hasLength(all.length));
    });

    test('a routine without tasks is valid', () {
      expect(read(jsonEncode(file())).entries, isEmpty);
      expect(problemsIn(file()..remove('tasks')), isEmpty);
    });

    test('texts are trimmed', () {
      final routine = read(
        jsonEncode(
          file([
            named({
              'name': ' Run\t',
              'messages': [' Go.\nNow. '],
            }),
          ])..['name'] = '  Week\n',
        ),
      );
      expect(routine.name, 'Week');
      expect(routine.entries.single.task.name, 'Run');
      expect(routine.entries.single.task.messages, ['Go.\nNow.']);
    });

    test('unknown fields are ignored', () {
      expect(
        problemsIn({
          ...file([
            named({
              'color': 'red',
              'schedule': {
                'days': ['mon'],
                'times': ['08:00'],
                'zone': 3,
              },
            }),
          ]),
          'author': null,
        }),
        isEmpty,
      );
    });

    test('equal tasks become one, with the first schedule as usual', () {
      Map<String, Object?> english(String time) => {
        'name': 'English',
        'schedule': {
          'days': ['mon'],
          'times': [time],
        },
      };
      final [a, b, c, other] = read(
        jsonEncode(
          file([
            english('08:00'),
            english('09:00'),
            english('08:00'),
            {...english('08:00'), 'type': 'study'},
          ]),
        ),
      ).entries;
      expect(a.task, b.task);
      expect(a.task, c.task);
      expect(other.task.id, isNot(a.task.id));
      expect(a.task.usualSchedule, at(8, {1}));
      expect(a.inherits, isTrue);
      expect(b.ownSchedule, at(9, {1}));
      expect(c.inherits, isTrue);
    });

    test('a task without a schedule does not get the one of its equal', () {
      final routine = read(
        jsonEncode(
          file([
            {'name': 'A'},
            named({
              'schedule': {
                'days': ['mon'],
                'times': ['08:00'],
              },
            }),
          ]),
        ),
      );
      final [without, with_] = routine.entries;
      expect(without.task, with_.task);
      expect(routine.scheduleOf(without), isNull);
      expect(routine.scheduleOf(with_), at(8, {1}));
    });

    test('repeated days and times count once', () {
      final routine = read(
        jsonEncode(
          file([
            named({
              'schedule': {
                'days': ['mon', 'mon'],
                'times': ['08:00', '08:00'],
              },
            }),
          ]),
        ),
      );
      expect(routine.entries.single.baseSchedule, at(8, {1}));
    });
  });

  group('the whole file', () {
    test('that is not JSON says where', () {
      for (final text in ['', '{', 'Here it is: {}', '[' * 1000000]) {
        expect(problemsIn(text), [': notJson']);
      }
      final result = readRoutine('{\n  "name": oops\n}') as NotRead;
      expect(result.problems.single.detail, contains('line 2, column 11'));
    });

    test('that is another thing is not a routine', () {
      for (final text in ['[]', 'null', '3', '"x"']) {
        expect(problemsIn(text), [': notARoutine']);
      }
      expect(problemsIn('{}'), ['format: notARoutine']);
      expect(problemsIn({'format': 'x', 'version': 2}), [
        'format: notARoutine',
      ]);
    });

    test('of a newer version has only that problem', () {
      expect(
        problemsIn({'format': 'el-patron-routine', 'version': 2, 'tasks': 3}),
        ['version: newerVersion'],
      );
    });

    test('needs a version', () {
      expect(problemsIn(file()..remove('version')), ['version: missing']);
      expect(problemsIn(file()..['version'] = 0), ['version: outOfRange']);
      expect(problemsIn(file()..['version'] = '1'), ['version: wrongType']);
    });

    test('can have 1 MiB of UTF-8 and no more', () {
      String sized(int bytes) {
        final text = jsonEncode(file()..['note'] = 'ñ');
        final missing = bytes - utf8.encode(text).length;
        return text.replaceFirst('ñ', 'ñ${'x' * missing}');
      }

      expect(problemsIn(sized(1048576)), isEmpty);
      expect(problemsIn(sized(1048577)), [': tooLarge']);
    });

    test('can have 200 tasks, also counting those in blocks', () {
      List<Object?> tasks(int count) => [
        named({
          'schedule': {
            'days': ['mon'],
            'block': true,
            'from': '08:00',
            'to': '09:00',
          },
          'tasks': List.filled(count - 1, {'name': 'B'}),
        }),
      ];
      expect(problemsIn(file(tasks(200))), isEmpty);
      expect(problemsIn(file(tasks(201))), ['tasks: tooMany']);
      expect(problemsIn(file(List.filled(201, {'name': 'A'}))), [
        'tasks: tooMany',
      ]);
    });

    test('with more than 100 problems gives 100', () {
      final problems = problemsIn(file(List.filled(300, {})));
      expect(problems, hasLength(100));
      expect(problems.first, 'tasks: tooMany');
    });

    test('keeps 100 problems and tells how many there are', () {
      final text = jsonEncode(file(List.filled(150, {})));
      final result = readRoutine(text) as NotRead;
      expect(result.problems, hasLength(100));
      expect(result.total, 150);
    });

    test('that is hostile is refused without an exception', () {
      final deep = '{"name":"A","tasks":[' * 40000;
      expect(
        problemsIn(
          '{"format":"el-patron-routine","version":1,"name":"x",'
          '"tasks":[$deep${']}' * 40000}]}',
        ),
        isNotEmpty,
      );
      expect(
        problemsIn(
          file([
            named({
              'supervision': {
                'totalSeconds': 9223372036854775807,
                'parts': [
                  {'reps': 4611686018427387904},
                  {'reps': 4611686018427387904},
                ],
              },
            }),
          ]),
        ),
        hasLength(3),
      );
    });
  });

  group('the texts', () {
    test('have their limits', () {
      expect(inTask({'name': 'ñ' * 200}), isEmpty);
      expect(inTask({'name': '😀' * 200}), isEmpty);
      expect(inTask({'name': 'x' * 201}), ['tasks[0].name: tooLong']);
      expect(problemsIn(file()..['name'] = 'x' * 201), ['name: tooLong']);
      for (final list in ['messages', 'steps']) {
        expect(
          inTask({
            list: ['x' * 1000],
          }),
          isEmpty,
        );
        expect(
          inTask({
            list: ['a', 'x' * 1001],
          }),
          ['tasks[0].$list[1]: tooLong'],
        );
        expect(inTask({list: List.filled(50, 'a')}), isEmpty);
        expect(inTask({list: List.filled(51, 'a')}), [
          'tasks[0].$list: tooMany',
        ]);
      }
      expect(
        inSupervision({
          'parts': [
            {'name': 'x' * 201, 'seconds': 60},
          ],
        }),
        ['tasks[0].supervision.parts[0].name: tooLong'],
      );
    });

    test('are required where they are empty', () {
      expect(problemsIn(file()..remove('name')), ['name: missing']);
      expect(problemsIn(file([{}])), ['tasks[0].name: missing']);
      expect(inTask({'name': '  '}), ['tasks[0].name: missing']);
      expect(
        inTask({
          'messages': ['a', ' '],
        }),
        ['tasks[0].messages[1]: missing'],
      );
    });

    test('have no control or broken characters', () {
      for (final bad in ['\u0000', '\t', '\u007f', '\u0085', '\ud800']) {
        expect(inTask({'name': 'a${bad}b'}), ['tasks[0].name: unknownValue']);
        expect(
          inTask({
            'messages': ['a${bad}b'],
          }),
          ['tasks[0].messages[0]: unknownValue'],
        );
      }
      expect(inTask({'name': 'a\nb'}), ['tasks[0].name: unknownValue']);
      expect(
        inTask({
          'steps': ['a\nb'],
        }),
        ['tasks[0].steps[0]: unknownValue'],
      );
    });
  });

  group('a task', () {
    test('has a goal from 1 to 10,000 of one kind', () {
      expect(
        inTask({
          'goal': {'reps': 10000},
        }),
        isEmpty,
      );
      expect(
        inTask({
          'goal': {'minutes': 0},
        }),
        ['tasks[0].goal.minutes: outOfRange'],
      );
      expect(
        inTask({
          'goal': {'reps': 10001},
        }),
        ['tasks[0].goal.reps: outOfRange'],
      );
      expect(inTask({'goal': {}}), ['tasks[0].goal: missing']);
      expect(
        inTask({
          'goal': {'minutes': 1, 'reps': 1},
        }),
        ['tasks[0].goal: notAllowedHere'],
      );
    });

    test('has a known type and closing', () {
      expect(inTask({'type': 'Study', 'closing': 'note'}), [
        'tasks[0].type: unknownValue',
        'tasks[0].closing: unknownValue',
      ]);
    });

    test('with supervision has no goal or steps', () {
      expect(
        inTask({
          'goal': {'reps': 3},
          'steps': ['a'],
          'supervision': {
            'parts': [
              {'reps': 3, 'seconds': 60},
            ],
          },
        }),
        ['tasks[0].goal: notAllowedHere', 'tasks[0].steps: notAllowedHere'],
      );
    });

    test('has tasks only when it is a block outside others', () {
      expect(
        inTask({
          'tasks': [
            {'name': 'B'},
          ],
        }),
        ['tasks[0].tasks: notAllowedHere'],
      );
      expect(inBlock({'block': true, 'from': '08:00', 'to': '08:30'}), [
        'tasks[0].tasks[0].schedule.block: notAllowedHere',
      ]);
      expect(
        inTask({
          'schedule': {
            'days': ['mon'],
            'block': true,
            'from': '08:00',
            'to': '09:00',
          },
          'tasks': [
            {'name': 'B', 'tasks': []},
          ],
        }),
        ['tasks[0].tasks[0].tasks: notAllowedHere'],
      );
    });
  });

  group('how a task alerts', () {
    test('is read, and is no choice when left out', () {
      final routine = read(
        jsonEncode(
          file([
            named({'alert': 'fullScreen'}),
            {'name': 'B', 'alert': 'notification'},
            {'name': 'C'},
          ]),
        ),
      );
      expect(
        [for (final e in routine.entries) e.task.alert],
        [AlertStyle.fullScreen, AlertStyle.notification, null],
      );
    });

    test('refuses another value', () {
      expect(inTask({'alert': 'loud'}), ['tasks[0].alert: unknownValue']);
    });

    test('keeps apart two tasks that differ only in it', () {
      final routine = read(
        jsonEncode(
          file([
            named({'alert': 'fullScreen'}),
            named({'alert': 'notification'}),
            named({}),
          ]),
        ),
      );
      expect({for (final e in routine.entries) e.task.id}, hasLength(3));
    });

    test('is written only when chosen', () {
      final routine = read(
        jsonEncode(
          file([
            named({'alert': 'notification'}),
            {'name': 'B', 'alert': 'fullScreen'},
            {'name': 'C'},
          ]),
        ),
      );
      final written = jsonDecode(write(routine)) as Map<String, dynamic>;
      final tasks = written['tasks'] as List<dynamic>;
      expect(
        [for (final task in tasks) (task as Map)['alert']],
        ['notification', 'fullScreen', null],
      );
      expect(tasks.last, isNot(contains('alert')));
    });
  });

  group('a schedule', () {
    const days = {
      'days': ['mon'],
    };

    test('has exactly one way to repeat', () {
      expect(inSchedule(days), ['tasks[0].schedule: badSchedule']);
      expect(inSchedule({...days, 'block': false}), [
        'tasks[0].schedule: badSchedule',
      ]);
      expect(
        inSchedule({
          ...days,
          'times': ['08:00'],
          'everyMinutes': 60,
          'from': '08:00',
          'to': '09:00',
        }),
        ['tasks[0].schedule: badSchedule'],
      );
    });

    test('has days, unless its block gives them', () {
      const times = {
        'times': ['08:00'],
      };
      expect(inSchedule(times), ['tasks[0].schedule.days: badSchedule']);
      expect(inSchedule({...times, 'days': []}), [
        'tasks[0].schedule.days: badSchedule',
      ]);
      expect(inBlock(times), isEmpty);
      expect(inBlock({...times, 'days': []}), isEmpty);
      expect(
        inSchedule({
          ...times,
          'days': ['mon', 'lunes'],
        }),
        ['tasks[0].schedule.days[1]: unknownValue'],
      );
    });

    test('has both hours, or none inside a block', () {
      const every = {...days, 'everyMinutes': 30};
      expect(inSchedule(every), ['tasks[0].schedule: badSchedule']);
      expect(inSchedule({...every, 'from': '08:00'}), [
        'tasks[0].schedule: badSchedule',
      ]);
      expect(inSchedule({...days, 'block': true}), [
        'tasks[0].schedule: badSchedule',
      ]);
      expect(inBlock(every), isEmpty);
      expect(inBlock({...every, 'to': '08:00'}), [
        'tasks[0].tasks[0].schedule: badSchedule',
      ]);
      expect(inSchedule({...every, 'from': '09:00', 'to': '08:00'}), [
        'tasks[0].schedule.to: badSchedule',
      ]);
      expect(
        inSchedule({
          ...days,
          'times': ['08:00'],
          'from': '08:00',
        }),
        ['tasks[0].schedule.from: notAllowedHere'],
      );
    });

    test('has its hours in order, also beside other problems', () {
      const backwards = {...days, 'from': '09:00', 'to': '08:00'};
      const late = 'tasks[0].schedule.to: badSchedule';
      expect(inSchedule({...backwards, 'everyMinutes': 4}), [
        'tasks[0].schedule.everyMinutes: outOfRange',
        late,
      ]);
      expect(inSchedule(backwards), ['tasks[0].schedule: badSchedule', late]);
      expect(
        inSchedule({
          ...backwards,
          'times': ['08:00'],
        }),
        [
          'tasks[0].schedule.from: notAllowedHere',
          'tasks[0].schedule.to: notAllowedHere',
          late,
        ],
      );
      expect(inSchedule({...backwards, 'block': true, 'days': []}), [
        'tasks[0].schedule.days: badSchedule',
        late,
      ]);
      // One that was not read is not compared.
      expect(inSchedule({...backwards, 'everyMinutes': 4, 'to': '8:00'}), [
        'tasks[0].schedule.everyMinutes: outOfRange',
        'tasks[0].schedule.to: unknownValue',
      ]);
    });

    test('inside a block can have days and hours that the block lacks', () {
      expect(
        inBlock({
          'days': ['sun'],
          'everyMinutes': 30,
          'from': '20:00',
          'to': '22:00',
        }),
        isEmpty,
      );
    });

    test('has hours as HH:MM', () {
      for (final bad in ['8:00', '24:00', '08:60', '08:00\n', '٠٨:٠٠', '']) {
        expect(
          inSchedule({
            ...days,
            'times': [bad],
          }),
          ['tasks[0].schedule.times[0]: unknownValue'],
        );
      }
      expect(
        inSchedule({
          ...days,
          'times': ['00:00', '23:59'],
        }),
        isEmpty,
      );
      expect(inSchedule({...days, 'times': []}), [
        'tasks[0].schedule.times: badSchedule',
      ]);
    });

    test('leaves 5 minutes between alerts', () {
      const hours = {...days, 'from': '08:00', 'to': '09:00'};
      expect(
        inSchedule({
          ...days,
          'times': ['08:00', '08:04'],
        }),
        ['tasks[0].schedule.times: badSchedule'],
      );
      expect(inSchedule({...hours, 'everyMinutes': 5}), isEmpty);
      expect(inSchedule({...hours, 'everyMinutes': 4}), [
        'tasks[0].schedule.everyMinutes: outOfRange',
      ]);
      expect(inSchedule({...hours, 'timesPerDay': 13}), isEmpty);
      expect(inSchedule({...hours, 'timesPerDay': 14}), [
        'tasks[0].schedule.timesPerDay: badSchedule',
      ]);
      // Also when the hours are the ones of its block.
      expect(inBlock({'timesPerDay': 13}), isEmpty);
      expect(inBlock({'timesPerDay': 14}), [
        'tasks[0].tasks[0].schedule.timesPerDay: badSchedule',
      ]);
    });

    test('reminds from 1 to 1,440 minutes before', () {
      List<String> reminding(int minutes) => inSchedule({
        ...days,
        'times': ['08:00'],
        'reminderMinutes': minutes,
      });
      expect(reminding(1), isEmpty);
      expect(reminding(1440), isEmpty);
      for (final bad in [0, 1441]) {
        expect(reminding(bad), [
          'tasks[0].schedule.reminderMinutes: outOfRange',
        ]);
      }
    });
  });

  group('a supervision', () {
    const place = 'tasks[0].supervision';

    test('has from 1 to 50 parts, each with a name or repetitions', () {
      expect(inSupervision({}), ['$place.parts: missing']);
      expect(inSupervision({'parts': []}), ['$place.parts: badSupervision']);
      expect(
        inSupervision({
          'parts': List.filled(51, {'reps': 1, 'seconds': 5}),
        }),
        ['$place.parts: tooMany'],
      );
      expect(
        inSupervision({
          'parts': [
            {'seconds': 60},
          ],
        }),
        ['$place.parts[0]: badSupervision'],
      );
    });

    test('has a total in its range also when no part needs it', () {
      List<String> totalling(int seconds) => inSupervision({
        'totalSeconds': seconds,
        'parts': [
          {'reps': 1, 'seconds': 60},
        ],
      });
      expect(totalling(5), isEmpty);
      expect(totalling(4), ['$place.totalSeconds: outOfRange']);
    });

    test('has the limits of the form', () {
      expect(
        inSupervision({
          'totalSeconds': 43201,
          'restSeconds': 14401,
          'whenTimeEnds': 'stop',
          'parts': [
            {'reps': 0, 'seconds': 4},
            {'reps': 10001, 'seconds': 14401, 'restSeconds': -1},
          ],
        }),
        unorderedEquals([
          '$place.totalSeconds: outOfRange',
          '$place.restSeconds: outOfRange',
          '$place.whenTimeEnds: unknownValue',
          '$place.parts[0].reps: outOfRange',
          '$place.parts[0].seconds: outOfRange',
          '$place.parts[1].reps: outOfRange',
          '$place.parts[1].seconds: outOfRange',
          '$place.parts[1].restSeconds: outOfRange',
        ]),
      );
    });

    test('has a time for each part, and 12 hours at most', () {
      const part = {'reps': 1};
      expect(
        inSupervision({
          'parts': [
            part,
            {...part, 'seconds': 60},
          ],
        }),
        ['$place.parts[0]: badSupervision'],
      );
      expect(
        inSupervision({
          'totalSeconds': 9,
          'parts': [part, part],
        }),
        ['$place.parts[1]: badSupervision'],
      );
      expect(
        inSupervision({
          'totalSeconds': 14401,
          'parts': [part],
        }),
        ['$place.parts[0]: badSupervision'],
      );
      expect(
        inSupervision({
          'parts': List.filled(4, {...part, 'seconds': 10801}),
        }),
        ['$place: badSupervision'],
      );
    });
  });

  group('the problems', () {
    test('are all found at once, also beside others', () {
      expect(
        problemsIn(
          file([
            {
              'type': 'sport',
              'schedule': {
                'times': ['8am'],
                'reminderMinutes': 0,
              },
            },
            {
              'name': 'B',
              'supervision': {
                'parts': [
                  {'reps': 'three', 'seconds': 60},
                  {'seconds': 60},
                  {'reps': 3},
                ],
              },
            },
            3,
          ]),
        ),
        unorderedEquals([
          'tasks[0].name: missing',
          'tasks[0].type: unknownValue',
          'tasks[0].schedule.days: badSchedule',
          'tasks[0].schedule.times[0]: unknownValue',
          'tasks[0].schedule.reminderMinutes: outOfRange',
          'tasks[1].supervision.parts[0].reps: wrongType',
          'tasks[1].supervision.parts[1]: badSupervision',
          'tasks[1].supervision.parts[2]: badSupervision',
          'tasks[2]: wrongType',
        ]),
      );
    });

    test('say how to correct them, without the text of the file', () {
      final result = readRoutine(
        jsonEncode(
          file([
            named({
              'type': 'EVIL' * 1000,
              'goal': {'reps': 0},
              'messages': ['EVIL' * 1000],
            }),
          ]),
        ),
      );
      final details = [for (final p in (result as NotRead).problems) p.detail];
      expect(details, contains('must be a whole number from 1 to 10000'));
      for (final detail in details) {
        expect(detail.length, lessThan(160));
        expect(detail, isNot(contains('EVIL')));
      }
    });

    test('are found for a wrong value in any field', () {
      // Decoded, so that its lists and maps accept any value.
      final complete = jsonDecode(
        jsonEncode(
          file([
            named({
              'type': 'study',
              'closing': 'quantity',
              'goal': {'minutes': 5},
              'messages': ['m'],
              'steps': ['s'],
              'schedule': {
                'days': ['mon'],
                'times': ['08:00'],
                'reminderMinutes': 5,
              },
            }),
            named({
              'goal': {'reps': 5},
              'schedule': {
                'days': ['mon'],
                'everyMinutes': 30,
                'from': '08:00',
                'to': '10:00',
              },
            }),
            named({
              'schedule': {
                'days': ['mon'],
                'block': true,
                'from': '08:00',
                'to': '10:00',
              },
              'supervision': {
                'totalSeconds': 600,
                'restSeconds': 10,
                'whenTimeEnds': 'wait',
                'parts': [
                  {'name': 'p', 'reps': 3, 'seconds': 60, 'restSeconds': 5},
                  {'name': 'q'},
                ],
              },
              'tasks': [
                {
                  'name': 'B',
                  'schedule': {'timesPerDay': 2},
                },
              ],
            }),
          ]),
        ),
      );
      expect(problemsIn(complete), isEmpty);

      final text = RegExp(r'(name|messages\[\d\]|steps\[\d\])$');
      final emptyList = RegExp(r'(messages|steps|tasks)$');
      var tried = 0;
      for (final (place, change) in placesIn(complete)) {
        for (final odd in <Object?>['60', 1.5, -1, null, [], {}]) {
          tried++;
          final undo = change(odd);
          final problems = problemsIn(complete);
          undo();
          final valid =
              odd == '60' && text.hasMatch(place) ||
              odd is List && emptyList.hasMatch(place);
          expect(
            problems,
            valid ? isEmpty : contains(startsWith(place)),
            reason: '$place = $odd',
          );
        }
      }
      expect(tried, greaterThan(250));
      expect(problemsIn(complete), isEmpty);
    });
  });

  group('writing', () {
    test('is indented, and has no identifier or default value', () {
      final text = write(
        routineOf([
          RoutineEntry(
            id: 'e1',
            task: task('A', usual: at(8, {2, 1})),
          ),
          RoutineEntry(
            id: 'e2',
            task: task(
              'B',
              supervision: const Supervision(
                parts: [Part(name: '', reps: 3, seconds: 60)],
              ),
            ),
          ),
        ]),
      );
      expect(text, startsWith('{\n  "format": "el-patron-routine",\n'));
      expect(tasksIn(text), [
        {
          'name': 'A',
          'schedule': {
            'days': ['mon', 'tue'],
            'times': ['08:00'],
          },
        },
        {
          'name': 'B',
          'supervision': {
            'parts': [
              {'reps': 3, 'seconds': 60},
            ],
          },
        },
      ]);
    });

    test('some days leaves out what is not due on them', () {
      final routine = routineOf([
        RoutineEntry(
          id: 'e1',
          task: task('A', usual: at(8, {1, 2})),
        ),
        RoutineEntry(
          id: 'e2',
          task: task('B', usual: at(8, {1})),
        ),
        RoutineEntry(id: 'e3', task: task('C')),
        RoutineEntry(
          id: 'e4',
          task: task('D', usual: blockOn({1, 2, 3})),
        ),
        RoutineEntry(
          id: 'e5',
          task: task('E', usual: twice),
          blockEntryId: 'e4',
        ),
        RoutineEntry(
          id: 'e6',
          task: task('F', usual: at(9, {2, 3})),
          blockEntryId: 'e4',
        ),
        RoutineEntry(
          id: 'e7',
          task: task('G', usual: at(9, {1})),
          blockEntryId: 'e4',
        ),
      ]);
      final tuesday = write(routine, weekdays: {2});
      expect(tasksIn(tuesday), [
        {
          'name': 'A',
          'schedule': {
            'days': ['tue'],
            'times': ['08:00'],
          },
        },
        {
          'name': 'D',
          'schedule': {
            'days': ['tue'],
            'block': true,
            'from': '08:00',
            'to': '16:00',
          },
          'tasks': [
            {
              'name': 'E',
              'schedule': {'timesPerDay': 2},
            },
            {
              'name': 'F',
              'schedule': {
                'days': ['tue'],
                'times': ['09:00'],
              },
            },
          ],
        },
      ]);
      expect(tasksIn(write(routine)), hasLength(4));
      expect(tasksIn(write(routine))[2], {'name': 'C'});
    });

    test('a block that is due is written also without its tasks', () {
      final routine = routineOf([
        RoutineEntry(
          id: 'e1',
          task: task('A', usual: blockOn({1, 2})),
        ),
        RoutineEntry(
          id: 'e2',
          task: task('B', usual: at(9, {1})),
          blockEntryId: 'e1',
        ),
      ]);
      final [block as Map] = tasksIn(write(routine, weekdays: {2}));
      expect(block['name'], 'A');
      expect(block, isNot(contains('tasks')));
    });

    test('a task with a day that its block lacks goes outside', () {
      final routine = routineOf([
        RoutineEntry(
          id: 'e1',
          task: task('A', usual: blockOn({1})),
        ),
        RoutineEntry(
          id: 'e2',
          task: task('B'),
          blockEntryId: 'e1',
          ownSchedule: const Schedule(weekdays: {2}, frequency: TimesPerDay(2)),
        ),
      ]);
      final [block as Map, outside] = tasksIn(write(routine));
      expect(block, isNot(contains('tasks')));
      expect(outside, {
        'name': 'B',
        'schedule': {
          'days': ['tue'],
          'timesPerDay': 2,
          'from': '08:00',
          'to': '16:00',
        },
      });
    });

    test('a block in a block, or a task in what is none, goes outside', () {
      final routine = routineOf([
        RoutineEntry(
          id: 'e1',
          task: task('A', usual: blockOn({1})),
        ),
        RoutineEntry(
          id: 'e2',
          task: task('B', usual: blockOn({1})),
          blockEntryId: 'e1',
        ),
        RoutineEntry(
          id: 'e3',
          task: task('C', usual: at(8, {1})),
        ),
        RoutineEntry(
          id: 'e4',
          task: task('D', usual: at(9, {1})),
          blockEntryId: 'e3',
        ),
      ]);
      final text = write(routine);
      expect(
        [for (final t in tasksIn(text)) (t as Map)['name']],
        ['A', 'B', 'C', 'D'],
      );
      expect(weekOf(read(text)), weekOf(routine));
    });

    test('supervision wins over a goal and steps', () {
      final text = write(
        routineOf([
          RoutineEntry(
            id: 'e1',
            task: task(
              'A',
              goal: const Minutes(5),
              steps: ['s'],
              supervision: const Supervision(
                parts: [Part(reps: 3, seconds: 60)],
              ),
            ),
          ),
        ]),
      );
      expect((tasksIn(text).single as Map).keys, ['name', 'supervision']);
    });

    test('a total that no part needs is left out', () {
      // The form accepts any, because it ignores it.
      final text = write(
        routineOf([
          RoutineEntry(
            id: 'e1',
            task: task(
              'A',
              supervision: const Supervision(
                totalSeconds: 50000,
                parts: [Part(reps: 3, seconds: 60)],
              ),
            ),
          ),
        ]),
      );
      expect(text, isNot(contains('totalSeconds')));
    });

    test('what cannot be read is not written', () {
      RoutineEntry entry(Task task) => RoutineEntry(id: task.id, task: task);
      const noTimes = Schedule(weekdays: {1}, frequency: ExactTimes([]));
      expect(
        problemsWriting(
          routineOf([
            entry(task('x' * 201)),
            entry(task('A', usual: noTimes)),
            entry(task('B', usual: twice)),
            entry(task('C', goal: const Minutes(0))),
          ]),
        ),
        [
          'tasks[0].name: tooLong',
          'tasks[1].schedule.times: badSchedule',
          'tasks[2].schedule.days: badSchedule',
          'tasks[2].schedule: badSchedule',
          'tasks[3].goal.minutes: outOfRange',
        ],
      );
      expect(
        problemsWriting(
          routineOf([for (var i = 0; i < 201; i++) entry(task('$i'))]),
        ),
        ['tasks: tooMany'],
      );
    });

    test('random routines keep what is due each day', () {
      final random = Random(20261217);
      for (var i = 0; i < 300; i++) {
        final routine = randomRoutine(random);
        final week = weekOf(routine);
        final again = read(write(routine));
        expect(weekOf(again), week, reason: 'routine $i');
        expect(withoutIds(read(write(again))), withoutIds(again));

        final days = randomDays(random);
        expect(weekOf(read(write(routine, weekdays: days))), [
          for (var day = 1; day <= 7; day++)
            days.contains(day) ? week[day - 1] : <String>[],
        ], reason: 'routine $i on $days');
      }
    });
  });
}

/// Each place under [node], with what changes its value there and returns how
/// to undo it.
Iterable<(String, void Function() Function(Object?))> placesIn(
  Object? node, [
  String place = '',
]) sync* {
  if (node is Map<String, dynamic>) {
    for (final key in [...node.keys]) {
      final at = place.isEmpty ? key : '$place.$key';
      final old = node[key];
      yield (
        at,
        (value) {
          node[key] = value;
          return () => node[key] = old;
        },
      );
      yield* placesIn(old, at);
    }
  } else if (node is List) {
    for (var i = 0; i < node.length; i++) {
      final at = '$place[$i]';
      final old = node[i];
      yield (
        at,
        (value) {
          node[i] = value;
          return () => node[i] = old;
        },
      );
      yield* placesIn(old, at);
    }
  }
}

Set<int> randomDays(Random random) {
  final days = {
    for (final d in everyDay)
      if (random.nextBool()) d,
  };
  return days.isEmpty ? {1 + random.nextInt(7)} : days;
}

Window randomWindow(Random random) {
  final from = random.nextInt(12 * 60);
  return Window(
    ClockTime.fromMinutes(from),
    ClockTime.fromMinutes(from + 60 + random.nextInt(11 * 60)),
  );
}

/// A schedule that is valid alone or, with [inBlock], that may leave its days
/// and hours to the block.
Schedule randomSchedule(Random random, {bool inBlock = false}) {
  Window? window() =>
      inBlock && random.nextBool() ? null : randomWindow(random);
  return Schedule(
    weekdays: inBlock && random.nextBool() ? {} : randomDays(random),
    frequency: switch (random.nextInt(3)) {
      0 => ExactTimes([
        for (var i = random.nextInt(4); i >= 0; i--)
          ClockTime(random.nextInt(24), 5 * random.nextInt(12)),
      ]),
      1 => Every(5 + random.nextInt(200), window: window()),
      _ => TimesPerDay(1 + random.nextInt(13), window: window()),
    },
    reminderMinutes: random.nextBool() ? null : 1 + random.nextInt(1440),
  );
}

Supervision randomSupervision(Random random) {
  final shares = random.nextBool();
  return Supervision(
    totalSeconds: shares ? 7200 : null,
    restSeconds: random.nextInt(60),
    whenTimeEnds: WhenTimeEnds.values[random.nextInt(2)],
    parts: [
      for (var i = random.nextInt(6); i >= 0; i--)
        Part(
          name: random.nextBool() ? 'Part $i' : null,
          reps: 1 + random.nextInt(20),
          seconds: shares && random.nextBool() ? null : 60,
          restSeconds: random.nextBool() ? null : random.nextInt(60),
        ),
    ],
  );
}

Routine randomRoutine(Random random) {
  Schedule blockSchedule() => Schedule(
    weekdays: randomDays(random),
    frequency: Block(randomWindow(random)),
  );
  final tasks = [
    for (var i = 0; i < 6; i++)
      Task(
        id: 't$i',
        // Some are equal but for their schedule.
        name: 'Task ${i ~/ 2}',
        type: TaskType.values[random.nextInt(3)],
        closing: Closing.values[random.nextInt(3)],
        messages: [if (random.nextBool()) 'Move.\n"Now", señor.'],
        usualSchedule: switch (random.nextInt(4)) {
          0 => null,
          1 => blockSchedule(),
          _ => randomSchedule(random),
        },
        supervision: random.nextBool() ? null : randomSupervision(random),
      ),
  ];
  final blocks = [
    for (var i = random.nextInt(3); i > 0; i--)
      RoutineEntry(
        id: 'b$i',
        task: tasks[random.nextInt(tasks.length)],
        ownSchedule: blockSchedule(),
      ),
  ];
  return Routine(
    id: 'r',
    name: 'Random',
    entries: [
      ...blocks,
      for (var i = random.nextInt(10); i > 0; i--)
        if (blocks.isNotEmpty && random.nextBool())
          RoutineEntry(
            id: 'e$i',
            task: tasks[random.nextInt(tasks.length)],
            blockEntryId: blocks[random.nextInt(blocks.length)].id,
            ownSchedule: random.nextInt(3) == 0
                ? null
                : randomSchedule(random, inBlock: true),
          )
        else
          RoutineEntry(
            id: 'e$i',
            task: tasks[random.nextInt(tasks.length)],
            ownSchedule: random.nextBool() ? null : randomSchedule(random),
          ),
    ]..shuffle(random),
  );
}
