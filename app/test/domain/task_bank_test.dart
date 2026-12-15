import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/domain/task_bank.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final all = [for (final tasks in taskBank.values) ...tasks];

  Task named(String name) => all.singleWhere((task) => task.name == name);

  test('every subject has at least 3 tasks', () {
    expect(taskBank.keys, BankSubject.values);
    for (final MapEntry(:key, :value) in taskBank.entries) {
      expect(value.length, greaterThanOrEqualTo(3), reason: key.name);
    }
  });

  test('every bank schedule is valid', () {
    for (final task in all) {
      expect(task.usualSchedule, isNotNull, reason: task.name);
      expect(validate(task.usualSchedule!), isEmpty, reason: task.name);
    }
  });

  test('every task has its own id and name, and can be saved as it is', () {
    expect({for (final task in all) task.id}, hasLength(all.length));
    expect({for (final task in all) task.name}, hasLength(all.length));
    for (final task in all) {
      for (final text in [task.name, ...task.messages, ...task.steps]) {
        expect(text, isNotEmpty, reason: task.name);
        expect(text, text.trim(), reason: task.name);
      }
      expect(task.messages, isNotEmpty, reason: task.name);
      expect(task.goal?.value ?? 1, greaterThan(0), reason: task.name);
    }
  });

  test('a copy has a new id and the same content', () {
    for (final task in all) {
      final copy = copyFromBank(task);
      expect(copy.id, isNot(task.id));
      expect(copyFromBank(task).id, isNot(copy.id));
      expect(
        copy,
        Task(
          id: copy.id,
          name: task.name,
          type: task.type,
          closing: task.closing,
          goal: task.goal,
          messages: task.messages,
          steps: task.steps,
          usualSchedule: task.usualSchedule,
        ),
      );
    }
  });

  test('has the tasks people expect', () {
    for (final name in [
      'Stretching',
      'Language practice',
      'Vocabulary review',
      'Focused study',
      'Read',
      'Check email',
      'Plan the day',
      'Go to bed on time',
    ]) {
      named(name);
    }
    expect(named('Leg day').steps, isNotEmpty);
    expect(named('10 push-ups').goal, const Repetitions(10));
    expect(
      named('Drink water').usualSchedule!.frequency,
      const TimesPerDay(4, window: Window(ClockTime(9, 0), ClockTime(18, 0))),
    );
  });

  test('has one block: Work, from Monday to Friday, 08:00 to 16:00', () {
    final blocks = all.where((t) => t.usualSchedule!.frequency is Block);
    expect(blocks.single.name, 'Work');
    expect(
      blocks.single.usualSchedule,
      const Schedule(
        weekdays: {1, 2, 3, 4, 5},
        frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
      ),
    );
  });
}
