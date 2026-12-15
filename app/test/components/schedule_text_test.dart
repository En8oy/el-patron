import 'package:el_patron/components/schedule_text.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:flutter_test/flutter_test.dart';

const workHours = Window(ClockTime(8, 0), ClockTime(16, 0));

void main() {
  for (final (frequency, text) in const [
    (ExactTimes([ClockTime(8, 30)]), 'at 08:30'),
    (ExactTimes([ClockTime(14, 0), ClockTime(8, 30)]), 'at 08:30 and 14:00'),
    (
      ExactTimes([ClockTime(8, 0), ClockTime(12, 0), ClockTime(20, 0)]),
      'at 08:00, 12:00 and 20:00',
    ),
    (ExactTimes([]), 'no times yet'),
    (Every(60, window: workHours), 'every hour, 08:00 to 16:00'),
    (Every(120, window: workHours), 'every 2 hours, 08:00 to 16:00'),
    (Every(45, window: workHours), 'every 45 minutes, 08:00 to 16:00'),
    (Every(1), 'every minute'),
    (TimesPerDay(3, window: workHours), '3 times a day, 08:00 to 16:00'),
    (TimesPerDay(1, window: workHours), 'once a day, at 08:00'),
    (TimesPerDay(1), 'once a day'),
    (Block(workHours), '08:00 to 16:00'),
  ]) {
    test('a frequency reads "$text"', () => expect(frequency.text, text));
  }

  for (final (days, text) in const [
    ({1, 2, 3, 4, 5, 6, 7}, 'Every day, 08:00 to 16:00'),
    ({5, 4, 3, 2, 1}, 'Mon to Fri, 08:00 to 16:00'),
    ({6, 7}, 'Sat and Sun, 08:00 to 16:00'),
    ({1, 3, 5}, 'Mon, Wed and Fri, 08:00 to 16:00'),
    ({2}, 'Tue, 08:00 to 16:00'),
    (<int>{}, '08:00 to 16:00'),
  ]) {
    test('a schedule reads "$text"', () {
      final schedule = Schedule(
        weekdays: days,
        frequency: const Block(workHours),
      );
      expect(schedule.text, text);
    });
  }
}
