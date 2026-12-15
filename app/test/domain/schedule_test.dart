import 'package:el_patron/domain/schedule.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> times(Frequency f) => timesFor(f).map((t) => '$t').toList();

const nineToThree = Window(ClockTime(9, 0), ClockTime(15, 0));
const workdays = {1, 2, 3, 4, 5};

void main() {
  group('ClockTime', () {
    test('prints as HH:mm', () => expect('${const ClockTime(8, 5)}', '08:05'));
    test('converts to and from minutes', () {
      expect(const ClockTime(2, 30).minutes, 150);
      expect(ClockTime.fromMinutes(150), const ClockTime(2, 30));
    });
    test('compares by minutes', () {
      expect(
        const ClockTime(8, 0).compareTo(const ClockTime(8, 1)),
        isNegative,
      );
    });
  });

  group('value equality', () {
    test('schedules with equal contents are equal', () {
      Schedule make() => const Schedule(
        weekdays: {1, 3},
        frequency: ExactTimes([ClockTime(8, 0), ClockTime(9, 0)]),
        reminderMinutes: 10,
      );
      expect(make(), make());
      expect(make().hashCode, make().hashCode);
    });
    test('different frequencies differ', () {
      expect(
        const Every(60, window: nineToThree),
        isNot(const Every(90, window: nineToThree)),
      );
      expect(const Every(60), isNot(const TimesPerDay(60)));
    });
  });

  group('timesFor', () {
    test(
      'exact times are sorted and unique',
      () => expect(
        times(
          const ExactTimes([
            ClockTime(14, 0),
            ClockTime(8, 30),
            ClockTime(14, 0),
          ]),
        ),
        ['08:30', '14:00'],
      ),
    );
    test(
      'every hour includes both ends',
      () => expect(times(const Every(60, window: nineToThree)), [
        '09:00',
        '10:00',
        '11:00',
        '12:00',
        '13:00',
        '14:00',
        '15:00',
      ]),
    );
    test(
      'every 90 minutes stops inside the window',
      () => expect(times(const Every(90, window: nineToThree)).last, '15:00'),
    );
    test(
      'every 4 hours does not reach past the end',
      () => expect(times(const Every(240, window: nineToThree)), [
        '09:00',
        '13:00',
      ]),
    );
    test(
      '4 times a day is spread evenly',
      () => expect(times(const TimesPerDay(4, window: nineToThree)), [
        '09:00',
        '11:00',
        '13:00',
        '15:00',
      ]),
    );
    test(
      'once a day uses the start',
      () => expect(times(const TimesPerDay(1, window: nineToThree)), ['09:00']),
    );
    test(
      'a block is due at its start',
      () => expect(times(const Block(nineToThree)), ['09:00']),
    );
    test('a missing window is a programming error', () {
      expect(() => timesFor(const Every(60)), throwsStateError);
    });
  });

  group('within', () {
    const block = Schedule(
      weekdays: workdays,
      frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
    );

    test("an entry without days or window takes the block's", () {
      final entry = const Schedule(
        weekdays: {},
        frequency: Every(60),
      ).within(block);
      expect(entry.weekdays, workdays);
      expect(times(entry.frequency), hasLength(9));
      expect(times(entry.frequency).first, '08:00');
      expect(times(entry.frequency).last, '16:00');
    });
    test('an entry with its own days and window keeps them', () {
      const own = Schedule(
        weekdays: {6},
        frequency: Every(60, window: nineToThree),
      );
      expect(own.within(block), own);
    });
    test('without a block the entry is unchanged', () {
      const own = Schedule(
        weekdays: {6},
        frequency: Every(60, window: nineToThree),
      );
      expect(own.within(null), own);
    });
    test('the reminder is kept', () {
      const entry = Schedule(
        weekdays: {},
        frequency: Every(60),
        reminderMinutes: 5,
      );
      expect(entry.within(block).reminderMinutes, 5);
    });
  });

  group('validate', () {
    const every = Every(60, window: nineToThree);

    test('no days', () {
      const s = Schedule(weekdays: {}, frequency: every);
      expect(validate(s), [ScheduleProblem.noDays]);
      expect(validate(s, insideBlock: true), isEmpty);
    });
    test('no times', () {
      expect(
        validate(const Schedule(weekdays: {1}, frequency: ExactTimes([]))),
        [ScheduleProblem.noTimes],
      );
      expect(
        validate(
          const Schedule(
            weekdays: {1},
            frequency: TimesPerDay(0, window: nineToThree),
          ),
        ),
        [ScheduleProblem.noTimes],
      );
    });
    test('a missing window', () {
      const s = Schedule(weekdays: {1}, frequency: Every(60));
      expect(validate(s), [ScheduleProblem.noWindow]);
      expect(validate(s, insideBlock: true), isEmpty);
    });
    test('a backwards or empty window', () {
      expect(
        validate(
          const Schedule(
            weekdays: {1},
            frequency: Every(
              60,
              window: Window(ClockTime(22, 0), ClockTime(2, 0)),
            ),
          ),
        ),
        [ScheduleProblem.windowBackwards],
      );
      expect(
        validate(
          const Schedule(
            weekdays: {1},
            frequency: Every(
              60,
              window: Window(ClockTime(9, 0), ClockTime(9, 0)),
            ),
          ),
        ),
        [ScheduleProblem.windowBackwards],
      );
    });
    test('alerts closer than 5 minutes', () {
      expect(
        validate(
          const Schedule(
            weekdays: {1},
            frequency: Every(4, window: nineToThree),
          ),
        ),
        [ScheduleProblem.tooOften],
      );
      expect(
        validate(
          const Schedule(
            weekdays: {1},
            frequency: Every(5, window: nineToThree),
          ),
        ),
        isEmpty,
      );
      expect(
        validate(
          const Schedule(
            weekdays: {1},
            frequency: TimesPerDay(
              30,
              window: Window(ClockTime(9, 0), ClockTime(10, 0)),
            ),
          ),
        ),
        [ScheduleProblem.tooOften],
      );
      expect(
        validate(
          const Schedule(
            weekdays: {1},
            frequency: ExactTimes([ClockTime(9, 0), ClockTime(9, 4)]),
          ),
        ),
        [ScheduleProblem.tooOften],
      );
    });
    test('a valid schedule has no problems', () {
      expect(
        validate(const Schedule(weekdays: {1}, frequency: every)),
        isEmpty,
      );
    });
  });

  group('dueOn', () {
    test('is empty on other weekdays', () {
      const s = Schedule(
        weekdays: {1},
        frequency: ExactTimes([ClockTime(8, 30)]),
      );
      expect(dueOn(s, DateTime(2026, 12, 15)), isEmpty); // a Tuesday
    });
    test('uses the local date', () {
      const s = Schedule(
        weekdays: {2},
        frequency: ExactTimes([ClockTime(8, 30)]),
      );
      expect(dueOn(s, DateTime(2026, 12, 15, 23, 59)), [
        DateTime(2026, 12, 15, 8, 30),
      ]);
    });
    test('is due once when the clock skips the time', () {
      const s = Schedule(
        weekdays: {1, 2, 3, 4, 5, 6, 7},
        frequency: ExactTimes([ClockTime(2, 30)]),
      );
      for (
        var day = DateTime(2027);
        day.year == 2027;
        day = DateTime(2027, day.month, day.day + 1)
      ) {
        final due = dueOn(s, day);
        expect(due, hasLength(1), reason: '$day');
        expect(due.toSet(), hasLength(1), reason: '$day');
      }
    });
  });
}
