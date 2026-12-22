import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/alerts/alert_options.dart';
import 'package:el_patron/alerts/android_alerts.dart';
import 'package:el_patron/components/alerts_section.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/supervision_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../alerts/fake_android.dart';
import '../components/harness.dart';
import 'signed_in_app.dart';

RoutineEntry _entry(String name, {Supervision? supervision}) => RoutineEntry(
  id: 'e-$name',
  task: Task(
    id: name,
    name: name,
    type: TaskType.exercise,
    closing: Closing.optionalNote,
    supervision: supervision,
    usualSchedule: const Schedule(
      weekdays: {2},
      frequency: ExactTimes([ClockTime(8, 10)]),
    ),
  ),
);

final _entries = [
  _entry(
    'Ladder',
    supervision: const Supervision(
      restSeconds: 15,
      parts: [Part(reps: 10, seconds: 40)],
    ),
  ),
  _entry('Water'),
];

void main() {
  late AppDatabase db;
  late FakeAndroid android;
  late FakeAccount account;

  /// Opens the app at 8:00 of a Tuesday, with the routine playing.
  Future<void> open(WidgetTester tester) async {
    setView(tester);
    android = FakeAndroid(tester.binding);
    addTearDown(() => android.close());
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    account = FakeAccount();
    await tester.runAsync(() async {
      for (final entry in _entries) {
        await TaskRepository(db).save(entry.task);
      }
      final routines = RoutineRepository(db, now: () => DateTime(2026, 12, 21));
      await routines.save(Routine(id: 'r', name: 'Week', entries: _entries));
      await routines.play('r');
    });
    final alerts = AndroidAlerts();
    await tester.pumpWidget(
      signedInApp(
        db,
        now: () => DateTime(2026, 12, 22, 8),
        account: account,
        androidAlerts: alerts,
        alertOptions: AlertOptions(
          trial: alerts.trial,
          systemWaits: true,
          permissions: alerts,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> goTo(WidgetTester tester, String section) =>
      tapOn(tester, find.byKey(ValueKey('go to $section')));

  Future<void> touch(WidgetTester tester, String entry) async {
    android.open(entry);
    await tester.pumpAndSettle();
  }

  void expectToday() => expect(find.text('Week is playing'), findsOneWidget);

  testWidgets('gives Android the alerts, and has their settings and notices', (
    tester,
  ) async {
    await open(tester);
    expect(android.lists.last, isNotEmpty);
    expect(find.text(textsIn('en').alertsCanFail), findsNothing);
    android.missing = ['overlay'];
    await goTo(tester, 'settings');
    expect(find.byType(AlertsSection), findsOneWidget);
    expect(find.text(textsIn('en').permissionOverlay), findsOneWidget);
    await goTo(tester, 'today');
    expect(find.text(textsIn('en').alertsCanFail), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('starting a supervised task opens its supervision, once', (
    tester,
  ) async {
    await open(tester);
    await goTo(tester, 'settings');
    await touch(tester, 'e-Ladder');
    expect(find.byType(SupervisionScreen), findsOneWidget);
    // One that is open is left alone.
    await touch(tester, 'e-Ladder');
    await touch(tester, '');
    expect(find.byType(SupervisionScreen), findsOneWidget);
    await closeApp(tester);
  });

  for (final entry in ['', 'e-Water', 'e-gone']) {
    testWidgets('"$entry" opens Today', (tester) async {
      await open(tester);
      await goTo(tester, 'settings');
      await touch(tester, entry);
      expect(find.byType(SupervisionScreen), findsNothing);
      expectToday();
      await closeApp(tester);
    });
  }

  testWidgets('a finished supervision gives way to the next one', (
    tester,
  ) async {
    await open(tester);
    await finishSupervision(tester, _entries.first.task);
    await touch(tester, 'e-Ladder');
    expect(find.byType(SupervisionScreen), findsOneWidget);
    expect(find.text(textsIn('en').close), findsNothing);
    // The new one runs: the end of the old one does not change that.
    await touch(tester, '');
    expect(find.byType(SupervisionScreen), findsOneWidget);
    await closeApp(tester);
  });

  for (final entry in ['', 'e-Water']) {
    testWidgets('"$entry" closes a finished supervision', (tester) async {
      await open(tester);
      await finishSupervision(tester, _entries.first.task);
      await touch(tester, entry);
      expect(find.byType(SupervisionScreen), findsNothing);
      expectToday();
      await closeApp(tester);
    });
  }

  testWidgets('signing out takes a trial that waits too', (tester) async {
    await open(tester);
    await goTo(tester, 'settings');
    await tapOn(tester, find.text(textsIn('en').tryAlert));
    expect(android.calls.last.method, 'tryIn');
    account.state.value = const SignedOut();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    expect(android.calls.last.method, 'clearAll');
    await closeApp(tester);
  });

  for (final (state, cleared) in [
    (const SignedOut(), 1),
    (const SignedIn(ana), 0),
    (const SessionExpired('ana@example.com'), 0),
  ]) {
    testWidgets(
      'opening as ${state.runtimeType} takes away $cleared times what '
      'a sign-out cut short left',
      (tester) async {
        setView(tester);
        android = FakeAndroid(tester.binding);
        addTearDown(() => android.close());
        db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await tester.pumpWidget(
          signedInApp(
            db,
            account: FakeAccount(state: state),
            androidAlerts: AndroidAlerts(),
          ),
        );
        await tester.pumpAndSettle();
        expect(android.cleared, cleared);
        await closeApp(tester);
      },
    );
  }

  testWidgets('signing out takes the alerts away', (tester) async {
    await open(tester);
    expect(android.cleared, 0);
    account.state.value = const SignedOut();
    await tester.pumpAndSettle();
    expect(android.cleared, 1);
    await tester.pump(const Duration(minutes: 5));
    expect(android.calls.last.method, 'clearAll');
    await closeApp(tester);
  });
}
