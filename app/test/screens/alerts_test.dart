import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/alerts/alert_device.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/opening_failed_screen.dart';
import 'package:el_patron/screens/supervision_screen.dart';
import 'package:el_patron/screens/task_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../alerts/fake_alert_device.dart';
import '../components/harness.dart';
import '../device/fake_linux_desktop.dart';
import 'signed_in_app.dart';

RoutineEntry _entry(
  String name,
  int minute, {
  Supervision? supervision,
  AlertStyle alert = AlertStyle.fullScreen,
}) => RoutineEntry(
  id: 'e-$name',
  task: Task(
    id: name,
    name: name,
    type: TaskType.exercise,
    closing: Closing.optionalNote,
    alert: alert,
    supervision: supervision,
    usualSchedule: Schedule(
      weekdays: const {2},
      frequency: ExactTimes([ClockTime(8, minute)]),
    ),
  ),
);

final _entries = [
  _entry(
    'Ladder',
    10,
    supervision: const Supervision(
      restSeconds: 15,
      parts: [Part(reps: 10, seconds: 40)],
    ),
  ),
  _entry('Water', 20),
  _entry('Walk', 30),
];

void main() {
  late AppDatabase db;
  late FakeAlertDevice device;
  late FakeAccount account;
  late FakeLinuxDesktop window;
  late DateTime now;

  /// Opens the app at 8:00 of a Tuesday, with the routine playing.
  Future<void> open(WidgetTester tester) async {
    setView(tester);
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    device = FakeAlertDevice();
    account = FakeAccount();
    window = FakeLinuxDesktop();
    now = DateTime(2026, 12, 22, 8);
    await tester.runAsync(() async {
      for (final entry in _entries) {
        await TaskRepository(db).save(entry.task);
      }
      final routines = RoutineRepository(db, now: () => DateTime(2026, 12, 21));
      await routines.save(Routine(id: 'r', name: 'Week', entries: _entries));
      await routines.play('r');
    });
    await tester.pumpWidget(
      signedInApp(
        db,
        now: () => now,
        account: account,
        alerts: device,
        window: window,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Moves the clock to 8:[minute] and lets the app look at it.
  Future<void> at(WidgetTester tester, int minute) async {
    now = DateTime(2026, 12, 22, 8, minute);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, AlertAnswer answer) async {
    device.answer(answer);
    await tester.pumpAndSettle();
  }

  Future<void> goTo(WidgetTester tester, String section) =>
      tapOn(tester, find.byKey(ValueKey('go to $section')));

  /// Whether Today is the section on screen, with nothing over it.
  void expectToday() => expect(find.text('Week is playing'), findsOneWidget);

  List<String> notified() => [for (final c in device.notified) c.title];

  testWidgets('starting a supervised task opens its supervision, where alerts '
      'only notify', (tester) async {
    await open(tester);
    await at(tester, 10);
    expect(device.covered.single.title, 'Ladder');
    expect(device.fronts, 0);
    await answer(tester, AlertAnswer.start);
    expect(find.byType(SupervisionScreen), findsOneWidget);
    // The window may be hidden.
    expect(device.fronts, 1);

    await at(tester, 20);
    expect(notified(), ['Water']);
    expect(device.covered, hasLength(1));

    await tapOn(tester, find.text('Leave'));
    await tapOn(tester, find.text('Leave').last);
    expect(find.byType(SupervisionScreen), findsNothing);
    await at(tester, 30);
    expect(device.covered.last.title, 'Walk');
    await closeApp(tester);
  });

  testWidgets('a supervision opened by hand also only notifies', (
    tester,
  ) async {
    await open(tester);
    await tapOn(tester, find.text('Start'));
    expect(find.byType(SupervisionScreen), findsOneWidget);
    await at(tester, 20);
    expect(notified(), ['Ladder', 'Water']);
    expect(device.covered, isEmpty);
    await closeApp(tester);
  });

  testWidgets('once a supervision finished, alerts cover its results', (
    tester,
  ) async {
    await open(tester);
    await finishSupervision(tester, _entries.first.task);
    await at(tester, 10);
    expect(device.covered.single.title, 'Ladder');
    await answer(tester, AlertAnswer.start);
    expect(find.byType(SupervisionScreen), findsOneWidget);
    expect(find.text('Close'), findsNothing);
    // The new one runs.
    await at(tester, 20);
    expect(notified(), ['Water']);
    await closeApp(tester);
  });

  testWidgets('a supervision that starts while the one before goes away still '
      'only notifies', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Start'));
    await tapOn(tester, find.text('Leave'));
    await tester.tap(find.text('Leave').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SupervisionScreen), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.byType(SupervisionScreen), findsOneWidget);
    await at(tester, 20);
    expect(notified(), ['Ladder', 'Water']);
    expect(device.covered, isEmpty);
    await closeApp(tester);
  });

  group('closing the window', () {
    Finder question() => find.text(textsIn('en').leaveSupervision);

    Future<void> close(WidgetTester tester) async {
      window.closeQuestions.add(null);
      await tester.pumpAndSettle();
    }

    testWidgets('during a supervision asks before hiding', (tester) async {
      await open(tester);
      expect(window.asks, isNot(contains(true)));
      await tapOn(tester, find.text('Start'));
      expect(window.asks.last, isTrue);
      await close(tester);
      expect(question(), findsOneWidget);
      // Closing it again is the same question.
      await close(tester);
      expect(question(), findsOneWidget);

      await tapOn(tester, find.text('Stay'));
      expect(find.byType(SupervisionScreen), findsOneWidget);
      expect(window.asked, isEmpty);

      await close(tester);
      await tapOn(tester, find.text('Leave').last);
      expect(find.byType(SupervisionScreen), findsNothing);
      expect(window.asked, ['hideWindow']);
      expect(window.asks.last, isFalse);
      await closeApp(tester);
    });

    testWidgets('after staying, leaving does not hide', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Start'));
      await close(tester);
      await tapOn(tester, find.text('Stay'));
      await tapOn(tester, find.text('Leave'));
      await tapOn(tester, find.text('Leave').last);
      expect(find.byType(SupervisionScreen), findsNothing);
      expect(window.asked, isEmpty);
      await closeApp(tester);
    });

    testWidgets('with the question already there, leaving hides too', (
      tester,
    ) async {
      await open(tester);
      await tapOn(tester, find.text('Start'));
      await tapOn(tester, find.text('Leave'));
      await close(tester);
      expect(question(), findsOneWidget);
      await tapOn(tester, find.text('Leave').last);
      expect(window.asked, ['hideWindow']);
      await closeApp(tester);
    });

    testWidgets('with the results of one hides at once', (tester) async {
      await open(tester);
      await finishSupervision(tester, _entries.first.task);
      expect(window.asks.last, isFalse);
      // It was closed as the supervision finished.
      await close(tester);
      expect(window.asked, ['hideWindow']);
      expect(find.byType(SupervisionScreen), findsOneWidget);
      await closeApp(tester);
    });
  });

  testWidgets('an opening that fails shows the window', (tester) async {
    setView(tester);
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    account = FakeAccount();
    window = FakeLinuxDesktop();
    await tester.pumpWidget(signedInApp(db, account: account, window: window));
    await tester.pumpAndSettle();
    expect(window.asked, isEmpty);
    await closeApp(tester);

    account = FakeAccount()..openingFailure = StateError('no file');
    await tester.pumpWidget(signedInApp(db, account: account, window: window));
    await tester.pumpAndSettle();
    expect(find.byType(OpeningFailedScreen), findsOneWidget);
    expect(window.asked, ['showWindow']);
    await closeApp(tester);
  });

  testWidgets('starting a simple task closes a finished supervision', (
    tester,
  ) async {
    await open(tester);
    await at(tester, 10);
    await answer(tester, AlertAnswer.skip);
    await finishSupervision(tester, _entries.first.task);
    await at(tester, 20);
    await answer(tester, AlertAnswer.start);
    expect(find.byType(SupervisionScreen), findsNothing);
    expectToday();
    await closeApp(tester);
  });

  testWidgets('starting a simple task opens Today', (tester) async {
    await open(tester);
    await goTo(tester, 'library');
    await tapOn(tester, find.text('Walk'));
    expect(find.byType(TaskScreen), findsOneWidget);
    await at(tester, 20);
    await answer(tester, AlertAnswer.skip);
    // Skipping leaves the person where they were.
    expect(find.byType(TaskScreen), findsOneWidget);

    await at(tester, 30);
    await answer(tester, AlertAnswer.start);
    expect(find.byType(TaskScreen), findsNothing);
    expectToday();
    // Nothing to do there: the person goes on with the task.
    expect(device.fronts, 0);
    await closeApp(tester);
  });

  testWidgets('touching a notification opens Today', (tester) async {
    await open(tester);
    await goTo(tester, 'settings');
    device.touches.add('any');
    await tester.pumpAndSettle();
    expectToday();
    await closeApp(tester);
  });

  testWidgets('signing out ends the alerts', (tester) async {
    await open(tester);
    await at(tester, 10);
    account.state.value = const SignedOut();
    await tester.pumpAndSettle();
    expect(device.closed, 1);
    expect(device.covering, isFalse);
    await at(tester, 30);
    expect(device.covered, hasLength(1));
    expect(device.notified, isEmpty);
    expect(device.touches.hasListener, isFalse);
    await closeApp(tester);
  });
}
