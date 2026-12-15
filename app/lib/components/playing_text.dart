import '../domain/playing.dart';
import 'weekday_picker.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Such as "Tuesday, December 15", with the year when it is not that of [now].
String dayText(DateTime day, {required DateTime now}) => [
  '${weekdayName(day.weekday)}, ${monthName(day)} ${day.day}',
  if (day.year != now.year) '${day.year}',
].join(', ');

String monthName(DateTime day) => _monthNames[day.month - 1];

extension PlayingText on Playing {
  /// Such as "Vacation is playing until Friday, December 18".
  String status(DateTime now) => [
    '${routine.name} is playing',
    if (until case final until?) 'until ${dayText(until, now: now)}',
  ].join(' ');

  /// What happens after the last day, or null when there is none.
  String? get afterwards => switch (next) {
    _ when until == null => null,
    null => 'Then no routine plays.',
    final next when next.id == routine.id => 'Then it keeps playing.',
    final next => 'Then ${next.name} returns.',
  };

  /// How long it plays, in a few words of its own.
  String duration(DateTime now) => switch (until) {
    null => 'Until you change it.',
    final until => 'Until ${dayText(until, now: now)}. $afterwards',
  };
}
