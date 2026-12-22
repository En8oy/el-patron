import 'package:intl/intl.dart';

import '../domain/schedule.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import 'task_row.dart';

extension FrequencyText on Frequency {
  /// In short plain words, such as "every hour, 08:00 to 16:00". Hours that
  /// are missing are left out.
  String textIn(AppTexts t) => switch (this) {
    ExactTimes(times: []) => t.noTimesYet,
    ExactTimes() => t.atTimes(listed(timesFor(this), t)),
    Every(:final minutes, :final window) => [
      _interval(minutes, t),
      ?window?.textIn(t),
    ].join(', '),
    TimesPerDay(count: 1, window: _?) => [
      t.timesADay(1),
      t.atTimes('${timesFor(this).single}'),
    ].join(', '),
    TimesPerDay(:final count, :final window) => [
      t.timesADay(count),
      ?window?.textIn(t),
    ].join(', '),
    Block(:final window) => window.textIn(t),
  };
}

extension ScheduleText on Schedule {
  /// The days and times, such as "Mon to Fri, at 17:30".
  String textIn(AppTexts t) =>
      [?daysText(weekdays, t), frequency.textIn(t)].join(', ').capitalized;
}

extension on Window {
  String textIn(AppTexts t) => t.hoursFromTo('$from', '$to');
}

/// What a task is about in one line: its goal or parts and how often it happens.
String taskDetail(Task task, AppTexts t) => [
  ?task.aimIn(t),
  task.usualSchedule?.frequency.textIn(t) ?? t.noUsualSchedule,
].join(', ').capitalized;

/// The name of a day, 1 (Monday) to 7 (Sunday). In Spanish it has no capital.
String weekdayName(int weekday, AppTexts t) =>
    DateFormat.EEEE(t.localeName).format(_dayOn(weekday));

/// Like [weekdayName], but short, such as "Mon".
String shortWeekdayName(int weekday, AppTexts t) =>
    DateFormat.E(t.localeName).format(_dayOn(weekday));

/// Any day that is this [weekday]. The first of January 2024 was a Monday.
DateTime _dayOn(int weekday) => DateTime(2024, 1, weekday);

String _interval(int minutes, AppTexts t) =>
    minutes % 60 == 0 ? t.everyHours(minutes ~/ 60) : t.everyMinutes(minutes);

/// The days, such as "Mon to Fri" or "every day". Null when there is none.
String? daysText(Set<int> weekdays, AppTexts t) {
  if (weekdays.isEmpty) return null;
  if (weekdays.length == 7) return t.everyDay;
  final days = weekdays.toList()..sort();
  final names = [for (final day in days) shortWeekdayName(day, t)];
  final together = days.last - days.first == days.length - 1;
  if (together && days.length > 2) {
    return t.daysFromTo(names.first, names.last);
  }
  return listed(names, t);
}
