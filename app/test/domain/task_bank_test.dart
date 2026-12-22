import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/domain/task_bank.dart';
import 'package:el_patron/domain/task_bank_texts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final english = taskBank(AppLanguage.english);
  final all = [for (final tasks in english.values) ...tasks];

  Task named(String name) => all.singleWhere((task) => task.name == name);

  test('every subject has at least 5 tasks', () {
    expect(english.keys, BankSubject.values);
    for (final MapEntry(:key, :value) in english.entries) {
      expect(value.length, greaterThanOrEqualTo(5), reason: key.name);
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

  test('every language has the same tasks', () {
    for (final language in AppLanguage.values) {
      final translated = taskBank(language);
      expect(translated.keys, english.keys);
      for (final subject in english.keys) {
        final inEnglish = english[subject]!;
        final inLanguage = translated[subject]!;
        expect(
          inLanguage,
          hasLength(inEnglish.length),
          reason: '${subject.name} in ${language.name}',
        );
        for (final (i, task) in inEnglish.indexed) {
          final other = inLanguage[i];
          final reason = '${task.id} in ${language.name}';
          expect(other.id, task.id, reason: reason);
          expect(other.type, task.type, reason: reason);
          expect(other.closing, task.closing, reason: reason);
          expect(other.goal, task.goal, reason: reason);
          expect(other.usualSchedule, task.usualSchedule, reason: reason);
          expect(
            other.messages,
            hasLength(task.messages.length),
            reason: reason,
          );
          expect(other.steps, hasLength(task.steps.length), reason: reason);
        }
      }
    }
  });

  test('every task has a name and messages in every language', () {
    for (final language in AppLanguage.values) {
      for (final tasks in taskBank(language).values) {
        for (final task in tasks) {
          final reason = '${task.id} in ${language.name}';
          expect(task.name.trim(), isNotEmpty, reason: reason);
          expect(task.messages, isNotEmpty, reason: reason);
          for (final text in [...task.messages, ...task.steps]) {
            expect(text.trim(), isNotEmpty, reason: reason);
          }
        }
      }
    }
  });

  test('names and messages are not repeated in any language', () {
    for (final language in AppLanguage.values) {
      final tasks = taskBank(language).values.expand((tasks) => tasks);
      final names = [for (final task in tasks) task.name];
      expect(names.toSet(), hasLength(names.length), reason: language.name);
      final messages = [for (final task in tasks) ...task.messages];
      expect(
        messages.toSet(),
        hasLength(messages.length),
        reason: language.name,
      );
    }
  });

  test('every text of the bank belongs to one of its tasks', () {
    final ids = {for (final task in all) task.id};
    for (final MapEntry(key: language, value: texts) in bankTexts.entries) {
      expect(texts.keys.toSet(), ids, reason: language.name);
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

  test('a copy keeps the supervision', () {
    const supervision = Supervision(parts: [Part(reps: 3, seconds: 30)]);
    final task = all.first.copyWith(supervision: supervision);
    expect(copyFromBank(task).supervision, supervision);
  });

  test('a copy keeps how it alerts', () {
    final task = all.first.copyWith(alert: AlertStyle.notification);
    expect(copyFromBank(task).alert, AlertStyle.notification);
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
