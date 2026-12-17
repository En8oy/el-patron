import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/schedule.dart';
import '../domain/supervision.dart';
import '../domain/task.dart';

class FrequencyConverter extends TypeConverter<Frequency, String> {
  const FrequencyConverter();

  @override
  String toSql(Frequency value) => jsonEncode(switch (value) {
    ExactTimes(:final times) => {
      'type': 'exactTimes',
      'times': [for (final time in times) time.minutes],
    },
    Every(:final minutes, :final window) => {
      'type': 'every',
      'minutes': minutes,
      'window': _windowToJson(window),
    },
    TimesPerDay(:final count, :final window) => {
      'type': 'timesPerDay',
      'count': count,
      'window': _windowToJson(window),
    },
    Block(:final window) => {'type': 'block', 'window': _windowToJson(window)},
  });

  @override
  Frequency fromSql(String fromDb) => switch (jsonDecode(fromDb)) {
    {'type': 'exactTimes', 'times': final List<dynamic> times} => ExactTimes([
      for (final time in times) ClockTime.fromMinutes(time as int),
    ]),
    {'type': 'every', 'minutes': final int minutes, 'window': final window} =>
      Every(minutes, window: _windowFromJson(window)),
    {'type': 'timesPerDay', 'count': final int count, 'window': final window} =>
      TimesPerDay(count, window: _windowFromJson(window)),
    {'type': 'block', 'window': final Object window} => Block(
      _windowFromJson(window)!,
    ),
    _ => throw FormatException('Not a frequency', fromDb),
  };
}

/// Clock times are stored as minutes since midnight.
Map<String, int>? _windowToJson(Window? window) => window == null
    ? null
    : {'from': window.from.minutes, 'to': window.to.minutes};

Window? _windowFromJson(Object? json) => switch (json) {
  null => null,
  {'from': final int from, 'to': final int to} => Window(
    ClockTime.fromMinutes(from),
    ClockTime.fromMinutes(to),
  ),
  _ => throw FormatException('Not a window', json),
};

class GoalConverter extends TypeConverter<Goal, String> {
  const GoalConverter();

  @override
  String toSql(Goal value) => jsonEncode({
    'type': switch (value) {
      Minutes() => 'minutes',
      Repetitions() => 'repetitions',
    },
    'value': value.value,
  });

  @override
  Goal fromSql(String fromDb) => switch (jsonDecode(fromDb)) {
    {'type': 'minutes', 'value': final int value} => Minutes(value),
    {'type': 'repetitions', 'value': final int value} => Repetitions(value),
    _ => throw FormatException('Not a goal', fromDb),
  };
}

/// Stored as JSON. What a part lacks is left out.
class SupervisionConverter extends TypeConverter<Supervision, String> {
  const SupervisionConverter();

  @override
  String toSql(Supervision value) => jsonEncode({
    'parts': [
      for (final part in value.parts)
        {
          'name': ?part.name,
          'reps': ?part.reps,
          'seconds': ?part.seconds,
          'restSeconds': ?part.restSeconds,
        },
    ],
    'totalSeconds': ?value.totalSeconds,
    'restSeconds': value.restSeconds,
    'whenTimeEnds': value.whenTimeEnds.name,
  });

  @override
  Supervision fromSql(String fromDb) {
    final json = jsonDecode(fromDb);
    if (json is! Map<String, dynamic> || json['parts'] is! List<dynamic>) {
      throw FormatException('Not a supervision', fromDb);
    }
    try {
      return Supervision(
        parts: [
          for (final part in json['parts'] as List<dynamic>)
            _partFromJson(part as Map<String, dynamic>),
        ],
        totalSeconds: json['totalSeconds'] as int?,
        restSeconds: json['restSeconds'] as int? ?? 0,
        whenTimeEnds: WhenTimeEnds.values.byName(
          json['whenTimeEnds'] as String? ?? WhenTimeEnds.advance.name,
        ),
      );
    } on TypeError {
      throw FormatException('Not a supervision', fromDb);
    } on ArgumentError {
      throw FormatException('Not a supervision', fromDb);
    }
  }
}

Part _partFromJson(Map<String, dynamic> json) => Part(
  name: json['name'] as String?,
  reps: json['reps'] as int?,
  seconds: json['seconds'] as int?,
  restSeconds: json['restSeconds'] as int?,
);

class TextListConverter extends TypeConverter<List<String>, String> {
  const TextListConverter();

  @override
  String toSql(List<String> value) => jsonEncode(value);

  @override
  List<String> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List<dynamic>).cast<String>();
}

/// A bit per day, with Monday as the lowest.
class WeekdaysConverter extends TypeConverter<Set<int>, int> {
  const WeekdaysConverter();

  @override
  int toSql(Set<int> value) =>
      value.fold(0, (mask, day) => mask | 1 << (day - 1));

  @override
  Set<int> fromSql(int fromDb) => {
    for (var day = DateTime.monday; day <= DateTime.sunday; day++)
      if (fromDb & 1 << (day - 1) != 0) day,
  };
}

/// A calendar day as `yyyy-mm-dd`, so it stays the same day in any time zone.
class DayConverter extends TypeConverter<DateTime, String> {
  const DayConverter();

  @override
  String toSql(DateTime value) => value.toIso8601String().substring(0, 10);

  @override
  DateTime fromSql(String fromDb) => DateTime.parse(fromDb);
}
