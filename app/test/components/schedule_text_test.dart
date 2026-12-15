import 'package:el_patron/components/schedule_text.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const workHours = Window(ClockTime(8, 0), ClockTime(16, 0));

void main() {
  final en = textsIn('en');
  final es = textsIn('es');

  for (final (frequency, text, spanish) in const [
    (ExactTimes([ClockTime(8, 30)]), 'at 08:30', '08:30'),
    (
      ExactTimes([ClockTime(14, 0), ClockTime(8, 30)]),
      'at 08:30 and 14:00',
      '08:30 y 14:00',
    ),
    (
      ExactTimes([ClockTime(8, 0), ClockTime(12, 0), ClockTime(20, 0)]),
      'at 08:00, 12:00 and 20:00',
      '08:00, 12:00 y 20:00',
    ),
    (ExactTimes([]), 'no times yet', 'aún sin horas'),
    (
      Every(60, window: workHours),
      'every hour, 08:00 to 16:00',
      'cada hora, de 08:00 a 16:00',
    ),
    (
      Every(120, window: workHours),
      'every 2 hours, 08:00 to 16:00',
      'cada 2 horas, de 08:00 a 16:00',
    ),
    (
      Every(45, window: workHours),
      'every 45 minutes, 08:00 to 16:00',
      'cada 45 minutos, de 08:00 a 16:00',
    ),
    (Every(90), 'every 90 minutes', 'cada 90 minutos'),
    (Every(1), 'every minute', 'cada minuto'),
    (
      TimesPerDay(3, window: workHours),
      '3 times a day, 08:00 to 16:00',
      '3 veces al día, de 08:00 a 16:00',
    ),
    (
      TimesPerDay(1, window: workHours),
      'once a day, at 08:00',
      'una vez al día, 08:00',
    ),
    (TimesPerDay(1), 'once a day', 'una vez al día'),
    (TimesPerDay(4), '4 times a day', '4 veces al día'),
    (Block(workHours), '08:00 to 16:00', 'de 08:00 a 16:00'),
  ]) {
    test('a frequency reads "$text"', () => expect(frequency.textIn(en), text));
    test('in Spanish, "$text" reads "$spanish"', () {
      expect(frequency.textIn(es), spanish);
    });
  }

  for (final (days, frequency, text, spanish) in const [
    (
      {1, 2, 3, 4, 5, 6, 7},
      Block(workHours),
      'Every day, 08:00 to 16:00',
      'Todos los días, de 08:00 a 16:00',
    ),
    (
      {1, 2, 3, 4, 5, 6, 7},
      Every(60, window: workHours),
      'Every day, every hour, 08:00 to 16:00',
      'Todos los días, cada hora, de 08:00 a 16:00',
    ),
    (
      {5, 4, 3, 2, 1},
      Block(workHours),
      'Mon to Fri, 08:00 to 16:00',
      'Lun a vie, de 08:00 a 16:00',
    ),
    (
      {1, 2, 3, 4, 5},
      ExactTimes([ClockTime(17, 30)]),
      'Mon to Fri, at 17:30',
      'Lun a vie, 17:30',
    ),
    (
      {1, 3},
      ExactTimes([ClockTime(8, 0), ClockTime(14, 0)]),
      'Mon and Wed, at 08:00 and 14:00',
      'Lun y mié, 08:00 y 14:00',
    ),
    (
      {6, 7},
      Block(workHours),
      'Sat and Sun, 08:00 to 16:00',
      'Sáb y dom, de 08:00 a 16:00',
    ),
    (
      {1, 3, 5},
      Block(workHours),
      'Mon, Wed and Fri, 08:00 to 16:00',
      'Lun, mié y vie, de 08:00 a 16:00',
    ),
    ({2}, Block(workHours), 'Tue, 08:00 to 16:00', 'Mar, de 08:00 a 16:00'),
    (<int>{}, Block(workHours), '08:00 to 16:00', 'De 08:00 a 16:00'),
  ]) {
    final schedule = Schedule(weekdays: days, frequency: frequency);
    test('a schedule reads "$text"', () => expect(schedule.textIn(en), text));
    test('in Spanish, a schedule reads "$spanish"', () {
      expect(schedule.textIn(es), spanish);
    });
  }

  for (final (goal, usual, text, spanish) in const [
    (null, null, 'No usual schedule', 'Sin horario habitual'),
    (
      Minutes(1),
      null,
      '1 minute, no usual schedule',
      '1 minuto, sin horario habitual',
    ),
    (
      Minutes(45),
      Every(90),
      '45 minutes, every 90 minutes',
      '45 minutos, cada 90 minutos',
    ),
    (
      Repetitions(1),
      TimesPerDay(1),
      '1 repetition, once a day',
      '1 repetición, una vez al día',
    ),
    (
      Repetitions(10),
      TimesPerDay(4),
      '10 repetitions, 4 times a day',
      '10 repeticiones, 4 veces al día',
    ),
  ]) {
    test('a task reads "$text", and in Spanish "$spanish"', () {
      final task = Task(
        id: 'task',
        name: 'Task',
        type: TaskType.other,
        closing: Closing.optionalNote,
        goal: goal,
        usualSchedule: usual == null
            ? null
            : Schedule(weekdays: const {1}, frequency: usual),
      );
      expect(taskDetail(task, en), text);
      expect(taskDetail(task, es), spanish);
    });
  }

  test('a weekday has its name, with a capital only in English', () {
    expect(
      [for (var day = 1; day <= 7; day++) weekdayName(day, en)],
      [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ],
    );
    expect(
      [for (var day = 1; day <= 7; day++) weekdayName(day, es)],
      [
        'lunes',
        'martes',
        'miércoles',
        'jueves',
        'viernes',
        'sábado',
        'domingo',
      ],
    );
  });
}
