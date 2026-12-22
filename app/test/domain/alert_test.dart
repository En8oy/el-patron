import 'dart:convert';

import 'package:el_patron/domain/activation.dart';
import 'package:el_patron/domain/alert.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

const everyDay = {1, 2, 3, 4, 5, 6, 7};

RoutineEntry entry(
  String id,
  Frequency frequency, {
  Set<int> weekdays = everyDay,
  int? warning,
  String? block,
  TaskType type = TaskType.other,
}) => RoutineEntry(
  id: id,
  task: Task(id: id, name: id, type: type, closing: defaultClosing(type)),
  blockEntryId: block,
  ownSchedule: Schedule(
    weekdays: weekdays,
    frequency: frequency,
    reminderMinutes: warning,
  ),
);

RoutineEntry at(String id, int hour, [int minute = 0, int? warning]) =>
    entry(id, ExactTimes([ClockTime(hour, minute)]), warning: warning);

Routine routine(String id, List<RoutineEntry> entries) =>
    Routine(id: id, name: id, entries: entries);

Activation play(String? routine, DateTime from, [DateTime? until]) =>
    Activation(
      id: '$routine $from',
      routineId: routine,
      startedAt: from,
      until: until,
    );

/// Monday 21 to Sunday 27 December 2026.
DateTime day(int d, [int hour = 0, int minute = 0]) =>
    DateTime(2026, 12, d, hour, minute);

/// What [alerts] has, as the entry, the time and the reason.
List<(String, DateTime, AlertReason)> listed(List<Alert> alerts) => [
  for (final a in alerts) (a.entry.id, a.at, a.reason),
];

/// The alerts of [entries], played since long before.
List<Alert> alertsOf(List<RoutineEntry> entries, DateTime from, DateTime to) =>
    alertsBetween(
      [play('r', DateTime(2026))],
      [routine('r', entries)],
      from,
      to,
    );

void main() {
  const task = AlertReason.task;
  const reminder = AlertReason.reminder;
  const blockStart = AlertReason.blockStart;

  group('alertsBetween', () {
    test('has the exact times of a week, blocks and the tasks inside', () {
      final alerts = alertsOf(
        [
          entry(
            'work',
            const Block(Window(ClockTime(9, 0), ClockTime(12, 0))),
            weekdays: {1, 3},
          ),
          entry(
            'water',
            const Every(90),
            weekdays: {},
            block: 'work',
            type: TaskType.study,
          ),
          entry('gym', const ExactTimes([ClockTime(18, 30)]), weekdays: {5}),
        ],
        day(21),
        day(28),
      );
      expect(
        listed(alerts),
        [
          for (final d in [21, 23]) ...[
            ('work', day(d, 9), blockStart),
            ('water', day(d, 9), task),
            ('water', day(d, 10, 30), task),
            ('water', day(d, 12), task),
          ],
          ('gym', day(25, 18, 30), task),
        ]..sort((a, b) => a.$2.compareTo(b.$2)),
      );
      expect(alerts.first.style, AlertStyle.notification);
      expect(alerts[1].style, AlertStyle.fullScreen);
    });

    test('includes from and not to', () {
      final alerts = alertsOf([at('a', 9)], day(21, 9), day(23, 9));
      expect(alerts.map((a) => a.at), [day(21, 9), day(22, 9)]);
    });

    test('gives the same identity after planning again', () {
      final entries = [at('a', 9, 0, 10)];
      final ids = alertsOf(entries, day(21), day(23)).map((a) => a.id);
      expect(ids.toSet(), hasLength(4));
      expect(
        alertsOf(entries, day(21, 8), day(23)).map((a) => a.id),
        containsAll(ids),
      );
    });

    test('warns before a task and a block, also the day before', () {
      final entries = [
        at('early', 0, 10, 30),
        entry(
          'work',
          const Block(Window(ClockTime(9, 0), ClockTime(12, 0))),
          warning: 15,
        ),
      ];
      final alerts = alertsOf(entries, day(21), day(22));
      expect(listed(alerts), [
        ('early', day(21, 0, 10), task),
        ('work', day(21, 8, 45), reminder),
        ('work', day(21, 9), blockStart),
        ('early', day(21, 23, 40), reminder),
      ]);
      expect(alerts[1].style, AlertStyle.notification);
      expect(alerts.last.style, AlertStyle.notification);
    });

    test('a warning of days before its task is found', () {
      final entries = [
        entry(
          'a',
          const ExactTimes([ClockTime(9, 0)]),
          weekdays: {4},
          warning: 2 * 24 * 60,
        ),
      ];
      expect(listed(alertsOf(entries, day(22), day(23))), [
        ('a', day(22, 9), reminder),
      ]);
    });

    test('follows a routine that ends and the one that returns', () {
      final alerts = alertsBetween(
        [play('week', day(1)), play('trip', day(21), day(22))],
        [
          routine('week', [at('work', 9)]),
          routine('trip', [at('walk', 10)]),
        ],
        day(21),
        day(24),
      );
      expect(listed(alerts), [
        ('walk', day(21, 10), task),
        ('walk', day(22, 10), task),
        ('work', day(23, 9), task),
      ]);
    });

    test('has nothing while paused', () {
      final alerts = alertsBetween(
        [play('r', day(1)), play(null, day(21), day(22))],
        [
          routine('r', [at('a', 9)]),
        ],
        day(21),
        day(24),
      );
      expect(listed(alerts), [('a', day(23, 9), task)]);
    });

    test('has no morning of a routine played at noon', () {
      final alerts = alertsBetween(
        [play('r', day(21, 12))],
        [
          routine('r', [at('morning', 9), at('evening', 12, 10, 30)]),
        ],
        day(21),
        day(22),
      );
      // The warning goes with its task, though nothing played yet.
      expect(listed(alerts), [
        ('evening', day(21, 11, 40), reminder),
        ('evening', day(21, 12, 10), task),
      ]);
    });

    test('keeps the order of the entries for two at once', () {
      final alerts = alertsOf(
        [at('b', 9), at('a', 9), at('c', 9, 10, 10)],
        day(21),
        day(22),
      );
      expect(alerts.map((a) => a.entry.id), ['b', 'a', 'c', 'c']);
    });

    // These run everywhere and matter where the clock changes, as in CI with
    // TZ=America/New_York.
    test('alerts once at a time the clock skips', () {
      final alerts = alertsOf(
        [at('a', 2, 30, 60), at('b', 3, 30)],
        DateTime(2027, 3, 14),
        DateTime(2027, 3, 15),
      );
      final skipped = DateTime(2027, 3, 14, 2, 30);
      expect(
        listed(alerts),
        unorderedEquals([
          ('a', skipped.subtract(const Duration(hours: 1)), reminder),
          ('a', skipped, task),
          ('b', DateTime(2027, 3, 14, 3, 30), task),
        ]),
      );
    });

    test('alerts once at a time the clock repeats', () {
      // In New York both warnings fall at 1:30, before and after going back.
      final alerts = alertsOf(
        [
          entry(
            'a',
            const ExactTimes([ClockTime(2, 30), ClockTime(3, 30)]),
            warning: 120,
          ),
          at('b', 1, 30),
        ],
        DateTime(2027, 11, 7),
        DateTime(2027, 11, 8),
      );
      expect(alerts.map((a) => a.id).toSet(), hasLength(alerts.length));
      expect(alerts.where((a) => a.entry.id == 'b'), hasLength(1));
      final ofA = alerts.where((a) => a.entry.id == 'a');
      expect(ofA.where((a) => a.reason == task).map((a) => a.at), [
        DateTime(2027, 11, 7, 2, 30),
        DateTime(2027, 11, 7, 3, 30),
      ]);
      final warnings = ofA.where((a) => a.reason == reminder);
      // Where the clock goes back from 2:00 to 1:00 that night.
      final repeats =
          DateTime(2027, 11, 7).timeZoneOffset == const Duration(hours: -4) &&
          DateTime(2027, 11, 7, 12).timeZoneOffset == const Duration(hours: -5);
      expect(warnings, hasLength(repeats ? 1 : 2));
    });
  });

  final alerts = alertsOf([at('a', 9), at('b', 9)], day(21), day(22));
  late final a = alerts.first.id;
  final nine = day(21, 9);

  List<String> due(AlertLog log, DateTime now, [List<Alert>? of]) => [
    for (final alert in dueAt(of ?? alerts, log, now)) alert.entry.id,
  ];

  group('dueAt', () {
    test('has an alert from its time until 30 minutes later', () {
      const log = AlertLog();
      expect(due(log, day(21, 8, 59)), isEmpty);
      expect(due(log, nine), ['a', 'b']);
      expect(due(log, day(21, 9, 30)), ['a', 'b']);
      expect(due(log, day(21, 9, 31)), isEmpty);
    });

    test('has the oldest first', () {
      final two = alertsOf(
        [at('late', 9, 10), at('soon', 9)],
        day(21),
        day(22),
      );
      expect(due(const AlertLog(), day(21, 9, 10), two.reversed.toList()), [
        'soon',
        'late',
      ]);
    });

    test('has not what was answered, also when the clock goes back', () {
      final log = const AlertLog().answer(a, day(21, 9, 10));
      expect(due(log, day(21, 9, 10)), ['b']);
      expect(due(log, nine), ['b']);
    });

    test('brings a snoozed alert back after 5 minutes, only twice', () {
      const empty = AlertLog();
      final once = empty.snooze(a, nine);
      expect(empty.canSnooze(a), isTrue);
      expect(due(empty, nine), ['a', 'b']);
      expect(once.canSnooze(a), isTrue);
      expect(due(once, day(21, 9, 4)), ['b']);
      expect(due(once, day(21, 9, 5)), ['a', 'b']);
      final twice = once.snooze(a, day(21, 9, 6));
      expect(twice.canSnooze(a), isFalse);
      expect(twice.snooze(a, day(21, 9, 12)), same(twice));
      expect(due(twice, day(21, 9, 10)), ['b']);
      expect(due(twice, day(21, 9, 11)), ['a', 'b']);
    });

    test('does not bring an answered alert back with a snooze', () {
      for (final log in [
        const AlertLog().answer(a, nine),
        const AlertLog().snooze(a, nine).answer(a, day(21, 9, 5)),
      ]) {
        expect(log.canSnooze(a), isFalse);
        expect(log.snooze(a, day(21, 9, 6)), same(log));
      }
    });

    test('counts the late limit from the end of the snooze', () {
      final log = const AlertLog().snooze(a, day(21, 9, 28));
      expect(due(log, day(21, 10, 3)), ['a']);
      expect(due(log, day(21, 10, 4)), isEmpty);
    });
  });

  group('nextMoment', () {
    DateTime? next(AlertLog log, DateTime now) => nextMoment(alerts, log, now);

    test('is the next time of an alert, if any', () {
      expect(next(const AlertLog(), day(21, 8)), nine);
      expect(next(const AlertLog(), nine), isNull);
    });

    test('is the end of a snooze, and nothing for an answer', () {
      final log = const AlertLog().snooze(a, day(21, 9, 1));
      expect(next(log, day(21, 9, 2)), day(21, 9, 6));
      expect(next(log, day(21, 9, 6)), isNull);
      final answered = const AlertLog()
          .answer(a, day(21, 8))
          .answer(alerts.last.id, day(21, 8));
      expect(next(answered, day(21, 8)), isNull);
    });
  });

  group('AlertLog', () {
    test('forgets what was answered more than 2 days ago', () {
      final log = const AlertLog().answer(a, nine);
      expect(due(log.withoutOld(day(23, 9)), nine), ['b']);
      expect(due(log.withoutOld(day(23, 9, 1)), nine), ['a', 'b']);
    });

    test('is the same through JSON', () {
      final b = alerts.last.id;
      final log = AlertLog.fromJson(
        const AlertLog().answer(a, nine).snooze(b, nine).toJson(),
      );
      expect(due(log, day(21, 9, 4)), isEmpty);
      expect(due(log, day(21, 9, 5)), ['b']);
      expect(log.snooze(b, day(21, 9, 5)).canSnooze(b), isFalse);
      expect(due(log.withoutOld(day(24)), nine), ['a', 'b']);
    });

    test('counts as empty when the JSON is broken', () {
      for (final broken in [
        '',
        'not json',
        '[]',
        jsonEncode({a: 1}),
        jsonEncode({
          a: {'at': 'nine', 'snoozes': 0},
        }),
        jsonEncode({
          a: {'at': 9000000000000000000, 'snoozes': 0},
        }),
        jsonEncode({
          a: {'at': 1, 'snoozes': 1, 'until': 'bad'},
        }),
      ]) {
        final log = AlertLog.fromJson(broken);
        expect(due(log, nine), ['a', 'b'], reason: broken);
      }
    });
  });
}
