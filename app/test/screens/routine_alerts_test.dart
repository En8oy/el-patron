import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/routine_alerts_screen.dart';
import 'package:el_patron/screens/routine_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';

const _gym = Task(
  id: 'gym',
  name: 'Gym',
  type: TaskType.exercise,
  closing: Closing.quantity,
);
const _water = Task(
  id: 'water',
  name: 'Water',
  type: TaskType.other,
  closing: Closing.optionalNote,
);

/// The gym twice, which is still one task.
const _week = Routine(
  id: 'week',
  name: 'Work week',
  entries: [
    RoutineEntry(id: 'e-water', task: _water),
    RoutineEntry(id: 'e-gym', task: _gym),
    RoutineEntry(id: 'e-gym-again', task: _gym),
  ],
);

/// Fails to save a task.
class _BrokenTasks extends TaskRepository {
  _BrokenTasks(super.db);

  @override
  Future<Task> update(String id, Task Function(Task? latest) change) =>
      throw Exception('disk full');
}

void main() {
  setUpAll(loadTitleFont);

  late AppDatabase db;
  late TaskRepository tasks;
  late RoutineRepository routines;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tasks = TaskRepository(db);
    routines = RoutineRepository(db);
  });
  tearDown(() => db.close());

  /// Opens the [routine] with the tasks of the week saved.
  void testAlerts(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    Routine routine = _week,
    TaskRepository Function()? repository,
  }) => testWidgets(name, (tester) async {
    setView(tester);
    await tester.runAsync(() async {
      await tasks.save(_water);
      await tasks.save(_gym);
      await routines.save(routine);
    });
    await tester.pumpWidget(
      testApp(
        home: RoutineScreen(
          tasks: repository?.call() ?? tasks,
          routines: routines,
          routineId: routine.id,
          now: DateTime.now,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await body(tester);
    await closeApp(tester);
  });

  // The database answers in real time, which a widget test does not have.
  Future<List<Task>> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => tasks.watchAll().first))!;

  Future<void> open(WidgetTester tester) async {
    await tapOn(tester, find.text('Alerts'));
    expect(find.byType(RoutineAlertsScreen), findsOneWidget);
  }

  /// The choice called [label] of the task called [task].
  Finder choiceOf(String task, String label) => find.descendant(
    of: find.byKey(ValueKey(task)),
    matching: find.text(label),
  );

  bool isChosen(WidgetTester tester, String task, String label) => tester
      .widget<ShadToggle>(
        find.ancestor(
          of: choiceOf(task, label),
          matching: find.byType(ShadToggle),
        ),
      )
      .value;

  testAlerts('lists each task once, by name, with how it alerts', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Work week'), findsOneWidget);
    expect(find.text('Gym'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Gym')).dy,
      lessThan(tester.getTopLeft(find.text('Water')).dy),
    );
    expect(isChosen(tester, 'gym', 'Cover the screen'), isTrue);
    expect(isChosen(tester, 'water', 'Notification'), isTrue);
    await expectFits(tester);
  });

  testAlerts('saves each choice at once', (tester) async {
    await open(tester);
    await tapOn(tester, choiceOf('gym', 'Notification'));
    await tapOn(tester, choiceOf('water', 'Cover the screen'));
    expect(await stored(tester), [
      _gym.copyWith(alert: AlertStyle.notification),
      _water.copyWith(alert: AlertStyle.fullScreen),
    ]);
    expect(isChosen(tester, 'gym', 'Notification'), isTrue);
    expect(isChosen(tester, 'water', 'Cover the screen'), isTrue);

    await tapOn(tester, find.text('Back'));
    expect(find.byType(RoutineAlertsScreen), findsNothing);
  });

  testAlerts(
    'says when a choice is not saved',
    repository: () => _BrokenTasks(db),
    (tester) async {
      await open(tester);
      await tapOn(tester, choiceOf('gym', 'Notification'));
      expect(find.text('The task was not saved'), findsOneWidget);
      expect(await stored(tester), [_gym, _water]);
      await tapOn(tester, find.bySemanticsLabel('Close'));
    },
  );

  testAlerts('says when the routine is deleted meanwhile', (tester) async {
    await open(tester);
    await tester.runAsync(() => routines.delete('week'));
    await tester.pumpAndSettle();
    expect(find.text('This routine was deleted.'), findsOneWidget);
  });

  testAlerts(
    'an empty routine has nothing to list',
    routine: const Routine(id: 'week', name: 'Work week', entries: []),
    (tester) async {
      expect(find.text('Alerts'), findsNothing);
    },
  );
}
