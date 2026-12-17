import 'package:drift/native.dart';
import 'package:el_patron/components/plan_row.dart';
import 'package:el_patron/components/problem_notice.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/activation.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/routine_screen.dart';
import 'package:el_patron/screens/supervision_screen.dart';
import 'package:el_patron/screens/today_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../components/harness.dart';

const phone = Size(390, 844);
const desktop = Size(1200, 800);
const workdays = {1, 2, 3, 4, 5};

Task task(String id, String name, Schedule? usual, {Goal? goal}) => Task(
  id: id,
  name: name,
  type: TaskType.other,
  closing: Closing.optionalNote,
  goal: goal,
  usualSchedule: usual,
);

Schedule exactly(List<ClockTime> times, {Set<int> on = workdays}) =>
    Schedule(weekdays: on, frequency: ExactTimes(times));

const hourly = Schedule(weekdays: {}, frequency: Every(60));
final work = task(
  'work',
  'Work',
  const Schedule(
    weekdays: workdays,
    frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
  ),
);
final pushUps = task('push-ups', '10 push-ups', hourly);
final gym = task(
  'gym',
  'Gym',
  exactly(const [ClockTime(6, 30)]),
  goal: const Minutes(45),
);
final english = task('english', 'English', exactly(const [ClockTime(17, 30)]));
final beach = task(
  'beach',
  'Beach',
  exactly(const [ClockTime(10, 0)], on: {1, 2, 3, 4, 5, 6, 7}),
);

final week = Routine(
  id: 'week',
  name: 'Work week',
  entries: [
    RoutineEntry(id: 'e-english', task: english),
    RoutineEntry(id: 'e-work', task: work),
    RoutineEntry(id: 'e-gym', task: gym),
    RoutineEntry(id: 'e-push-ups', task: pushUps, blockEntryId: 'e-work'),
  ],
);
final trip = Routine(
  id: 'trip',
  name: 'Vacation',
  entries: [RoutineEntry(id: 'e-beach', task: beach)],
);

/// Cannot read what plays.
class UnreadableRoutines extends RoutineRepository {
  UnreadableRoutines(super.db);

  @override
  Stream<List<Activation>> watchActivations() =>
      Stream.error(Exception('unreadable'));
}

void main() {
  setUpAll(loadTitleFont);

  late AppDatabase db;
  late TaskRepository tasks;
  late RoutineRepository routines;
  late DateTime now;
  late int clockReads;
  late int choices;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tasks = TaskRepository(db);
    // Tuesday.
    now = DateTime(2026, 12, 15, 11, 5);
    routines = RoutineRepository(db, now: () => now);
    clockReads = 0;
    choices = 0;
  });
  tearDown(() => db.close());

  void testToday(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    String? playing = 'week',
    DateTime? at,
    List<Routine>? saved,
    Size size = phone,
    double textScale = 1,
    Locale locale = const Locale('en'),
    RoutineRepository Function()? repository,
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    final opened = at ?? now;
    now = DateTime(2026, 12);
    await tester.runAsync(() async {
      for (final routine in saved ?? [week, trip]) {
        for (final entry in routine.entries) {
          await tasks.save(entry.task);
        }
        await routines.save(routine);
      }
      if (playing != null) await routines.play(playing);
    });
    now = opened;
    await tester.pumpWidget(
      testApp(
        locale: locale,
        home: TodayScreen(
          tasks: tasks,
          routines: repository?.call() ?? routines,
          now: () {
            clockReads++;
            return now;
          },
          onChooseRoutine: () => choices++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await body(tester);
    // Closing the streams of the database takes one more frame.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  /// Changes the data behind the app's back.
  Future<void> behind(
    WidgetTester tester,
    Future<void> Function() change,
  ) async {
    await tester.runAsync(change);
    await tester.pumpAndSettle();
  }

  /// Lets time pass, on the clock and for the timers.
  Future<void> wait(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
    await tester.pumpAndSettle();
  }

  Finder row(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(PlanRow));
  Finder inRow(String name, String text) =>
      find.descendant(of: row(name), matching: find.text(text));
  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testToday("shows today's tasks in order and marks the next one", (
    tester,
  ) async {
    expect(find.text('10 push-ups at 12:00'), findsOneWidget);
    expect(find.text('Work week is playing'), findsOneWidget);
    expect(find.text('Tuesday, December 15'), findsOneWidget);

    expect(top(tester, 'Gym'), lessThan(top(tester, 'Work')));
    expect(top(tester, 'Work'), lessThan(top(tester, '10 push-ups')));
    expect(top(tester, '10 push-ups'), lessThan(top(tester, 'English')));
    expect(find.text('08:00 to 16:00'), findsOneWidget);

    expect(find.byType(PlanRow), findsNWidgets(3));
    expect(inRow('Gym', '06:30'), findsOneWidget);
    expect(inRow('Gym', '45 minutes'), findsOneWidget);
    expect(inRow('10 push-ups', '12:00'), findsOneWidget);
    expect(inRow('10 push-ups', 'Every hour, 08:00 to 16:00'), findsOneWidget);
    expect(inRow('English', '17:30'), findsOneWidget);

    expect(find.text('Next'), findsOneWidget);
    expect(inRow('10 push-ups', 'Next'), findsOneWidget);
    expect(find.text('Passed'), findsOneWidget);
    expect(inRow('Gym', 'Passed'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
  });

  for (final (locale, detail) in const [
    (Locale('en'), '2 parts, 6 min 30 s'),
    (Locale('es'), '2 partes, 6 min 30 s'),
  ]) {
    testToday(
      'a supervised task says its parts and its time in $locale',
      locale: locale,
      saved: [
        Routine(
          id: 'week',
          name: 'Work week',
          entries: [
            RoutineEntry(
              id: 'e-gym',
              task: gym.copyWith(
                clearGoal: true,
                supervision: const Supervision(
                  totalSeconds: 390,
                  parts: [
                    Part(name: 'Squats'),
                    Part(reps: 4),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
      (tester) async {
        expect(inRow('Gym', detail), findsOneWidget);
      },
    );
  }

  const squats = Supervision(parts: [Part(name: 'Squats', seconds: 45)]);
  testToday(
    'a supervised task starts from its row, also when it has passed',
    saved: [
      week.copyWith(
        entries: [
          RoutineEntry(
            id: 'e-gym',
            task: gym.copyWith(clearGoal: true, supervision: squats),
          ),
          RoutineEntry(
            id: 'e-work',
            task: work.copyWith(supervision: squats),
          ),
          RoutineEntry(id: 'e-english', task: english),
        ],
      ),
    ],
    (tester) async {
      final semantics = tester.ensureSemantics();
      expect(inRow('Gym', 'Passed'), findsOneWidget);
      // Neither the block nor the simple task has one.
      expect(find.text('Start'), findsOneWidget);
      expect(inRow('Gym', 'Start'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Start')),
        isSemantics(label: 'Start Gym', hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.text('Gym')),
        isSemantics(label: '06:30\nGym\n1 part, 45 s\nPassed'),
      );
      await tapOn(tester, find.text('Start'));
      expect(find.byType(SupervisionScreen), findsOneWidget);
      expect(find.text('Next: Squats'), findsOneWidget);
      semantics.dispose();
    },
  );

  for (final playing in ['week', null]) {
    testToday(
      'in Spanish the day has a capital, as it stands alone: $playing plays',
      playing: playing,
      locale: const Locale('es'),
      (tester) async {
        expect(find.textContaining('Martes 15 de diciembre'), findsOneWidget);
      },
    );
  }

  testToday('a screen reader hears all about a task at once', (tester) async {
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.text('10 push-ups')),
      isSemantics(
        label: '12:00\n10 push-ups\nEvery hour, 08:00 to 16:00\nNext',
      ),
    );
    semantics.dispose();
  });

  testToday(
    'a block that starts next is marked too',
    at: DateTime(2026, 12, 15, 7),
    (tester) async {
      // Its first task is due at the same time, and is what has to be done.
      expect(find.text('10 push-ups at 08:00'), findsOneWidget);
      expect(find.text('Next'), findsNWidgets(2));
    },
  );

  testToday('without an active routine, offers to choose one', playing: null, (
    tester,
  ) async {
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('No routine is playing'), findsOneWidget);
    expect(find.text('Gym'), findsNothing);
    await tapOn(tester, find.text('Choose a routine'));
    expect(choices, 1);
  });

  testToday('play switches the routine and the list', (tester) async {
    await behind(tester, () => routines.play('trip'));
    expect(find.text('Vacation is playing'), findsOneWidget);
    expect(find.text('Beach'), findsOneWidget);
    expect(find.text('Gym'), findsNothing);
    await tapOn(tester, find.text('Switch'));
    expect(choices, 1);
  });

  testToday('pause empties it', (tester) async {
    await behind(tester, () => routines.pause());
    expect(find.byType(PlanRow), findsNothing);
    expect(find.text('No routine is playing'), findsOneWidget);
    expect(find.text('Choose a routine'), findsOneWidget);
  });

  testToday('play until a date shows when it ends and which one returns', (
    tester,
  ) async {
    await behind(
      tester,
      () => routines.play('trip', until: DateTime(2026, 12, 18)),
    );
    expect(
      find.text('Vacation is playing until Friday, December 18'),
      findsOneWidget,
    );
    expect(find.textContaining('Then Work week returns.'), findsOneWidget);

    // Then it does return, at midnight and by itself.
    now = DateTime(2026, 12, 18, 23, 59, 30);
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(
      find.text('Vacation is playing until Friday, December 18'),
      findsOneWidget,
    );
    await wait(tester, const Duration(seconds: 30));
    expect(find.text('Work week is playing'), findsOneWidget);
  });

  testToday('says that no routine returns', playing: null, (tester) async {
    await behind(
      tester,
      () => routines.play('trip', until: DateTime(2027, 1, 1)),
    );
    expect(
      find.text('Vacation is playing until Friday, January 1, 2027'),
      findsOneWidget,
    );
    expect(find.textContaining('Then no routine plays.'), findsOneWidget);
  });

  testToday('changes to the next day at midnight without reopening the app', (
    tester,
  ) async {
    expect(inRow('Gym', 'Passed'), findsOneWidget);
    await wait(tester, const Duration(hours: 12, minutes: 54, seconds: 59));
    expect(find.text('Tuesday, December 15'), findsOneWidget);
    await wait(tester, const Duration(seconds: 1));
    expect(find.text('Wednesday, December 16'), findsOneWidget);
    expect(find.text('Gym at 06:30'), findsOneWidget);
    expect(inRow('Gym', 'Next'), findsOneWidget);
    expect(find.text('Passed'), findsNothing);
  });

  testToday('the next alert moves on when its time passes', (tester) async {
    await wait(tester, const Duration(minutes: 54, seconds: 59));
    expect(inRow('10 push-ups', '12:00'), findsOneWidget);
    await wait(tester, const Duration(seconds: 1));
    expect(inRow('10 push-ups', '13:00'), findsOneWidget);
    expect(find.text('10 push-ups at 13:00'), findsOneWidget);

    await wait(tester, const Duration(hours: 4));
    expect(inRow('10 push-ups', 'Passed'), findsOneWidget);
    expect(find.text('English at 17:30'), findsOneWidget);
    expect(inRow('English', 'Next'), findsOneWidget);
  });

  testToday('says so when no alert is left', at: DateTime(2026, 12, 15, 18), (
    tester,
  ) async {
    expect(find.text('Nothing left today'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(find.text('Passed'), findsNWidgets(4));
  });

  testToday('says so on a day without tasks', at: DateTime(2026, 12, 19, 9), (
    tester,
  ) async {
    expect(find.text('Nothing today'), findsOneWidget);
    expect(find.text('Saturday, December 19'), findsOneWidget);
    expect(find.byType(PlanRow), findsNothing);
    await tapOn(tester, find.text('Open Work week'));
    expect(find.byType(RoutineScreen), findsOneWidget);
  });

  testToday(
    'says that some tasks will not alert, and opens the routine',
    saved: [
      week.copyWith(
        entries: [
          ...week.entries,
          RoutineEntry(id: 'e-lost', task: task('lost', 'Lost', null)),
        ],
      ),
    ],
    (tester) async {
      expect(find.byType(ProblemNotice), findsOneWidget);
      expect(find.textContaining('1 task will not alert'), findsOneWidget);
      await tapOn(tester, find.text('Open Work week'));
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect(find.textContaining('It will not alert'), findsOneWidget);
    },
  );

  testToday('corrects itself when the app comes back', (tester) async {
    // Asleep, time passes and the timers do not.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime(2026, 12, 16, 7);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Wednesday, December 16'), findsOneWidget);
    expect(inRow('Gym', 'Passed'), findsOneWidget);
  });

  testToday('corrects itself soon after the clock changes', (tester) async {
    now = DateTime(2026, 12, 15, 6);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Gym at 06:30'), findsOneWidget);
  });

  testToday('does not wake up more than needed', (tester) async {
    clockReads = 0;
    for (var second = 0; second < 600; second++) {
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(clockReads, inInclusiveRange(1, 10));
  });

  testToday(
    'says that the plan could not be read',
    repository: () => UnreadableRoutines(db),
    (tester) async {
      expect(find.byType(ProblemNotice), findsOneWidget);
      expect(
        find.textContaining('Your tasks could not be opened'),
        findsOneWidget,
      );
      expect(find.text('Choose a routine'), findsNothing);
    },
  );

  testWidgets('says that it is loading', (tester) async {
    setView(tester);
    await tester.pumpWidget(
      testApp(
        home: TodayScreen(
          tasks: tasks,
          routines: routines,
          now: () => now,
          onChooseRoutine: () {},
        ),
      ),
    );
    expect(find.text('Opening your day'), findsOneWidget);
    expect(find.text('Choose a routine'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Choose a routine'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  final longName = 'Extraordinarily${'long' * 12} name';
  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 2.0),
    (const Size(900, 412), 2.0),
    (desktop, 1.0),
  ])) {
    final t = textsIn(locale.languageCode);
    testToday(
      'everything is reachable at ${size.width} px and '
      '$textScale text in $locale',
      locale: locale,
      size: size,
      textScale: textScale,
      saved: [
        Routine(
          id: 'week',
          name: longName,
          entries: [
            RoutineEntry(
              id: 'e-work',
              task: work.copyWith(name: longName),
            ),
            RoutineEntry(
              id: 'e-push-ups',
              task: pushUps.copyWith(name: '$longName 2'),
              blockEntryId: 'e-work',
            ),
            RoutineEntry(
              id: 'e-gym',
              task: gym.copyWith(clearGoal: true, supervision: squats),
            ),
            RoutineEntry(id: 'e-lost', task: task('lost', 'Lost', null)),
          ],
        ),
      ],
      (tester) async {
        final semantics = tester.ensureSemantics();
        await behind(
          tester,
          () => routines.play('week', until: DateTime(2026, 12, 18)),
        );
        await expectFits(tester, names: [longName]);
        await tester.ensureVisible(find.text('$longName 2'));
        await tester.pumpAndSettle();
        expect(find.text('$longName 2').hitTestable(), findsOneWidget);

        await tapOn(tester, find.text(t.switchRoutine));
        expect(choices, 1);
        await expectFits(tester, names: [longName]);

        await tapOn(tester, find.text(t.openRoutine(longName)).first);
        expect(find.byType(RoutineScreen), findsOneWidget);
        semantics.dispose();
      },
    );

    testToday(
      'no routine fits ${size.width} px and $textScale text in $locale',
      locale: locale,
      playing: null,
      size: size,
      textScale: textScale,
      (tester) async {
        final semantics = tester.ensureSemantics();
        await expectFits(tester);
        await tapOn(tester, find.text(t.chooseRoutine));
        expect(choices, 1);
        semantics.dispose();
      },
    );
  }
}
