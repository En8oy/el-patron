import 'dart:math';

import 'package:el_patron/alerts/alert_content.dart';
import 'package:el_patron/components/boss_lines.dart';
import 'package:el_patron/domain/alert.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../components/harness.dart';

final _at = DateTime(2026, 12, 22, 16, 30);

Alert _alert({
  List<String> messages = const [],
  Goal? goal,
  AlertReason reason = AlertReason.task,
  int? reminder,
  DateTime? at,
}) => Alert(
  id: 'id',
  at: at ?? _at,
  reason: reason,
  entry: RoutineEntry(
    id: 'e',
    task: Task(
      id: 'gym',
      name: 'Gym',
      type: TaskType.exercise,
      closing: Closing.optionalNote,
      goal: goal,
      messages: messages,
      usualSchedule: Schedule(
        weekdays: const {2},
        frequency: const ExactTimes([ClockTime(16, 30)]),
        reminderMinutes: reminder,
      ),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AlertContent content(
    Alert alert, {
    String language = 'en',
    String? last,
    Random? random,
    DateTime? now,
    bool canSnooze = true,
  }) => contentOf(
    alert,
    texts: textsIn(language),
    now: now ?? alert.at,
    canSnooze: canSnooze,
    look: const Look(),
    brightness: Brightness.light,
    last: last,
    random: random,
  );

  test('says the alert in words', () {
    final made = content(
      _alert(messages: ['Go'], goal: const Minutes(20)),
      language: 'es',
      canSnooze: false,
    );
    expect(made.id, 'id');
    expect(made.at, _at);
    expect(made.title, 'Gym');
    expect(made.aim, '20 minutos');
    expect(made.message, 'Go');
    expect(made.canSnooze, isFalse);
    expect(made.language, AppLanguage.spanish);
  });

  test('takes any message of the task but the last one', () {
    final alert = _alert(messages: ['a', 'b', 'c']);
    final seen = {
      for (var seed = 0; seed < 50; seed++)
        content(alert, last: 'b', random: Random(seed)).message,
    };
    expect(seen, {'a', 'c'});
  });

  test('repeats the only message there is', () {
    expect(content(_alert(messages: ['a']), last: 'a').message, 'a');
  });

  test('without messages, El Patrón says one of his lines', () {
    for (final language in ['en', 'es']) {
      final lines = bossLines(BossMood.alert, textsIn(language));
      expect(lines, hasLength(bossLineCount));
      final seen = {
        for (var seed = 0; seed < 50; seed++)
          content(
            _alert(),
            language: language,
            last: lines.first,
            random: Random(seed),
          ).message,
      };
      expect(seen, lines.skip(1).toSet());
    }
  });

  test('a warning says how long is left', () {
    final warning = _alert(
      messages: ['Go'],
      reason: AlertReason.reminder,
      reminder: 10,
      at: _at.subtract(const Duration(minutes: 10)),
    );
    expect(content(warning).message, 'In 10 minutes');
    expect(content(warning, language: 'es').message, 'En 10 minutos');
    Duration seconds(int count) => Duration(seconds: count);
    expect(
      content(warning, now: warning.at.add(seconds(20))).message,
      'In 10 minutes',
    );
    expect(
      content(warning, now: warning.at.add(seconds(9 * 60))).message,
      'In 1 minute',
    );
    expect(
      content(warning, now: warning.at.add(seconds(15 * 60))).message,
      'It is time',
    );
  });

  test('the start of a block says that it starts', () {
    final start = _alert(messages: ['Go'], reason: AlertReason.blockStart);
    expect(content(start).message, 'Starting now');
    expect(content(start, language: 'es').message, 'Ya empieza');
  });

  test('its JSON keeps any text', () {
    const odd = 'a "b" \\ \n\t {} ñ 🤠 \u0000 \u2028 \ud800';
    final made = AlertContent(
      id: odd,
      at: _at,
      title: odd,
      aim: odd,
      message: odd,
      canSnooze: true,
      language: AppLanguage.spanish,
      look: const Look(
        style: PatronStyle.neon,
        main: PatronColor.green,
        accent: PatronColor.pink,
      ),
      brightness: Brightness.dark,
    );
    final read = AlertContent.fromJson(made.toJson());
    expect(read.id, odd);
    expect(read.at, _at);
    expect(read.title, odd);
    expect(read.aim, odd);
    expect(read.message, odd);
    expect(read.canSnooze, isTrue);
    expect(read.language, AppLanguage.spanish);
    expect(read.look, made.look);
    expect(read.brightness, Brightness.dark);
  });

  test('its JSON keeps what is missing', () {
    final read = AlertContent.fromJson(content(_alert()).toJson());
    expect(read.aim, isNull);
    expect(read.look, const Look());
  });

  test('a JSON that cannot be read throws', () {
    final good = content(_alert()).toJson();
    for (final bad in [
      '',
      'no',
      '[]',
      '{}',
      good.substring(1),
      good.replaceFirst('"en"', '"xx"'),
      good.replaceFirst('"comic"', '"xx"'),
      good.replaceFirst('"light"', '"xx"'),
      good.replaceFirst('"Gym"', '3'),
      good.replaceFirst(RegExp(r'"at":\d+'), '"at":9000000000000000'),
      good.replaceFirst(RegExp(r'"at":\d+'), '"at":-9000000000000000'),
      // The smallest integer, which has no absolute value.
      good.replaceFirst(RegExp(r'"at":\d+'), '"at":-9223372036854775808'),
    ]) {
      expect(
        () => AlertContent.fromJson(bad),
        throwsFormatException,
        reason: bad,
      );
    }
  });
}
