import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

Task task(TaskType type, [AlertStyle? alert]) => Task(
  id: 'id',
  name: 'Task',
  type: type,
  closing: defaultClosing(type),
  alert: alert,
);

void main() {
  test('a task without a choice alerts as its type says', () {
    expect(task(TaskType.study).alertStyle, AlertStyle.fullScreen);
    expect(task(TaskType.exercise).alertStyle, AlertStyle.fullScreen);
    expect(task(TaskType.other).alertStyle, AlertStyle.notification);
  });

  test('the choice wins over the type', () {
    for (final type in TaskType.values) {
      for (final style in AlertStyle.values) {
        expect(task(type, style).alertStyle, style);
      }
    }
  });

  test('a copy changes or clears the choice', () {
    final chosen = task(TaskType.other, AlertStyle.fullScreen);
    expect(chosen.copyWith().alert, AlertStyle.fullScreen);
    expect(
      chosen.copyWith(alert: AlertStyle.notification).alert,
      AlertStyle.notification,
    );
    expect(chosen.copyWith(clearAlert: true), task(TaskType.other));
    expect(chosen, isNot(task(TaskType.other)));
  });
}
