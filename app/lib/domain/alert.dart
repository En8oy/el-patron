import 'dart:convert';

import 'package:collection/collection.dart';

import 'activation.dart';
import 'playing.dart';
import 'routine.dart';
import 'task.dart';

/// Why an alert happens.
enum AlertReason { task, reminder, blockStart }

/// How late an alert can still be shown.
const _lateLimit = Duration(minutes: 30);
const _snooze = Duration(minutes: 5);
const _maxSnoozes = 2;
const _remembered = Duration(days: 2);

/// The farthest a [DateTime] can be from the epoch.
const _maxMilliseconds = 8640000000000000;

/// Something to tell the person at a moment.
class Alert {
  const Alert({
    required this.id,
    required this.at,
    required this.reason,
    required this.entry,
  });

  /// The same after planning again.
  final String id;
  final DateTime at;
  final AlertReason reason;
  final RoutineEntry entry;

  /// Only a task can cover the screen.
  AlertStyle get style => reason == AlertReason.task
      ? entry.task.alertStyle
      : AlertStyle.notification;
}

/// The alerts from [from], included, to [to], not included, sorted by time and
/// then by the order of the entries. [history] holds every activation and
/// [routines] the routines that exist.
List<Alert> alertsBetween(
  List<Activation> history,
  List<Routine> routines,
  DateTime from,
  DateTime to,
) {
  // By id: two warnings can fall on the same time of an hour that repeats.
  final alerts = <String, Alert>{};
  final order = <String, int>{};

  void add(RoutineEntry entry, DateTime at, AlertReason reason) {
    if (at.isBefore(from) || !at.isBefore(to)) return;
    // The local date and time, without the zone.
    final id = '${entry.id} ${at.toIso8601String()} ${reason.name}';
    alerts.putIfAbsent(
      id,
      () => Alert(id: id, at: at, reason: reason, entry: entry),
    );
  }

  for (final routine in routines) {
    // A warning can be days before its task, so look that far past [to].
    var longest = 0;
    for (final (i, entry) in routine.entries.indexed) {
      order[entry.id] = i;
      final warning = routine.scheduleOf(entry)?.reminderMinutes ?? 0;
      if (warning > longest) longest = warning;
    }
    final last = to.add(Duration(minutes: longest));
    for (
      var day = DateTime(from.year, from.month, from.day);
      !day.isAfter(last);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      for (final PlannedTask(:entry, :at) in planFor(routine, day)) {
        if (playingAt(history, routines, at)?.routine.id != routine.id) {
          continue;
        }
        add(
          entry,
          at,
          entry.isBlock ? AlertReason.blockStart : AlertReason.task,
        );
        final warning = routine.scheduleOf(entry)!.reminderMinutes ?? 0;
        if (warning > 0) {
          add(
            entry,
            at.subtract(Duration(minutes: warning)),
            AlertReason.reminder,
          );
        }
      }
    }
  }
  final sorted = alerts.values.toList();
  // Not List.sort, which is not stable.
  mergeSort(
    sorted,
    compare: (a, b) {
      final byTime = a.at.compareTo(b.at);
      return byTime != 0
          ? byTime
          : order[a.entry.id]!.compareTo(order[b.entry.id]!);
    },
  );
  return sorted;
}

/// The last thing answered to an alert.
class _Answer {
  const _Answer({required this.at, required this.snoozes, this.until});

  /// When it was answered.
  final DateTime at;
  final int snoozes;

  /// When a snoozed alert comes back. Null when it does not.
  final DateTime? until;
}

/// What was answered on this device. It does not change: answering gives
/// another log.
class AlertLog {
  const AlertLog() : _answers = const {};

  const AlertLog._(this._answers);

  /// The log written by [toJson]; an empty one when [text] is not one.
  factory AlertLog.fromJson(String text) {
    DateTime moment(Object? milliseconds) {
      if (milliseconds is! int ||
          milliseconds < -_maxMilliseconds ||
          milliseconds > _maxMilliseconds) {
        throw const FormatException();
      }
      return DateTime.fromMillisecondsSinceEpoch(milliseconds);
    }

    try {
      final json = jsonDecode(text);
      if (json is! Map<String, dynamic>) return const AlertLog();
      return AlertLog._({
        for (final MapEntry(:key, :value) in json.entries)
          key: switch (value) {
            {'at': final int at, 'snoozes': final int snoozes} => _Answer(
              at: moment(at),
              snoozes: snoozes,
              until: value.containsKey('until') ? moment(value['until']) : null,
            ),
            _ => throw const FormatException(),
          },
      });
    } on FormatException {
      return const AlertLog();
    }
  }

  final Map<String, _Answer> _answers;

  /// Instants, not local times, which a repeated hour would make ambiguous.
  String toJson() => jsonEncode({
    for (final MapEntry(:key, :value) in _answers.entries)
      key: {
        'at': value.at.millisecondsSinceEpoch,
        'snoozes': value.snoozes,
        'until': ?value.until?.millisecondsSinceEpoch,
      },
  });

  /// The alert [id] is done with.
  AlertLog answer(String id, DateTime now) =>
      _with(id, _Answer(at: now, snoozes: _snoozes(id)));

  /// The alert [id] comes back 5 minutes after [now], if it still can.
  AlertLog snooze(String id, DateTime now) => canSnooze(id)
      ? _with(
          id,
          _Answer(at: now, snoozes: _snoozes(id) + 1, until: now.add(_snooze)),
        )
      : this;

  /// Each alert can be snoozed twice, and not once it is done with: a late
  /// press must not bring it back.
  bool canSnooze(String id) {
    final answer = _answers[id];
    return answer == null ||
        (answer.until != null && answer.snoozes < _maxSnoozes);
  }

  /// A log without what was answered more than 2 days before [now].
  AlertLog withoutOld(DateTime now) => AlertLog._({
    for (final MapEntry(:key, :value) in _answers.entries)
      if (now.difference(value.at) <= _remembered) key: value,
  });

  int _snoozes(String id) => _answers[id]?.snoozes ?? 0;

  AlertLog _with(String id, _Answer answer) =>
      AlertLog._({..._answers, id: answer});

  /// When [alert] has to be shown: its time, or the end of its snooze. Null
  /// once it is done with.
  DateTime? _dueTime(Alert alert) {
    final answer = _answers[alert.id];
    return answer == null ? alert.at : answer.until;
  }
}

/// The alerts to show at [now], oldest first: those whose time, or whose end of
/// snooze, has come and is at most 30 minutes ago.
List<Alert> dueAt(List<Alert> alerts, AlertLog log, DateTime now) {
  final due = [
    for (final alert in alerts)
      if (log._dueTime(alert) case final time?
          when !time.isAfter(now) && now.difference(time) <= _lateLimit)
        alert,
  ];
  mergeSort(due, compare: (a, b) => a.at.compareTo(b.at));
  return due;
}

/// The first moment after [now] when [dueAt] can give something new, or null.
DateTime? nextMoment(List<Alert> alerts, AlertLog log, DateTime now) => [
  for (final alert in alerts)
    if (log._dueTime(alert) case final time? when time.isAfter(now)) time,
].minOrNull;
