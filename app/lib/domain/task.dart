import 'package:collection/collection.dart';

import 'schedule.dart';
import 'supervision.dart';

enum TaskType { study, exercise, other }

/// What the user is asked for when they finish a task.
enum Closing { requiredNote, optionalNote, quantity }

Closing defaultClosing(TaskType type) => switch (type) {
  TaskType.study => Closing.requiredNote,
  TaskType.exercise => Closing.quantity,
  TaskType.other => Closing.optionalNote,
};

/// How a task alerts when it is due.
enum AlertStyle { fullScreen, notification }

AlertStyle defaultAlertStyle(TaskType type) => switch (type) {
  TaskType.study || TaskType.exercise => AlertStyle.fullScreen,
  TaskType.other => AlertStyle.notification,
};

/// What a task aims for each time it is done.
sealed class Goal {
  const Goal(this.value);

  final int value;

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType && other is Goal && other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);
}

class Minutes extends Goal {
  const Minutes(super.value);
}

class Repetitions extends Goal {
  const Repetitions(super.value);
}

/// Something to do, kept in the library and reused by routines.
class Task {
  const Task({
    required this.id,
    required this.name,
    required this.type,
    required this.closing,
    this.goal,
    this.messages = const [],
    this.steps = const [],
    this.usualSchedule,
    this.supervision,
    this.alert,
  });

  final String id;
  final String name;
  final TaskType type;
  final Closing closing;
  final Goal? goal;
  final List<String> messages;
  final List<String> steps;

  /// When the task happens unless a routine says otherwise.
  final Schedule? usualSchedule;

  /// The parts and times the task is supervised by; null for a simple task.
  final Supervision? supervision;

  /// How the person chose to be alerted; null to follow the [type].
  final AlertStyle? alert;

  /// How it alerts, chosen or not.
  AlertStyle get alertStyle => alert ?? defaultAlertStyle(type);

  /// A copy with the given fields replaced. [goal], [usualSchedule],
  /// [supervision] and [alert] cannot be cleared by passing null: use
  /// [clearGoal], [clearUsualSchedule], [clearSupervision] and [clearAlert].
  Task copyWith({
    String? id,
    String? name,
    TaskType? type,
    Closing? closing,
    Goal? goal,
    bool clearGoal = false,
    List<String>? messages,
    List<String>? steps,
    Schedule? usualSchedule,
    bool clearUsualSchedule = false,
    Supervision? supervision,
    bool clearSupervision = false,
    AlertStyle? alert,
    bool clearAlert = false,
  }) => Task(
    id: id ?? this.id,
    name: name ?? this.name,
    type: type ?? this.type,
    closing: closing ?? this.closing,
    goal: clearGoal ? null : goal ?? this.goal,
    messages: messages ?? this.messages,
    steps: steps ?? this.steps,
    usualSchedule: clearUsualSchedule
        ? null
        : usualSchedule ?? this.usualSchedule,
    supervision: clearSupervision ? null : supervision ?? this.supervision,
    alert: clearAlert ? null : alert ?? this.alert,
  );

  @override
  bool operator ==(Object other) =>
      other is Task &&
      other.id == id &&
      other.name == name &&
      other.type == type &&
      other.closing == closing &&
      other.goal == goal &&
      const ListEquality<String>().equals(other.messages, messages) &&
      const ListEquality<String>().equals(other.steps, steps) &&
      other.usualSchedule == usualSchedule &&
      other.supervision == supervision &&
      other.alert == alert;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    type,
    closing,
    goal,
    const ListEquality<String>().hash(messages),
    const ListEquality<String>().hash(steps),
    usualSchedule,
    supervision,
    alert,
  );
}
