import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/bank_screen.dart';
import 'package:el_patron/screens/routine_alerts_screen.dart';
import 'package:el_patron/screens/routine_screen.dart';
import 'package:el_patron/screens/sign_in_screen.dart';
import 'package:el_patron/screens/supervision_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../components/harness.dart';
import 'signed_in_app.dart';

/// The app's words are in none of these names.
const _ladder = Task(
  id: 'ladder',
  name: 'Lagartijas',
  type: TaskType.exercise,
  closing: Closing.optionalNote,
  usualSchedule: Schedule(
    weekdays: {1, 2, 3, 4, 5},
    frequency: ExactTimes([ClockTime(17, 30)]),
  ),
  supervision: Supervision(
    restSeconds: 15,
    parts: [Part(reps: 10, seconds: 40), Part(reps: 12, seconds: 48)],
  ),
);

const _office = Task(
  id: 'office',
  name: 'Oficina',
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: Schedule(
    weekdays: {1, 2, 3, 4, 5},
    frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
  ),
);

const _water = Task(
  id: 'water',
  name: 'Agua',
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: Schedule(weekdays: {}, frequency: Every(60)),
);

const _week = Routine(
  id: 'week',
  name: 'Semana',
  entries: [
    RoutineEntry(id: 'e-office', task: _office),
    RoutineEntry(id: 'e-water', task: _water, blockEntryId: 'e-office'),
    RoutineEntry(id: 'e-ladder', task: _ladder),
  ],
);

/// The smallest phone with large text, a usual one and a wide window.
const _windows = [
  (Size(320, 568), 2.0),
  (Size(390, 844), 1.0),
  (Size(1280, 800), 1.0),
];

void main() {
  setUpAll(loadStyleFonts);

  for (final (size, textScale, locale) in inEveryLanguage(_windows)) {
    for (final style in PatronStyle.values) {
      testWidgets('every screen fits ${size.width} px and $textScale text in '
          '$locale with ${style.name}', (tester) async {
        setView(tester, size: size, textScale: textScale);
        tester.platformDispatcher.localesTestValue = [locale];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final semantics = tester.ensureSemantics();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        // A Tuesday.
        DateTime now() => DateTime(2026, 12, 15, 11, 5);
        await tester.runAsync(() async {
          final tasks = TaskRepository(db);
          for (final entry in _week.entries) {
            await tasks.save(entry.task);
          }
          final routines = RoutineRepository(db, now: now);
          await routines.save(_week);
          await routines.play(_week.id);
          final settings = SettingsRepository(db);
          await settings.setStyle(style);
          await settings.setOnboardingSeen();
        });
        final t = textsIn('$locale');
        final names = [_week.name, for (final e in _week.entries) e.task.name];
        final account = FakeAccount(state: const SignedOut());

        /// Checks the screen that [shown] is part of.
        Future<void> expectScreen(Finder shown) async {
          expect(shown, findsWidgets);
          await expectFits(tester, names: names);
        }

        Future<void> goTo(String section) async {
          await tapOn(tester, find.byKey(ValueKey('go to $section')));
          // The bars write their names in the font of the body.
          for (final name in [t.today, t.routines, t.library, t.settings]) {
            expectWholeWords(
              tester,
              find.descendant(
                of: find.byWidgetPredicate((widget) {
                  final key = widget.key;
                  return key is ValueKey<String> &&
                      key.value.startsWith('go to ');
                }),
                matching: find.text(name, findRichText: true),
              ),
            );
          }
        }

        await tester.pumpWidget(signedInApp(db, now: now, account: account));
        await tester.pumpAndSettle();
        await expectScreen(find.byType(SignInScreen));

        account.state.value = const SignedIn(ana);
        await tester.pumpAndSettle();
        await goTo('today');
        await expectScreen(find.text(_office.name));

        await tapOn(tester, find.text(t.start));
        await expectScreen(find.byType(SupervisionScreen));
        await tapOn(tester, find.text(t.leave));
        await tapOn(tester, find.text(t.leave).last);

        await goTo('routines');
        await expectScreen(find.text(_week.name));
        await tapOn(tester, find.text(_week.name));
        await expectScreen(find.byType(RoutineScreen));
        await tapOn(tester, find.text(t.alerts));
        await expectScreen(find.byType(RoutineAlertsScreen));
        await tapOn(tester, find.text(t.back));
        await tapOn(tester, find.text(t.back));

        await goTo('library');
        // Its title has the longest word of the app.
        await expectScreen(find.text(t.library));
        // The list builds only what is near the window, and large text pushes
        // the task and the band apart.
        Future<void> scrollTo(Finder finder, double step) async {
          await tester.scrollUntilVisible(
            finder,
            step,
            scrollable: find.byType(Scrollable).first,
          );
        }

        await scrollTo(find.text(_office.name), 200);
        await tapOn(tester, find.text(_office.name));
        await expectScreen(find.text(t.cancel));
        await tapOn(tester, find.text(t.cancel));

        await scrollTo(find.text(t.taskBank), -200);
        await tapOn(tester, find.text(t.taskBank));
        await expectScreen(find.byType(BankScreen));
        await tapOn(tester, find.text(t.back));

        await goTo('settings');
        await expectScreen(find.text(t.appearance));

        await closeApp(tester);
        semantics.dispose();
      });
    }
  }
}
