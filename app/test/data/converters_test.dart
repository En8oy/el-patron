import 'dart:convert';

import 'package:el_patron/data/converters.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

const window = Window(ClockTime(8, 5), ClockTime(16, 30));

void main() {
  group('frequency', () {
    const converter = FrequencyConverter();
    const cases = <String, List<Frequency>>{
      'exactTimes': [
        ExactTimes([ClockTime(19, 0), ClockTime(0, 0), ClockTime(23, 59)]),
        ExactTimes([]),
      ],
      'every': [Every(60), Every(45, window: window)],
      'timesPerDay': [TimesPerDay(3), TimesPerDay(5, window: window)],
      'block': [Block(window)],
    };
    for (final MapEntry(key: type, value: frequencies) in cases.entries) {
      test('$type survives a round trip', () {
        for (final frequency in frequencies) {
          final json = converter.toSql(frequency);
          expect(jsonDecode(json), containsPair('type', type));
          expect(converter.fromSql(json), frequency);
        }
      });
    }

    test('an unknown type is an error', () {
      expect(
        () => converter.fromSql('{"type":"monthly"}'),
        throwsFormatException,
      );
    });
  });

  group('goal', () {
    const converter = GoalConverter();
    const cases = {'minutes': Minutes(30), 'repetitions': Repetitions(9)};
    for (final MapEntry(key: type, value: goal) in cases.entries) {
      test('$type survives a round trip', () {
        final json = converter.toSql(goal);
        expect(jsonDecode(json), containsPair('type', type));
        expect(converter.fromSql(json), goal);
      });
    }

    test('an unknown type is an error', () {
      expect(
        () => converter.fromSql('{"type":"pages","value":3}'),
        throwsFormatException,
      );
    });
  });

  group('supervision', () {
    const converter = SupervisionConverter();
    const cases = <String, Supervision>{
      'every field': Supervision(
        parts: [
          Part(name: 'Squats', reps: 12, seconds: 90, restSeconds: 30),
          Part(name: 'Lunges', reps: 8, seconds: 60, restSeconds: 0),
        ],
        totalSeconds: 3600,
        restSeconds: 45,
        whenTimeEnds: WhenTimeEnds.wait,
      ),
      'only names': Supervision(
        parts: [
          Part(name: 'Read'),
          Part(name: 'Write'),
        ],
      ),
    };
    for (final MapEntry(key: label, value: supervision) in cases.entries) {
      test('$label survives a round trip', () {
        final json = converter.toSql(supervision);
        expect(converter.fromSql(json), supervision);
        expect(converter.fromSql(json).parts, supervision.parts);
      });
    }

    test('text that is no supervision is an error', () {
      for (final text in [
        '{}',
        '[]',
        '3',
        '{"parts":"x"}',
        '{"parts":[{"name":3}]}',
        '{"parts":[],"whenTimeEnds":"later"}',
      ]) {
        expect(() => converter.fromSql(text), throwsFormatException);
      }
    });
  });

  test('text lists keep their order and special characters', () {
    const converter = TextListConverter();
    const texts = ['¿Qué haces?', 'a "quoted", text', '', 'two\nlines'];
    expect(converter.fromSql(converter.toSql(texts)), texts);
  });

  test('weekdays are a bit mask with Monday as the lowest bit', () {
    const converter = WeekdaysConverter();
    expect(converter.toSql({1}), 1);
    expect(converter.toSql({7, 1}), 65);
    for (final days in [
      <int>{},
      {1, 2, 3, 4, 5},
      {1, 2, 3, 4, 5, 6, 7},
    ]) {
      expect(converter.fromSql(converter.toSql(days)), days);
    }
  });

  test('a day keeps its date and drops the time', () {
    const converter = DayConverter();
    expect(converter.toSql(DateTime(2027, 1, 3, 23, 15)), '2027-01-03');
    expect(converter.fromSql('2027-01-03'), DateTime(2027, 1, 3));
  });
}
