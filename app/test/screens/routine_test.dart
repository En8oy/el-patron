import 'dart:async';

import 'package:drift/native.dart';
import 'package:el_patron/components/problem_notice.dart';
import 'package:el_patron/components/schedule_editor.dart';
import 'package:el_patron/components/task_form.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:el_patron/screens/entry_screen.dart';
import 'package:el_patron/screens/routine_screen.dart';
import 'package:el_patron/screens/routines_screen.dart';
import 'package:el_patron/screens/task_picker_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';

const phone = Size(390, 844);
const desktop = Size(1200, 800);
const workdays = {1, 2, 3, 4, 5};
const workHours = Window(ClockTime(8, 0), ClockTime(16, 0));

const atWork = Schedule(weekdays: workdays, frequency: Block(workHours));
const hourly = Schedule(
  weekdays: workdays,
  frequency: Every(60, window: Window(ClockTime(9, 0), ClockTime(17, 0))),
);
const hourlyInBlock = Schedule(weekdays: {}, frequency: Every(60));
const hourlyAtWork = Schedule(
  weekdays: workdays,
  frequency: Every(60, window: workHours),
);
const mornings = Schedule(
  weekdays: {1, 3, 5},
  frequency: ExactTimes([ClockTime(6, 30)]),
);
const evenings = Schedule(
  weekdays: workdays,
  frequency: ExactTimes([ClockTime(17, 30)]),
);

Task task(String id, String name, {Schedule? usual}) => Task(
  id: id,
  name: name,
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: usual,
);

final work = task('work', 'Work', usual: atWork);
final pushUps = task('push-ups', 'Press-ups', usual: hourly);
final gym = task('gym', 'Gym', usual: mornings);
final english = task('english', 'English');
final library = [work, pushUps, gym, english];

final workEntry = RoutineEntry(id: 'e-work', task: work);
final pushUpsEntry = RoutineEntry(
  id: 'e-push-ups',
  task: pushUps,
  blockEntryId: 'e-work',
  ownSchedule: hourlyInBlock,
);
final gymEntry = RoutineEntry(id: 'e-gym', task: gym);
final englishEntry = RoutineEntry(
  id: 'e-english',
  task: english,
  ownSchedule: evenings,
);
final fullWeek = [englishEntry, workEntry, gymEntry, pushUpsEntry];

const onlyHere = 'Only in this routine';
const everywhere = 'Everywhere it is inherited';
const backToUsual = 'Go back to the usual schedule';
const borrow = "Use Work's days and hours";
const outside = "Some alerts fall outside Work's days or hours.";
const remove = 'Take out of the routine';
const routineGone = 'This routine no longer exists.';
const leaveQuestion = 'Leave without saving?';

/// Takes 60 ms to write, and then fails if [fails].
class SlowRoutines extends RoutineRepository {
  SlowRoutines(super.db, {this.fails = false});

  final bool fails;
  int saves = 0;

  Future<void> _wait() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (fails) throw Exception('disk full');
  }

  @override
  Future<void> update(
    String id,
    Routine Function(Routine latest) change, {
    Future<void> Function()? afterwards,
  }) async {
    saves++;
    await _wait();
    await super.update(id, change, afterwards: afterwards);
  }

  @override
  Future<void> removeEntry(String entryId) async {
    await _wait();
    await super.removeEntry(entryId);
  }
}

/// Reads normally until [fail].
class BrokenRoutines extends RoutineRepository {
  BrokenRoutines(super.db);

  final _open = <StreamController<Routine?>>[];

  void fail() {
    for (final stream in _open) {
      stream.addError(Exception('unreadable'));
    }
  }

  @override
  Stream<Routine?> watch(String id) {
    final stream = StreamController<Routine?>();
    final source = super.watch(id).listen(stream.add);
    stream.onCancel = source.cancel;
    _open.add(stream);
    return stream.stream;
  }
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

  /// Opens the routine 'Work week' with these [entries], or the list of
  /// routines when [entries] is null.
  void testRoutine(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    List<RoutineEntry>? entries = const [],
    List<Task>? saved,
    Size size = phone,
    double textScale = 1,
    Locale locale = const Locale('en'),
    RoutineRepository Function()? repository,
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    await tester.runAsync(() async {
      for (final task in saved ?? library) {
        await tasks.save(task);
      }
      if (entries != null) {
        await routines.save(
          Routine(id: 'week', name: 'Work week', entries: entries),
        );
      }
    });
    final shown = repository?.call() ?? routines;
    await tester.pumpWidget(
      testApp(
        locale: locale,
        home: RoutinesScreen(tasks: tasks, routines: shown, now: DateTime.now),
      ),
    );
    await tester.pumpAndSettle();
    if (entries != null) await tapOn(tester, find.text('Work week'));
    await body(tester);
    // Closing the streams of the database takes one more frame.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  // The database answers in real time, which a widget test does not have.
  Future<List<Routine>> storedRoutines(WidgetTester tester) async =>
      (await tester.runAsync(() => routines.watchAll().first))!;
  Future<List<RoutineEntry>> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => routines.watch('week').first))!.entries;
  Future<RoutineEntry> storedEntry(WidgetTester tester, String taskId) async =>
      (await stored(tester)).singleWhere((e) => e.task.id == taskId);
  Future<Task> storedTask(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => tasks.watchAll().first))!
          .singleWhere((t) => t.id == id);

  /// Changes the data behind the app's back.
  Future<void> behind(
    WidgetTester tester,
    Future<void> Function() change,
  ) async {
    await tester.runAsync(change);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tapOn(tester, find.text(text));
  Finder button(String text) => find.widgetWithText(ShadButton, text);
  Finder choice(String text) => find.widgetWithText(ShadToggle, text);

  Future<void> add(WidgetTester tester, String name) async {
    await tapText(tester, 'Add a task');
    await tapOn(tester, find.text(name).first);
    expect(find.byType(EntryScreen), findsOneWidget);
  }

  group('adding a task', () {
    testRoutine('opens its usual schedule filled in', (tester) async {
      await add(tester, 'Gym');
      final editor = tester.widget<ScheduleEditor>(find.byType(ScheduleEditor));
      expect(editor.value, mornings);
      expect(find.textContaining('The usual schedule'), findsOneWidget);
      expect(await stored(tester), isEmpty);
    });

    testRoutine('saving it unchanged keeps it inherited', (tester) async {
      await add(tester, 'Gym');
      await tapText(tester, 'Save');
      expect(find.text(onlyHere), findsNothing);
      expect(find.byType(RoutineScreen), findsOneWidget);
      final entry = (await stored(tester)).single;
      expect(entry.task, gym);
      expect(entry.inherits, isTrue);
      expect(find.text('Mon, Wed and Fri, at 06:30'), findsOneWidget);
    });

    testRoutine('cancelling adds nothing', (tester) async {
      await add(tester, 'Gym');
      await tapText(tester, 'Cancel');
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect(await stored(tester), isEmpty);
    });

    testRoutine('the same task can be added twice', entries: [gymEntry], (
      tester,
    ) async {
      await add(tester, 'Gym');
      await tapText(tester, 'Save');
      expect([for (final e in await stored(tester)) e.task], [gym, gym]);
    });

    testRoutine('without a usual schedule, one is needed first', (
      tester,
    ) async {
      await add(tester, 'English');
      await tapText(tester, 'Save');
      expect(find.byType(EntryScreen), findsOneWidget);
      expect(find.text(onlyHere), findsNothing);
      expect(find.byType(ProblemNotice), findsOneWidget);
      expect(await stored(tester), isEmpty);

      await tapText(tester, 'Mo');
      await tapText(tester, 'Add a time');
      await tapText(tester, 'Save');
      await tapText(tester, onlyHere);
      expect(
        (await stored(tester)).single.ownSchedule,
        const Schedule(weekdays: {1}, frequency: ExactTimes([ClockTime(9, 0)])),
      );
      expect((await storedTask(tester, 'english')).usualSchedule, isNull);
    });

    testRoutine('a task can be created without leaving the routine', (
      tester,
    ) async {
      await tapText(tester, 'Add a task');
      await tapText(tester, 'New task');
      await type(tester, 'Name', 'Guitar');
      await tapText(tester, 'Add a usual schedule');
      await tapText(tester, 'Save');
      expect(find.byType(TaskForm), findsNothing);
      expect(find.text('Guitar in Work week'), findsOneWidget);
      expect(await stored(tester), isEmpty);

      await tapText(tester, 'Save');
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect((await stored(tester)).single.task.name, 'Guitar');
    });

    testRoutine('the library comes first, then the bank', (tester) async {
      await tapText(tester, 'Add a task');
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Your library'), lessThan(top('Gym')));
      expect(top('Gym'), lessThan(top('Task bank')));
      expect(top('Task bank'), lessThan(top('Leg day')));

      await tapText(tester, 'Leg day');
      await type(tester, 'Name', 'My leg day');
      await tapText(tester, 'Save');
      expect(find.text('My leg day in Work week'), findsOneWidget);
      await tapText(tester, 'Save');
      expect((await stored(tester)).single.task.name, 'My leg day');
    }, saved: [gym]);

    testRoutine('leaving the form of a bank task goes back to the choice', (
      tester,
    ) async {
      await tapText(tester, 'Add a task');
      expect(find.textContaining('library is empty'), findsOneWidget);
      await tapText(tester, 'Leg day');
      await tapText(tester, 'Cancel');
      expect(find.byType(TaskPickerScreen), findsOneWidget);
      expect(await tester.runAsync(() => tasks.watchAll().first), isEmpty);
    }, saved: []);
  });

  group('changing an inherited schedule', () {
    testRoutine('$onlyHere stores an own schedule', entries: [gymEntry], (
      tester,
    ) async {
      await tapText(tester, 'Gym');
      await tapText(tester, 'Tu');
      await tapText(tester, 'Save');
      await tapText(tester, onlyHere);
      final entry = (await stored(tester)).single;
      expect(entry.ownSchedule!.weekdays, {1, 2, 3, 5});
      expect(entry.task.usualSchedule, mornings);
    });

    testRoutine('$everywhere changes the usual one', entries: [gymEntry], (
      tester,
    ) async {
      await behind(
        tester,
        () => routines.save(
          Routine(
            id: 'other',
            name: 'Vacation',
            entries: [RoutineEntry(id: 'o-gym', task: gym)],
          ),
        ),
      );
      await tapText(tester, 'Gym');
      await tapText(tester, 'Tu');
      await tapText(tester, 'Save');
      await tapText(tester, everywhere);
      expect(find.byType(RoutineScreen), findsOneWidget);
      for (final routine in await storedRoutines(tester)) {
        expect(routine.entries.single.inherits, isTrue);
        expect(routine.entries.single.baseSchedule!.weekdays, {1, 2, 3, 5});
      }
    });

    testRoutine('can be thought over', entries: [gymEntry], (tester) async {
      await tapText(tester, 'Gym');
      await tapText(tester, 'Tu');
      await tapText(tester, 'Save');
      await tapText(tester, 'Keep editing');
      expect(find.byType(EntryScreen), findsOneWidget);
      expect(await stored(tester), [gymEntry]);

      // Back to how it was: there is nothing to ask.
      await tapText(tester, 'Tu');
      await tapText(tester, 'Save');
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect(await stored(tester), [gymEntry]);
    });
  });

  testRoutine(
    'an own schedule is updated without asking',
    entries: [englishEntry],
    (tester) async {
      await tapText(tester, 'English');
      expect(find.textContaining('Only in this routine'), findsOneWidget);
      expect(find.text(backToUsual), findsNothing);
      await tapText(tester, 'Sa');
      await tapText(tester, 'Save');
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect((await stored(tester)).single.ownSchedule!.weekdays, {
        ...workdays,
        6,
      });
    },
  );

  testRoutine(
    'an entry with its own schedule can go back to the usual one',
    entries: [RoutineEntry(id: 'e-gym', task: gym, ownSchedule: evenings)],
    (tester) async {
      await tapText(tester, 'Gym');
      await tapText(tester, backToUsual);
      expect(find.textContaining('The usual schedule'), findsOneWidget);
      await tapText(tester, 'Save');
      expect(await stored(tester), [gymEntry]);
    },
  );

  group('blocks', () {
    testRoutine('push-ups can be placed inside Work', entries: [workEntry], (
      tester,
    ) async {
      await add(tester, 'Press-ups');
      await tapOn(tester, choice('Work, 08:00 to 16:00'));
      await tapText(tester, borrow);
      expect(find.text(borrow), findsNothing);
      expect(find.text('9 alerts a day'), findsOneWidget);

      await tapText(tester, 'Save');
      // A schedule that borrows cannot be the usual one.
      expect(find.textContaining('days or hours from Work'), findsOneWidget);
      expect(find.text(everywhere), findsNothing);
      await tapText(tester, onlyHere);
      final entry = await storedEntry(tester, 'push-ups');
      expect(entry.blockEntryId, 'e-work');
      expect(entry.ownSchedule, hourlyInBlock);
      expect(
        find.text('Mon to Fri, every hour, 08:00 to 16:00'),
        findsOneWidget,
      );
    });

    testRoutine(
      'alerts outside the hours of the block are pointed out, not refused',
      entries: [workEntry],
      (tester) async {
        await add(tester, 'Press-ups');
        expect(find.text(outside), findsNothing);
        await tapOn(tester, choice('Work, 08:00 to 16:00'));
        expect(find.text(outside), findsOneWidget);
        await tapText(tester, borrow);
        expect(find.text(outside), findsNothing);
        await tapText(tester, backToUsual);
        expect(find.text(outside), findsOneWidget);
        expect(find.byType(ProblemNotice), findsNothing);

        await tapText(tester, 'Save');
        expect(find.byType(RoutineScreen), findsOneWidget);
        expect((await storedEntry(tester, 'push-ups')).inherits, isTrue);
        final plan = planFor(
          (await storedRoutines(tester)).single,
          DateTime(2026, 12, 15),
        );
        expect(plan.last.at, DateTime(2026, 12, 15, 17));
      },
    );

    for (final (what, schedule, pointedOut) in [
      (
        'a day that the block does not have',
        const Schedule(
          weekdays: {5, 6},
          frequency: ExactTimes([ClockTime(12, 0)]),
        ),
        true,
      ),
      (
        'a time before the block',
        const Schedule(
          weekdays: {},
          frequency: ExactTimes([ClockTime(7, 59), ClockTime(12, 0)]),
        ),
        true,
      ),
      (
        'alerts from its start to its end',
        const Schedule(
          weekdays: {1, 5},
          frequency: ExactTimes([ClockTime(8, 0), ClockTime(16, 0)]),
        ),
        false,
      ),
      (
        'a window that ends later, but no alert outside',
        const Schedule(
          weekdays: workdays,
          frequency: Every(
            60,
            window: Window(ClockTime(9, 0), ClockTime(16, 30)),
          ),
        ),
        false,
      ),
    ]) {
      testRoutine(
        '$what ${pointedOut ? 'is' : 'are not'} pointed out',
        entries: [
          workEntry,
          RoutineEntry(
            id: 'e-gym',
            task: gym,
            blockEntryId: 'e-work',
            ownSchedule: schedule,
          ),
        ],
        (tester) async {
          await tapText(tester, 'Gym');
          expect(
            find.text(outside),
            pointedOut ? findsOneWidget : findsNothing,
          );
        },
      );
    }

    testRoutine(
      'an entry placed inside with its own days and hours still inherits',
      entries: [workEntry, gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapOn(tester, choice('Work, 08:00 to 16:00'));
        await tapText(tester, 'Save');
        final entry = await storedEntry(tester, 'gym');
        expect(entry.blockEntryId, 'e-work');
        expect(entry.inherits, isTrue);
      },
    );

    testRoutine(
      'a changed schedule inside a block can apply everywhere when it stands '
      'on its own',
      entries: [
        workEntry,
        RoutineEntry(id: 'e-gym', task: gym, blockEntryId: 'e-work'),
      ],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await tapText(tester, 'Save');
        await tapText(tester, everywhere);
        final entry = await storedEntry(tester, 'gym');
        expect(entry.inherits, isTrue);
        expect(entry.blockEntryId, 'e-work');
        expect(entry.baseSchedule!.weekdays, {1, 2, 3, 5});
      },
    );

    testRoutine(
      'only entries with a Block frequency can contain others',
      entries: fullWeek,
      (tester) async {
        await tapText(tester, 'Gym');
        expect(choice('Not in a block'), findsOneWidget);
        expect(choice('Work, 08:00 to 16:00'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ShadToggle),
            matching: find.textContaining('English'),
          ),
          findsNothing,
        );
      },
    );

    testRoutine(
      'without a block there is nothing to choose',
      entries: [gymEntry, englishEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        expect(choice('Not in a block'), findsNothing);
      },
    );

    testRoutine(
      'a block cannot be placed inside another',
      entries: [
        workEntry,
        RoutineEntry(
          id: 'e-home',
          task: task('home', 'Home', usual: atWork),
        ),
      ],
      saved: [
        ...library,
        task('home', 'Home', usual: atWork),
      ],
      (tester) async {
        await tapText(tester, 'Home');
        expect(choice('Not in a block'), findsNothing);
        await chooseFrequency(tester, 'Every');
        expect(choice('Work, 08:00 to 16:00'), findsOneWidget);

        // Inside a block, becoming one is not offered.
        await tapOn(tester, choice('Work, 08:00 to 16:00'));
        await tapOn(tester, find.text('Every').first);
        expect(find.text('Time block'), findsNothing);
      },
    );

    testRoutine(
      'moving out of a block keeps its days and hours',
      entries: [workEntry, pushUpsEntry],
      (tester) async {
        await tapText(tester, 'Press-ups');
        await tapOn(tester, choice('Not in a block'));
        await tapText(tester, 'Save');
        final entry = await storedEntry(tester, 'push-ups');
        expect(entry.blockEntryId, isNull);
        expect(entry.ownSchedule, hourlyAtWork);
      },
    );

    testRoutine(
      'a schedule too frequent for the block is not saved',
      entries: [
        workEntry,
        RoutineEntry(
          id: 'e-push-ups',
          task: pushUps,
          blockEntryId: 'e-work',
          ownSchedule: const Schedule(weekdays: {}, frequency: TimesPerDay(3)),
        ),
      ],
      (tester) async {
        await tapText(tester, 'Press-ups');
        await type(tester, 'Alerts a day', '200');
        await tapText(tester, 'Save');
        expect(find.byType(EntryScreen), findsOneWidget);
        expect(find.textContaining('5 minutes apart'), findsOneWidget);
        final entry = await storedEntry(tester, 'push-ups');
        expect(entry.ownSchedule!.frequency, const TimesPerDay(3));
      },
    );

    testRoutine('one with tasks inside stays a block', entries: fullWeek, (
      tester,
    ) async {
      await tapText(tester, 'Work');
      await chooseFrequency(tester, 'Every');
      expect(find.textContaining('must be a time block'), findsOneWidget);
      await tapText(tester, 'Save');
      expect(find.text(onlyHere), findsNothing);
      expect(find.byType(EntryScreen), findsOneWidget);
      expect(await stored(tester), fullWeek);
    });
  });

  group('removing', () {
    testRoutine('an entry asks first', entries: [gymEntry, englishEntry], (
      tester,
    ) async {
      await tapText(tester, 'Gym');
      await tapText(tester, remove);
      await tapText(tester, 'Keep it');
      expect(await stored(tester), hasLength(2));

      await tapText(tester, remove);
      await tapText(tester, 'Take out');
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect(await stored(tester), [englishEntry]);
      expect(await storedTask(tester, 'gym'), gym);
    });

    testRoutine(
      'a block says what happens to the tasks inside',
      entries: [workEntry, pushUpsEntry],
      (tester) async {
        await tapText(tester, 'Work');
        await tapText(tester, remove);
        expect(
          find.textContaining(
            'The tasks inside stay and keep their days and hours',
          ),
          findsOneWidget,
        );
        await tapText(tester, 'Take out');
        final entry = (await stored(tester)).single;
        expect(entry.ownSchedule, hourlyAtWork);
        expect(entry.blockEntryId, isNull);
      },
    );
  });

  group('the routine', () {
    testRoutine(
      'groups entries under their block, the rest by time',
      entries: [
        ...fullWeek,
        RoutineEntry(
          id: 'e-gym-2',
          task: gym,
          blockEntryId: 'e-work',
          ownSchedule: const Schedule(
            weekdays: {2},
            frequency: ExactTimes([ClockTime(7, 45)]),
          ),
        ),
      ],
      (tester) async {
        final lines = [
          for (final text in [
            'Mon, Wed and Fri, at 06:30',
            'Mon to Fri, 08:00 to 16:00',
            'Tue, at 07:45',
            'Mon to Fri, every hour, 08:00 to 16:00',
            'Mon to Fri, at 17:30',
          ])
            tester.getTopLeft(find.text(text)).dy,
        ];
        expect(lines, [...lines]..sort());
        expect(find.byType(ProblemNotice), findsNothing);
      },
    );

    testRoutine(
      'puts blocks and the rest side by side on a wide window',
      entries: fullWeek,
      size: desktop,
      (tester) async {
        expect(
          tester.getTopLeft(find.text('Gym')).dx,
          greaterThan(tester.getTopRight(find.text('Press-ups')).dx),
        );
        await tapText(tester, 'Work');
        expect(find.byType(EntryScreen), findsOneWidget);
      },
    );

    testRoutine(
      'warns when the library takes a block away',
      entries: fullWeek,
      (tester) async {
        // Past the check that refuses this, as data from elsewhere could be.
        await behind(tester, () async {
          final row = await (db.select(
            db.tasks,
          )..where((t) => t.id.equals('work'))).getSingle();
          await db.putSchedule(row.usualScheduleId, evenings);
        });
        expect(
          find.textContaining('It will not alert. Work is not a time block'),
          findsOneWidget,
        );
        expect(find.textContaining('must be a time block'), findsOneWidget);

        await tapText(tester, 'Press-ups');
        await tapText(tester, 'Save');
        expect(find.byType(EntryScreen), findsOneWidget);
        await tapOn(tester, choice('Not in a block'));
        expect(find.textContaining('Work is not a time block'), findsNothing);
        await tapText(tester, backToUsual);
        await tapText(tester, 'Save');
        expect(find.byType(ProblemNotice), findsNothing);
        expect(
          await storedEntry(tester, 'push-ups'),
          RoutineEntry(id: 'e-push-ups', task: pushUps),
        );
      },
    );

    testRoutine('keeps a schedule that its task loses', entries: [gymEntry], (
      tester,
    ) async {
      await behind(
        tester,
        () => tasks.save(gym.copyWith(clearUsualSchedule: true)),
      );
      expect(find.byType(ProblemNotice), findsNothing);
      expect(find.text('Mon, Wed and Fri, at 06:30'), findsOneWidget);
    });

    testRoutine(
      'warns about an entry without a schedule',
      entries: [RoutineEntry(id: 'e-english', task: english)],
      (tester) async {
        expect(
          find.textContaining('It will not alert. It has no schedule'),
          findsOneWidget,
        );
      },
    );

    testRoutine(
      'warns when a block gets too short',
      entries: [
        workEntry,
        RoutineEntry(
          id: 'e-push-ups',
          task: pushUps,
          blockEntryId: 'e-work',
          ownSchedule: const Schedule(weekdays: {}, frequency: TimesPerDay(9)),
        ),
      ],
      (tester) async {
        expect(find.byType(ProblemNotice), findsNothing);
        await behind(
          tester,
          () => tasks.saveUsualSchedule(
            'work',
            const Schedule(
              weekdays: workdays,
              frequency: Block(Window(ClockTime(8, 0), ClockTime(8, 30))),
            ),
          ),
        );
        expect(
          find.textContaining('It will not alert. Alerts must be'),
          findsOneWidget,
        );
      },
    );

    testRoutine(
      'warns when a task inside a block becomes one',
      entries: [
        workEntry,
        RoutineEntry(id: 'e-gym', task: gym, blockEntryId: 'e-work'),
      ],
      (tester) async {
        await behind(tester, () => tasks.saveUsualSchedule('gym', atWork));
        expect(
          find.textContaining('A time block cannot go inside another'),
          findsOneWidget,
        );
        await tapText(tester, 'Gym');
        await tapText(tester, 'Save');
        expect(find.byType(EntryScreen), findsOneWidget);
        await tapOn(tester, choice('Not in a block'));
        await tapText(tester, 'Save');
        expect(find.byType(ProblemNotice), findsNothing);
        expect((await storedEntry(tester, 'gym')).blockEntryId, isNull);
      },
    );

    testRoutine('can be renamed', entries: [gymEntry], (tester) async {
      await tapText(tester, 'Rename');
      expect(textIn(tester, 'Name'), 'Work week');
      await type(tester, 'Name', '  ');
      await tapOn(tester, button('Rename').last);
      expect(find.byType(ProblemNotice), findsOneWidget);
      await type(tester, 'Name', ' Better programmer ');
      await tapOn(tester, button('Rename').last);
      expect(find.text('Better programmer'), findsOneWidget);
      final routine = (await storedRoutines(tester)).single;
      expect(routine.name, 'Better programmer');
      expect(routine.entries, [gymEntry]);
    });

    testRoutine('says when it is empty', (tester) async {
      expect(find.text('Nothing planned yet'), findsOneWidget);
    });

    testRoutine('says when it was deleted', entries: [gymEntry], (
      tester,
    ) async {
      await behind(tester, () => routines.delete('week'));
      expect(find.textContaining('was deleted'), findsOneWidget);
      await tapText(tester, 'Back');
      expect(find.byType(RoutinesScreen), findsOneWidget);
    });

    testRoutine(
      'says in an open entry when it was deleted',
      entries: [gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await behind(tester, () => routines.delete('week'));
        expect(find.textContaining('was deleted'), findsOneWidget);
        // What was chosen is still there, and leaving loses it.
        await tapText(tester, 'Cancel');
        await tapText(tester, 'Leave');
        expect(find.byType(RoutineScreen), findsOneWidget);
      },
    );

    for (final adding in [false, true]) {
      testRoutine(
        'says when the task of an open entry was deleted, adding: $adding',
        entries: [englishEntry, if (!adding) gymEntry],
        (tester) async {
          adding ? await add(tester, 'Gym') : await tapText(tester, 'Gym');
          await behind(tester, () => tasks.delete('gym'));
          expect(find.textContaining('is gone'), findsOneWidget);
          await tapText(tester, 'Cancel');
          expect(find.byType(RoutineScreen), findsOneWidget);
          expect(await stored(tester), [englishEntry]);
        },
      );
    }
  });

  testRoutine(
    'saving keeps what changed since the entry was opened',
    entries: [workEntry, pushUpsEntry, gymEntry],
    (tester) async {
      await tapText(tester, 'Gym');
      await tapText(tester, 'Tu');
      // One at a time: the open screens read again after each.
      for (final change in [
        () => routines.removeEntry('e-work'),
        () => routines.update('week', (r) => r.copyWith(name: 'Renamed')),
        () => tasks.save(gym.copyWith(name: 'Swimming')),
      ]) {
        await behind(tester, change);
      }
      await tapText(tester, 'Save');
      await tapText(tester, everywhere);
      final routine = (await storedRoutines(tester)).single;
      expect(routine.name, 'Renamed');
      expect(
        [for (final e in routine.entries) e.task.name],
        ['Press-ups', 'Swimming'],
      );
      expect(routine.entries.first.ownSchedule, hourlyAtWork);
      expect(routine.entries.last.baseSchedule!.weekdays, {1, 2, 3, 5});
    },
  );

  testRoutine(
    'saving keeps what changed while it asked where to apply',
    entries: [workEntry, pushUpsEntry, gymEntry],
    (tester) async {
      await tapText(tester, 'Gym');
      await tapText(tester, 'Tu');
      await tapText(tester, 'Save');
      await behind(tester, () => routines.removeEntry('e-work'));
      await behind(
        tester,
        () => routines.update('week', (r) => r.copyWith(name: 'Renamed')),
      );
      await tapText(tester, onlyHere);
      final routine = (await storedRoutines(tester)).single;
      expect(routine.name, 'Renamed');
      expect([for (final e in routine.entries) e.task], [pushUps, gym]);
      expect(routine.entries.last.ownSchedule!.weekdays, {1, 2, 3, 5});
    },
  );

  testRoutine(
    'saving into a routine deleted meanwhile says so',
    entries: [gymEntry],
    (tester) async {
      await tapText(tester, 'Gym');
      await tapText(tester, 'Tu');
      await tapText(tester, 'Save');
      await behind(tester, () => routines.delete('week'));
      await tapText(tester, onlyHere);
      expect(find.text('The schedule was not saved'), findsOneWidget);
      expect(find.text(routineGone), findsOneWidget);
      expect(find.byType(EntryScreen), findsOneWidget);
      expect(await storedRoutines(tester), isEmpty);
      await tester.pumpAndSettle(const Duration(seconds: 10));
    },
  );

  group('a read error', () {
    late BrokenRoutines broken;
    testRoutine(
      'keeps an open entry and its changes',
      entries: [gymEntry],
      repository: () => broken = BrokenRoutines(db),
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        broken.fail();
        await tester.pumpAndSettle();
        expect(find.textContaining('could not be read'), findsOneWidget);
        final editor = tester.widget<ScheduleEditor>(
          find.byType(ScheduleEditor),
        );
        expect(editor.value!.weekdays, {1, 2, 3, 5});

        await tapText(tester, 'Cancel');
        expect(find.text(leaveQuestion), findsOneWidget);
        await tapText(tester, 'Keep editing');
        await tapText(tester, 'Tu');
        await tapText(tester, 'Cancel');
        expect(find.byType(EntryScreen), findsNothing);
      },
    );
  });

  group('everywhere, when tasks are inside the same task elsewhere', () {
    final secondWork = RoutineEntry(id: 'e-work-2', task: work);

    Future<void> changeSecondWork(WidgetTester tester) async {
      await tapOn(tester, find.text('Work').last);
      await chooseFrequency(tester, 'Every');
    }

    testRoutine(
      'is not offered, and the routines are named',
      entries: [workEntry, pushUpsEntry, secondWork],
      (tester) async {
        await behind(
          tester,
          () => routines.duplicate('week', name: 'Vacation'),
        );
        await changeSecondWork(tester);
        await tapText(tester, 'Save');
        expect(find.text(everywhere), findsNothing);
        expect(
          find.textContaining(
            'Work has tasks inside in Vacation and Work week',
          ),
          findsOneWidget,
        );
        await tapText(tester, onlyHere);
        expect((await storedTask(tester, 'work')).usualSchedule, atWork);
        expect(find.byType(ProblemNotice), findsNothing);
        expect(
          (await stored(tester)).last.ownSchedule!.frequency,
          isA<Every>(),
        );
      },
    );

    testRoutine(
      'is not offered when this entry goes inside the other one',
      entries: [workEntry, secondWork],
      (tester) async {
        await changeSecondWork(tester);
        await tapOn(tester, choice('Work, 08:00 to 16:00'));
        await tapText(tester, 'Save');
        expect(find.text(everywhere), findsNothing);
        expect(find.textContaining('inside in Work week'), findsOneWidget);
      },
    );

    testRoutine(
      'is refused when they were placed while it asked',
      entries: [workEntry, secondWork],
      (tester) async {
        await changeSecondWork(tester);
        await tapText(tester, 'Save');
        await behind(
          tester,
          () => routines.update(
            'week',
            (r) => r.copyWith(entries: [...r.entries, pushUpsEntry]),
          ),
        );
        await tapText(tester, everywhere);
        expect(find.text('The schedule was not saved'), findsOneWidget);
        expect(find.textContaining('inside in Work week'), findsOneWidget);
        expect(find.byType(EntryScreen), findsOneWidget);
        expect(await stored(tester), [workEntry, secondWork, pushUpsEntry]);
        await tester.pumpAndSettle(const Duration(seconds: 10));
      },
    );
  });

  testRoutine(
    'an open entry follows the usual schedule until it is changed',
    entries: [gymEntry],
    (tester) async {
      await tapText(tester, 'Gym');
      await behind(tester, () => tasks.saveUsualSchedule('gym', evenings));
      final editor = tester.widget<ScheduleEditor>(find.byType(ScheduleEditor));
      expect(editor.value, evenings);
      await tapText(tester, 'Save');
      expect((await stored(tester)).single.inherits, isTrue);
    },
  );

  group('leaving an entry', () {
    testRoutine('asks about unsaved changes', entries: [gymEntry], (
      tester,
    ) async {
      await tapText(tester, 'Gym');
      await tapText(tester, 'Tu');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(leaveQuestion), findsOneWidget);
      await tapText(tester, 'Keep editing');
      await tapText(tester, 'Cancel');
      await tapText(tester, 'Leave');
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect(await stored(tester), [gymEntry]);

      await tapText(tester, 'Gym');
      await tapText(tester, 'Cancel');
      expect(find.byType(RoutineScreen), findsOneWidget);
    });

    late SlowRoutines slow;
    testRoutine(
      'waits for the save, which happens once',
      entries: [englishEntry],
      repository: () => slow = SlowRoutines(db),
      (tester) async {
        await tapText(tester, 'English');
        await tapText(tester, 'Sa');
        await tester.tap(find.text('Save'));
        await tester.pump(const Duration(milliseconds: 20));
        await tester.tap(find.text('Save'));
        await tester.tap(find.text('Cancel'));
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 10));
        expect(find.text(leaveQuestion), findsNothing);
        expect(find.byType(EntryScreen), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(slow.saves, 1);
        expect(find.byType(RoutineScreen).hitTestable(), findsOneWidget);
        expect((await stored(tester)).single.ownSchedule!.weekdays, {
          ...workdays,
          6,
        });
      },
    );

    testRoutine(
      'never shows an entry as gone while it is taken out',
      entries: [gymEntry],
      repository: () => SlowRoutines(db),
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, remove);
        await tester.tap(find.text('Take out'));
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(find.textContaining('is gone'), findsNothing);
        }
        await tester.pumpAndSettle();
        expect(find.byType(RoutineScreen), findsOneWidget);
        expect(await stored(tester), isEmpty);
      },
    );

    testRoutine(
      'a save that fails keeps the changes',
      entries: [englishEntry],
      repository: () => SlowRoutines(db, fails: true),
      (tester) async {
        await tapText(tester, 'English');
        await tapText(tester, 'Sa');
        await tapText(tester, 'Save');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(find.text('The schedule was not saved'), findsOneWidget);
        final editor = tester.widget<ScheduleEditor>(
          find.byType(ScheduleEditor),
        );
        expect(editor.value!.weekdays, {...workdays, 6});
        expect(await stored(tester), [englishEntry]);
        await tester.pumpAndSettle(const Duration(seconds: 10));
      },
    );
  });

  group('the routines', () {
    testRoutine('creating one asks for a name and opens it', entries: null, (
      tester,
    ) async {
      await tapText(tester, 'Create a routine');
      await tapText(tester, 'Create');
      expect(find.byType(ProblemNotice), findsOneWidget);
      expect(await storedRoutines(tester), isEmpty);
      await type(tester, 'Name', 'Vacation');
      await tapText(tester, 'Create');
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect((await storedRoutines(tester)).single.name, 'Vacation');

      await tapText(tester, 'Back');
      expect(find.text('No tasks yet'), findsOneWidget);
      await tapText(tester, 'New routine');
      await tapText(tester, 'Cancel');
      expect(await storedRoutines(tester), hasLength(1));
    });

    testRoutine(
      'duplicating asks for a name and opens the copy',
      entries: fullWeek,
      (tester) async {
        await tapText(tester, 'Back');
        await tapOn(tester, find.bySemanticsLabel('Duplicate Work week'));
        expect(textIn(tester, 'Name'), 'Work week copy');
        await type(tester, 'Name', 'Vacation');
        await tapText(tester, 'Duplicate');
        expect(find.byType(RoutineScreen), findsOneWidget);
        expect(find.text('Vacation'), findsOneWidget);
        final [copy, original] = await storedRoutines(tester);
        expect(original.entries, fullWeek);
        expect(
          [for (final e in copy.entries) e.task],
          [for (final e in fullWeek) e.task],
        );

        await tapText(tester, 'Gym');
        await tapText(tester, remove);
        await tapText(tester, 'Take out');
        expect(await stored(tester), fullWeek);
      },
    );

    testRoutine(
      'a name can be typed and sent without the mouse',
      entries: null,
      (tester) async {
        await tapText(tester, 'Create a routine');
        expect(hasFocus(tester, 'Name'), isTrue);

        // The same rules as the button, and typing goes on.
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.byType(ProblemNotice), findsOneWidget);
        expect(await storedRoutines(tester), isEmpty);
        expect(hasFocus(tester, 'Name'), isTrue);

        tester.testTextInput.enterText('  Vacation ');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.byType(RoutineScreen), findsOneWidget);
        expect((await storedRoutines(tester)).single.name, 'Vacation');

        await tapText(tester, 'Rename');
        expect(hasFocus(tester, 'Name'), isTrue);
        tester.testTextInput.enterText('Trip');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.byType(ShadDialog), findsNothing);
        expect((await storedRoutines(tester)).single.name, 'Trip');
      },
    );

    for (final locale in AppTexts.supportedLocales) {
      final t = textsIn(locale.languageCode);
      testRoutine(
        'asking for a name stays reachable above a keyboard in $locale',
        locale: locale,
        entries: null,
        size: const Size(320, 568),
        textScale: 2,
        (tester) async {
          await tapText(tester, t.createRoutine);
          tester.view.viewInsets = const FakeViewPadding(bottom: 250);
          await tester.pumpAndSettle();
          expect(find.byType(ShadDialog), findsOneWidget);
          await type(tester, t.name, 'Vacation');
          final create = find.text(t.create);
          await tester.ensureVisible(create);
          await tester.pumpAndSettle();
          expect(tester.getRect(create).bottom, lessThanOrEqualTo(568 - 250));
          await tapText(tester, t.create);
          expect((await storedRoutines(tester)).single.name, 'Vacation');
        },
      );
    }

    testRoutine(
      'duplicating one deleted meanwhile says so',
      entries: [gymEntry],
      (tester) async {
        await tapText(tester, 'Back');
        await tapOn(tester, find.bySemanticsLabel('Duplicate Work week'));
        await behind(tester, () => routines.delete('week'));
        await tapText(tester, 'Duplicate');
        expect(find.text('The routine was not duplicated'), findsOneWidget);
        expect(find.text(routineGone), findsOneWidget);
        expect(find.byType(RoutineScreen), findsNothing);
        await tester.pumpAndSettle(const Duration(seconds: 10));
      },
    );

    testRoutine('deleting always asks first', entries: [gymEntry], (
      tester,
    ) async {
      await tapText(tester, 'Back');
      expect(find.text('1 task'), findsOneWidget);
      await tapOn(tester, find.bySemanticsLabel('Delete Work week'));
      await tapText(tester, 'Keep it');
      expect(await storedRoutines(tester), hasLength(1));
      await tapOn(tester, find.bySemanticsLabel('Delete Work week'));
      await tapText(tester, 'Delete');
      expect(await storedRoutines(tester), isEmpty);
      expect(find.text('Create a routine'), findsOneWidget);
      expect(await storedTask(tester, 'gym'), gym);
    });

    testWidgets('says that they are loading', (tester) async {
      setView(tester);
      await tester.pumpWidget(
        testApp(
          home: RoutinesScreen(
            tasks: tasks,
            routines: routines,
            now: DateTime.now,
          ),
        ),
      );
      expect(find.text('Opening your routines'), findsOneWidget);
      expect(find.text('Create a routine'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Create a routine'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });
  });

  final longName = 'Extraordinarily${'long' * 12} name';
  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 2.0),
    (const Size(900, 412), 2.0),
    (desktop, 1.0),
  ])) {
    final t = textsIn(locale.languageCode);
    testRoutine(
      'everything is reachable at ${size.width} px and '
      '$textScale text in $locale',
      locale: locale,
      saved: [
        work.copyWith(name: longName),
        pushUps.copyWith(name: '$longName 2'),
        gym,
        english,
      ],
      entries: [
        ...fullWeek,
        // Its block is gone, so it has no hours and shows a warning.
        RoutineEntry(id: 'e-broken', task: english, ownSchedule: hourlyInBlock),
      ],
      size: size,
      textScale: textScale,
      (tester) async {
        final semantics = tester.ensureSemantics();
        expect(find.byType(ProblemNotice), findsOneWidget);
        await expectFits(tester, names: [longName]);
        await tapText(tester, '$longName 2');
        await expectFits(tester, names: [longName]);
        await tapOn(tester, choice(t.notInABlock));
        await tapOn(
          tester,
          choice('$longName, ${t.hoursFromTo('08:00', '16:00')}'),
        );
        await tapText(tester, t.useDaysAndHoursOf(longName));
        await tapText(tester, t.takeOutOfRoutine);
        await expectFits(tester, names: [longName]);
        await tapText(tester, t.keepIt);
        await tapText(tester, t.backToUsualSchedule);
        expect(find.text(t.alertsOutsideBlock(longName)), findsOneWidget);
        await tapText(tester, t.tuesdayShort);
        await tapText(tester, t.save);
        await expectFits(tester, names: [longName]);
        await tapText(tester, t.everywhereInherited);

        await tapText(tester, t.addTask);
        await expectFits(tester, names: [longName]);
        await tapText(tester, t.newTask);
        await tapText(tester, t.cancel);
        await tapText(tester, t.back);
        await tapText(tester, t.rename);
        await expectFits(tester, names: [longName]);
        await tapText(tester, t.cancel);
        await tapText(tester, t.back);
        await expectFits(tester, names: [longName]);
        await tapOn(tester, find.bySemanticsLabel(t.deleteNamed('Work week')));
        await tapText(tester, t.delete);
        await expectFits(tester, names: [longName]);
        semantics.dispose();
      },
    );
  }

  group('choose when', () {
    final inherits = RoutineEntry(id: 'e-english', task: english);
    final withoutDays = RoutineEntry(
      id: 'e-gym',
      task: gym,
      ownSchedule: const Schedule(
        weekdays: {},
        frequency: ExactTimes([ClockTime(6, 30)]),
      ),
    );
    final withoutHours = RoutineEntry(
      id: 'e-push-ups',
      task: pushUps,
      ownSchedule: const Schedule(weekdays: workdays, frequency: Every(60)),
    );

    testRoutine(
      'marks each entry without days or hours, and opens its schedule',
      entries: [inherits, withoutDays, withoutHours, workEntry],
      (tester) async {
        expect(find.text('Choose when'), findsNWidgets(3));
        await tapOn(tester, find.text('Choose when').first);
        expect(find.byType(EntryScreen), findsOneWidget);
        expect(find.byType(ScheduleEditor), findsOneWidget);
      },
    );

    testRoutine(
      'leaves out an entry that has them, even when it cannot alert',
      entries: [
        RoutineEntry(
          id: 'e-gym',
          task: gym,
          ownSchedule: const Schedule(
            weekdays: workdays,
            frequency: ExactTimes([]),
          ),
        ),
        workEntry,
        pushUpsEntry,
      ],
      (tester) async {
        expect(find.text('Choose when'), findsNothing);
      },
    );

    testRoutine(
      'an entry that left its block without them is marked',
      entries: [workEntry, pushUpsEntry],
      (tester) async {
        expect(find.text('Choose when'), findsNothing);
        await behind(
          tester,
          () => routines.save(
            Routine(
              id: 'week',
              name: 'Work week',
              entries: [
                RoutineEntry(
                  id: 'e-push-ups',
                  task: pushUps,
                  ownSchedule: hourlyInBlock,
                ),
              ],
            ),
          ),
        );
        expect(find.text('Choose when'), findsOneWidget);
      },
    );

    for (final locale in AppTexts.supportedLocales) {
      testRoutine(
        'fits 320 px and 2x text in $locale',
        entries: [inherits, withoutDays],
        size: const Size(320, 568),
        textScale: 2,
        locale: locale,
        (tester) async {
          await expectFits(tester, names: ['Work week']);
        },
      );
    }
  });

  group('a download while the schedule is open', () {
    testRoutine(
      'keeps what was chosen when the entry changes',
      entries: [gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await behind(
          tester,
          () => routines.update(
            'week',
            (r) => r.copyWith(
              entries: [
                RoutineEntry(id: 'e-gym', task: gym, ownSchedule: evenings),
              ],
            ),
          ),
        );
        final editor = tester.widget<ScheduleEditor>(
          find.byType(ScheduleEditor),
        );
        expect(editor.value!.weekdays, {1, 2, 3, 5});
        expect(editor.value!.frequency, mornings.frequency);
      },
    );

    testRoutine(
      'a new place keeps hours downloaded meanwhile',
      entries: [workEntry, gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapOn(tester, choice('Work, 08:00 to 16:00'));
        await behind(
          tester,
          () => routines.update(
            'week',
            (r) => r.copyWith(
              entries: [
                workEntry,
                RoutineEntry(id: 'e-gym', task: gym, ownSchedule: evenings),
              ],
            ),
          ),
        );
        await tapText(tester, 'Save');
        final entry = await storedEntry(tester, 'gym');
        expect(entry.blockEntryId, 'e-work');
        expect(entry.ownSchedule, evenings);
      },
    );

    testRoutine(
      'new hours keep a place downloaded meanwhile',
      entries: [workEntry, gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await behind(
          tester,
          () => routines.update(
            'week',
            (r) => r.copyWith(
              entries: [
                workEntry,
                RoutineEntry(id: 'e-gym', task: gym, blockEntryId: 'e-work'),
              ],
            ),
          ),
        );
        await tapText(tester, 'Save');
        await tapText(tester, onlyHere);
        final entry = await storedEntry(tester, 'gym');
        expect(entry.blockEntryId, 'e-work');
        expect(entry.ownSchedule!.weekdays, {1, 2, 3, 5});
      },
    );

    testRoutine(
      'an entry added again leaves a block that is gone, with its hours',
      entries: [workEntry, pushUpsEntry],
      (tester) async {
        await tapText(tester, 'Press-ups');
        await tapText(tester, 'Tu');
        await behind(tester, () => routines.removeEntry('e-push-ups'));
        await behind(tester, () => routines.removeEntry('e-work'));
        await tapText(tester, 'Save');
        await tapText(tester, 'Save as new');
        // The title of the form says it too.
        await tapOn(tester, find.text(onlyHere).last);
        expect(find.byType(EntryScreen), findsNothing);
        final entry = (await stored(tester)).single;
        expect(entry.id, isNot('e-push-ups'));
        expect(entry.blockEntryId, isNull);
        final frequency = entry.ownSchedule!.frequency as Every;
        expect(frequency.window, workHours);
      },
    );

    testRoutine(
      'cancelling after Save as new keeps the screen on its entry',
      entries: [gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await behind(tester, () => routines.removeEntry('e-gym'));
        await tapText(tester, 'Save');
        await tapText(tester, 'Save as new');
        // The question of where it applies.
        await tapOn(tester, find.text('Keep editing').last);
        expect(await stored(tester), isEmpty);
        // Still the entry that was taken out: without the change, nothing is
        // left to lose.
        await tapText(tester, 'Tu');
        await tapText(tester, 'Cancel');
        expect(find.text(leaveQuestion), findsNothing);
        expect(find.byType(EntryScreen), findsNothing);
      },
    );

    testRoutine(
      'offers to add again an entry taken out meanwhile',
      entries: [gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await behind(tester, () => routines.removeEntry('e-gym'));
        expect(find.byType(ScheduleEditor), findsOneWidget);
        const notice =
            'Gym was taken out of Work week on another device. You can add '
            'it again with what you chose here.';
        expect(find.text(notice), findsOneWidget);

        await tapText(tester, 'Save');
        expect(find.text('Taken out on another device'), findsOneWidget);
        await tapOn(tester, find.text('Cancel').last);
        expect(find.byType(EntryScreen), findsOneWidget);
        expect(
          tester
              .widget<ScheduleEditor>(find.byType(ScheduleEditor))
              .value!
              .weekdays,
          {1, 2, 3, 5},
        );
        expect(await stored(tester), isEmpty);

        await tapText(tester, 'Save');
        await tapText(tester, 'Save as new');
        await tapText(tester, onlyHere);
        expect(find.byType(EntryScreen), findsNothing);
        final entry = (await stored(tester)).single;
        expect(entry.id, isNot('e-gym'));
        expect(entry.task, gym);
        expect(entry.ownSchedule!.weekdays, {1, 2, 3, 5});
      },
    );

    testRoutine(
      'an entry taken out while saving also offers it',
      entries: [gymEntry],
      repository: () => SlowRoutines(db),
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await tapText(tester, 'Save');
        await tester.runAsync(() => routines.removeEntry('e-gym'));
        await tapText(tester, onlyHere);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        await tapText(tester, 'Save as new');
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        final entry = (await stored(tester)).single;
        expect(entry.id, isNot('e-gym'));
        expect(entry.ownSchedule!.weekdays, {1, 2, 3, 5});
      },
    );

    testRoutine(
      'keeps the form when the routine is deleted, and says so',
      entries: [gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await behind(tester, () => routines.delete('week'));
        expect(find.byType(ScheduleEditor), findsOneWidget);
        expect(find.text('This routine was deleted.'), findsOneWidget);
        await tapText(tester, 'Save');
        expect(find.text(routineGone), findsOneWidget);
        expect(find.byType(EntryScreen), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 10));
      },
    );

    testRoutine(
      'keeps the form when the task is deleted, and says so',
      entries: [gymEntry],
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Tu');
        await behind(tester, () => tasks.delete('gym'));
        expect(find.byType(ScheduleEditor), findsOneWidget);
        expect(
          find.text(
            'This task is gone. It was deleted, or taken out of the routine.',
          ),
          findsOneWidget,
        );
        await tapText(tester, 'Save');
        expect(find.text('Save as new'), findsNothing);
        expect(find.byType(EntryScreen), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 10));
      },
    );

    for (final locale in AppTexts.supportedLocales) {
      testRoutine(
        'the question fits 320 px and 2x text in $locale',
        entries: [gymEntry],
        size: const Size(320, 568),
        textScale: 2,
        locale: locale,
        (tester) async {
          final t = lookupAppTexts(locale);
          await tapText(tester, 'Gym');
          await behind(tester, () => routines.removeEntry('e-gym'));
          await expectFits(tester, names: ['Work week']);
          await tapText(tester, t.save);
          await expectFits(tester, names: ['Work week']);
        },
      );
    }
  });
}
