import '../domain/schedule.dart';
import '../domain/task.dart';
import 'task_row.dart';

/// Short names of the days, from Monday.
const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

extension FrequencyText on Frequency {
  /// In short plain words, such as "every hour, 08:00 to 16:00". Hours that
  /// are missing are left out.
  String get text => switch (this) {
    ExactTimes(times: []) => 'no times yet',
    ExactTimes() => 'at ${listed(timesFor(this))}',
    Every(:final minutes, :final window) => [
      _interval(minutes),
      ?window?.text,
    ].join(', '),
    TimesPerDay(count: 1, window: null) => 'once a day',
    TimesPerDay(count: 1) => 'once a day, at ${timesFor(this).single}',
    TimesPerDay(:final count, :final window) => [
      '$count times a day',
      ?window?.text,
    ].join(', '),
    Block(:final window) => window.text,
  };
}

extension ScheduleText on Schedule {
  /// The days and times, such as "Mon to Fri, at 17:30".
  String get text => [?_days(weekdays), frequency.text].join(', ').capitalized;
}

extension on Window {
  String get text => '$from to $to';
}

extension Capitalized on String {
  String get capitalized =>
      isEmpty ? this : this[0].toUpperCase() + substring(1);
}

/// What a task is about in one line: its goal and how often it happens.
String taskDetail(Task task) => [
  ?task.goal?.text,
  task.usualSchedule?.frequency.text ?? 'no usual schedule',
].join(', ').capitalized;

String _interval(int minutes) => switch (minutes) {
  1 => 'every minute',
  60 => 'every hour',
  _ when minutes % 60 == 0 => 'every ${minutes ~/ 60} hours',
  _ => 'every $minutes minutes',
};

String? _days(Set<int> weekdays) {
  if (weekdays.isEmpty) return null;
  if (weekdays.length == 7) return 'every day';
  final days = weekdays.toList()..sort();
  final first = dayNames[days.first - 1];
  final last = dayNames[days.last - 1];
  final together = days.last - days.first == days.length - 1;
  if (together && days.length > 2) return '$first to $last';
  return listed([for (final day in days) dayNames[day - 1]]);
}

/// "a", "a and b" or "a, b and c".
String listed(List<Object> items) => items.length == 1
    ? '${items.single}'
    : '${items.take(items.length - 1).join(', ')} and ${items.last}';
