import 'dart:convert';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';

import '../components/boss_lines.dart';
import '../components/task_row.dart' show AimText;
import '../domain/alert.dart';
import '../domain/language.dart';
import '../domain/look.dart';
import '../l10n/texts.dart';

/// What an alert shows, already in words, so that whoever shows it needs
/// neither the database nor the account.
class AlertContent {
  const AlertContent({
    required this.id,
    required this.at,
    required this.title,
    this.aim,
    required this.message,
    required this.canSnooze,
    required this.language,
    required this.look,
    required this.brightness,
  });

  /// Reads what [toJson] writes. Throws [FormatException] when it cannot.
  factory AlertContent.fromJson(String text) {
    T named<T>(List<T> values, Object? code, String Function(T value) of) =>
        values.firstWhereOrNull((value) => of(value) == code) ??
        (throw const FormatException('An unknown code'));
    PatronColor? color(Object? code) => code == null
        ? null
        : named<PatronColor>(PatronColor.values, code, (c) => c.code);

    switch (jsonDecode(text)) {
      case {
        'id': final String id,
        'at': final int at,
        'title': final String title,
        'aim': final String? aim,
        'message': final String message,
        'canSnooze': final bool canSnooze,
        'language': final String language,
        'style': final String style,
        'main': final String? main,
        'accent': final String? accent,
        'brightness': final String? brightness,
      }:
        // The farthest a moment can be from the epoch. Not with [int.abs],
        // which stays negative for the smallest integer.
        if (at < -8640000000000000 || at > 8640000000000000) {
          throw const FormatException('Not a moment');
        }
        return AlertContent(
          id: id,
          at: DateTime.fromMillisecondsSinceEpoch(at),
          title: title,
          aim: aim,
          message: message,
          canSnooze: canSnooze,
          language: named(AppLanguage.values, language, (l) => l.code),
          look: Look(
            style: named(PatronStyle.values, style, (s) => s.code),
            main: color(main),
            accent: color(accent),
          ),
          brightness: brightness == null
              ? null
              : named<Brightness>(Brightness.values, brightness, (b) => b.name),
        );
      default:
        throw const FormatException('Not an alert');
    }
  }

  /// The one of its [Alert].
  final String id;

  /// When it was due.
  final DateTime at;

  /// The name of the task.
  final String title;

  /// Its goal or parts, if it has any.
  final String? aim;
  final String message;
  final bool canSnooze;
  final AppLanguage language;
  final Look look;

  /// Null to follow the system when it is shown.
  final Brightness? brightness;

  /// The same, with another message.
  AlertContent saying(String message) => AlertContent(
    id: id,
    at: at,
    title: title,
    aim: aim,
    message: message,
    canSnooze: canSnooze,
    language: language,
    look: look,
    brightness: brightness,
  );

  String toJson() => jsonEncode({
    'id': id,
    'at': at.millisecondsSinceEpoch,
    'title': title,
    'aim': aim,
    'message': message,
    'canSnooze': canSnooze,
    'language': language.code,
    'style': look.style.code,
    'main': look.main?.code,
    'accent': look.accent?.code,
    'brightness': brightness?.name,
  });
}

/// The language of [texts].
AppLanguage languageOf(AppTexts texts) =>
    AppLanguage.values.singleWhere((l) => l.code == texts.localeName);

/// What the trial of an alert shows, in the language of [texts].
AlertContent trialContent({
  required AppTexts texts,
  required DateTime now,
  required Look look,
  required Brightness brightness,
}) => AlertContent(
  id: 'trial',
  at: now,
  title: texts.trialTitle,
  message: texts.trialMessage,
  canSnooze: false,
  language: languageOf(texts),
  look: look,
  brightness: brightness,
);

/// What [alert] shows at [now], in the language of [texts].
///
/// A task says one of its messages at [random], or a line of El Patrón without
/// any, and not the [last] one when there are others.
AlertContent contentOf(
  Alert alert, {
  required AppTexts texts,
  required DateTime now,
  required bool canSnooze,
  required Look look,
  required Brightness? brightness,
  String? last,
  Random? random,
}) {
  final task = alert.entry.task;
  String message() {
    final all = task.messages.isEmpty
        ? bossLines(BossMood.alert, texts)
        : task.messages;
    final others = [
      for (final message in all)
        if (message != last) message,
    ];
    final choices = others.isEmpty ? all : others;
    return choices[(random ?? Random()).nextInt(choices.length)];
  }

  /// The minutes from [now] to the task that a warning is about.
  int left() {
    final warning = alert.entry.baseSchedule?.reminderMinutes ?? 0;
    final time = alert.at.add(Duration(minutes: warning)).difference(now);
    return max(0, (time.inSeconds / 60).ceil());
  }

  return AlertContent(
    id: alert.id,
    at: alert.at,
    title: task.name,
    aim: task.aimIn(texts),
    message: switch (alert.reason) {
      AlertReason.task => message(),
      AlertReason.reminder => texts.alertIn(left()),
      AlertReason.blockStart => texts.alertBlockStarts,
    },
    canSnooze: canSnooze,
    language: languageOf(texts),
    look: look,
    brightness: brightness,
  );
}
