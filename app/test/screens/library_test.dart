import 'dart:async';

import 'package:drift/native.dart';
import 'package:el_patron/components/task_form.dart';
import 'package:el_patron/components/task_row.dart';
import 'package:el_patron/data/database.dart' hide TaskRow;
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/domain/task_bank.dart';
import 'package:el_patron/screens/library_screen.dart';
import 'package:el_patron/screens/supervision_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';

const gym = Task(
  id: 'gym',
  name: 'Gym',
  type: TaskType.exercise,
  closing: Closing.quantity,
  goal: Minutes(45),
);
const english = Task(
  id: 'english',
  name: 'English',
  type: TaskType.study,
  closing: Closing.requiredNote,
);
const phone = Size(390, 844);
const desktop = Size(1200, 800);

/// Takes 60 ms to save or delete, and then fails if [fails].
class SlowTasks extends TaskRepository {
  SlowTasks(super.db, {this.fails = false});

  final bool fails;

  Future<void> _wait() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (fails) throw Exception('disk full');
  }

  @override
  Future<void> save(Task task) async {
    await _wait();
    await super.save(task);
  }

  @override
  Future<void> delete(String taskId) async {
    await _wait();
    await super.delete(taskId);
  }
}

/// Lists what the test says.
class ScriptedTasks extends TaskRepository {
  ScriptedTasks(super.db);

  final lists = StreamController<List<Task>>();

  @override
  Stream<List<Task>> watchAll() => lists.stream;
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

  Widget libraryOf(
    TaskRepository tasks, {
    Locale locale = const Locale('en'),
  }) => testApp(
    locale: locale,
    home: LibraryScreen(tasks: tasks, routines: routines),
  );

  /// Opens the library, and closes it at the end of [body].
  void testLibrary(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    List<Task> library = const [],
    int routinesWithGym = 0,
    Size size = phone,
    double textScale = 1,
    Locale locale = const Locale('en'),
    TaskRepository Function()? repository,
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    await tester.runAsync(() async {
      for (final task in library) {
        await tasks.save(task);
      }
      for (var i = 1; i <= routinesWithGym; i++) {
        await routines.save(
          Routine(
            id: 'routine-$i',
            name: 'Routine $i',
            entries: [RoutineEntry(id: 'entry-$i', task: gym)],
          ),
        );
      }
    });
    await tester.pumpWidget(
      libraryOf(repository?.call() ?? tasks, locale: locale),
    );
    await tester.pumpAndSettle();
    await body(tester);
    // Closing the streams of the database takes one more frame.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  // The database answers in real time, which a widget test does not have.
  Future<List<Task>> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => tasks.watchAll().first))!;

  Future<void> tapText(WidgetTester tester, String text) =>
      tapOn(tester, find.text(text));

  testLibrary('create, edit and delete a task', (tester) async {
    await tapText(tester, 'Create a task');
    await type(tester, 'Name', 'Gym');
    await tapText(tester, 'Save');
    expect(find.byType(TaskForm), findsNothing);
    expect((await stored(tester)).single.name, 'Gym');

    await tapText(tester, 'Gym');
    await type(tester, 'Name', 'Swimming');
    await tapText(tester, 'Save');
    expect(find.text('Gym'), findsNothing);
    expect((await stored(tester)).single.name, 'Swimming');

    await tapText(tester, 'Swimming');
    await tapText(tester, 'Delete task');
    expect(find.text('Delete Swimming?'), findsOneWidget);
    await tapText(tester, 'Keep it');
    expect(await stored(tester), hasLength(1));
    expect(find.byType(TaskForm), findsOneWidget);

    await tapText(tester, 'Delete task');
    await tapText(tester, 'Delete');
    expect(await stored(tester), isEmpty);
    expect(find.text('Create a task'), findsOneWidget);
  });

  testLibrary(
    'deleting a task in 2 routines warns first',
    library: [gym],
    routinesWithGym: 2,
    (tester) async {
      expect(find.textContaining('in 2 routines'), findsOneWidget);
      await tapText(tester, 'Gym');
      await tapText(tester, 'Delete task');
      expect(
        find.text(
          'Gym is used in 2 routines. It will be taken out of them too.',
        ),
        findsOneWidget,
      );
      expect(await stored(tester), [gym]);

      await tapText(tester, 'Delete');
      expect(await stored(tester), isEmpty);
      final left = await tester.runAsync(() => routines.watchAll().first);
      for (final routine in left!) {
        expect(routine.entries, isEmpty);
      }
    },
  );

  const keeps = 'Routines that already use the schedule keep it.';
  const evenings = Schedule(
    weekdays: {1, 3, 5},
    frequency: ExactTimes([ClockTime(19, 0)]),
  );
  testLibrary(
    'removing the usual schedule says that routines keep it, and they do',
    library: [gym.copyWith(usualSchedule: evenings)],
    routinesWithGym: 2,
    (tester) async {
      // A Wednesday.
      Future<List<List<DateTime>>> plans() async => [
        for (final routine in (await tester.runAsync(
          () => routines.watchAll().first,
        ))!)
          [for (final p in planFor(routine, DateTime(2026, 12, 16))) p.at],
      ];
      final at19 = [DateTime(2026, 12, 16, 19)];
      expect(await plans(), [at19, at19]);

      await tapText(tester, 'Gym');
      expect(find.text(keeps), findsNothing);
      await tapText(tester, 'Remove the usual schedule');
      expect(find.text(keeps), findsOneWidget);
      await tapText(tester, 'Add a usual schedule');
      expect(find.text(keeps), findsNothing);

      await tapText(tester, 'Remove the usual schedule');
      await tapText(tester, 'Save');
      expect((await stored(tester)).single.usualSchedule, isNull);
      expect(await plans(), [at19, at19]);
    },
  );

  testLibrary(
    'a task that no routine can use yet says nothing about routines',
    library: [gym],
    (tester) async {
      // It never had a usual schedule.
      await tapText(tester, 'Gym');
      expect(find.text(keeps), findsNothing);
      await tapText(tester, 'Cancel');

      await tapText(tester, 'Task bank');
      await tapText(
        tester,
        taskBank(AppLanguage.english)[BankSubject.exercise]!.first.name,
      );
      await tapText(tester, 'Remove the usual schedule');
      expect(find.text(keeps), findsNothing);
    },
  );

  testLibrary(
    'one routine is named in the singular',
    library: [gym, english],
    routinesWithGym: 1,
    (tester) async {
      expect(find.text('45 minutes, in 1 routine'), findsOneWidget);
      expect(find.text('Not in a routine yet'), findsOneWidget);
      await tapText(tester, 'Gym');
      await tapText(tester, 'Delete task');
      expect(
        find.text('Gym is used in 1 routine. It will be taken out of it too.'),
        findsOneWidget,
      );
    },
  );

  testLibrary(
    'adding from the bank opens TaskForm filled in, and saves only on '
    'Save',
    (tester) async {
      final legDay = taskBank(AppLanguage.english)[BankSubject.exercise]!.first;
      await tapText(tester, 'Open the task bank');
      await tapText(tester, legDay.name);
      expect(textIn(tester, 'Name'), legDay.name);
      expect(textIn(tester, 'Step 1'), legDay.steps.first);
      expect(find.text('Delete task'), findsNothing);
      expect(await stored(tester), isEmpty);

      // Back to the bank, with nothing to lose.
      await tapText(tester, 'Cancel');
      expect(await stored(tester), isEmpty);

      await tapText(tester, legDay.name);
      await type(tester, 'Name', 'My leg day');
      await tapText(tester, 'Save');
      final task = (await stored(tester)).single;
      expect(task.id, isNot(legDay.id));
      expect(task.name, 'My leg day');
      expect(task.steps, legDay.steps);
      expect(task.usualSchedule, legDay.usualSchedule);
      // In the library again, where the new task is.
      expect(find.text('My leg day'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
    },
  );

  testLibrary(
    'a supervised task says its parts and its time',
    library: [
      gym.copyWith(
        clearGoal: true,
        supervision: const Supervision(
          parts: [Part(name: 'Squats', seconds: 45)],
        ),
      ),
    ],
    (tester) async {
      expect(find.text('1 part, 45 s, not in a routine yet'), findsOneWidget);
    },
  );

  for (final size in [phone, desktop]) {
    testLibrary(
      'a saved supervised task starts from its form at ${size.width} px',
      size: size,
      library: [
        english,
        gym.copyWith(
          clearGoal: true,
          supervision: const Supervision(
            parts: [Part(name: 'Squats', seconds: 45)],
          ),
        ),
      ],
      (tester) async {
        final semantics = tester.ensureSemantics();
        await tapText(tester, 'English');
        expect(find.text('Start'), findsNothing);
        // Supervised, but not saved yet.
        await tapText(tester, 'Supervised by El Patrón');
        expect(find.text('Start'), findsNothing);
        await tapText(tester, 'Simple');
        await tapText(tester, 'Cancel');

        await tapOn(tester, find.widgetWithText(TaskRow, 'Gym'));
        expect(
          tester.getSemantics(find.text('Start')),
          isSemantics(label: 'Start Gym', hasTapAction: true),
        );
        await type(tester, 'Name', 'Gym!');
        expect(find.text('Start'), findsNothing);
        expect(hasFocus(tester, 'Name'), isTrue);
        await type(tester, 'Name', 'Gym');

        await tapText(tester, 'Start');
        expect(find.byType(SupervisionScreen), findsOneWidget);
        expect(find.text('Next: Squats'), findsOneWidget);
        semantics.dispose();
      },
    );
  }

  testLibrary('a supervised task from the bank cannot start before it is '
      'saved', (tester) async {
    await tapText(tester, 'Open the task bank');
    await tapText(tester, 'Read');
    await tapText(tester, 'Supervised by El Patrón');
    expect(find.text('Start'), findsNothing);
  });

  testLibrary('the same bank task can be added twice', (tester) async {
    for (final open in ['Open the task bank', 'Task bank']) {
      await tapText(tester, open);
      await tapText(tester, 'Read');
      await tapText(tester, 'Save');
    }
    expect(await stored(tester), hasLength(2));
  });

  Future<void> chooseSubject(WidgetTester tester, String name) async {
    await tapOn(tester, find.byType(ShadSelect<BankSubject?>));
    await tapOn(
      tester,
      find.descendant(
        of: find.byType(ShadOption<BankSubject?>),
        matching: find.text(name),
      ),
    );
  }

  testLibrary('the bank is searched by task and by category', (tester) async {
    await tapText(tester, 'Open the task bank');
    expect(find.text('Leg day'), findsOneWidget);

    await type(tester, 'Search', 'water');
    expect(find.text('Drink water'), findsOneWidget);
    expect(find.text('Healthy habits'), findsOneWidget);
    expect(find.text('Water the plants'), findsOneWidget);
    expect(find.text('Leg day'), findsNothing);
    // Categories with nothing to show are left out.
    expect(find.text('Exercise'), findsNothing);

    // The name of a category finds all its tasks.
    await type(tester, 'Search', 'exerc');
    expect(
      tester.widgetList(find.byType(TaskRow)),
      hasLength(taskBank(AppLanguage.english)[BankSubject.exercise]!.length),
    );

    await type(tester, 'Search', '');
    expect(find.text('Drink water'), findsOneWidget);
    expect(find.text('Leg day'), findsOneWidget);
  });

  testLibrary('the bank shows one category, and all again', (tester) async {
    await tapText(tester, 'Open the task bank');
    await chooseSubject(tester, 'Money');
    expect(
      tester.widgetList(find.byType(TaskRow)),
      hasLength(taskBank(AppLanguage.english)[BankSubject.money]!.length),
    );
    // The search stays inside the category.
    await type(tester, 'Search', 'read');
    expect(find.byType(TaskRow), findsNothing);

    await type(tester, 'Search', '');
    await chooseSubject(tester, 'All');
    expect(find.text('Leg day'), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
  });

  testLibrary('a search that finds nothing says so, and can be cleared', (
    tester,
  ) async {
    await tapText(tester, 'Open the task bank');
    await chooseSubject(tester, 'Money');
    await type(tester, 'Search', 'submarine');
    expect(find.text('No task matches your search.'), findsOneWidget);

    await tapText(tester, 'Show every task');
    expect(textIn(tester, 'Search'), '');
    expect(find.text('No task matches your search.'), findsNothing);
    expect(find.text('Leg day'), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
  });

  testLibrary('the search is still there after leaving a task', (tester) async {
    await tapText(tester, 'Open the task bank');
    await type(tester, 'Search', 'leg');
    await tapText(tester, 'Leg day');
    await tapText(tester, 'Cancel');
    expect(textIn(tester, 'Search'), 'leg');
    expect(find.byType(TaskRow), findsOneWidget);
  });

  testLibrary(
    'the bank is searched without accents',
    locale: const Locale('es'),
    (tester) async {
      await tapText(tester, 'Abrir el banco de tareas');
      await type(tester, 'Buscar', 'dia pierna');
      expect(find.text('Día de pierna'), findsOneWidget);
      expect(find.byType(TaskRow), findsOneWidget);
      await type(tester, 'Buscar', 'habitos');
      expect(find.text('Tomar agua'), findsOneWidget);
    },
  );

  testLibrary('the bank can be left', library: [gym], (tester) async {
    await tapText(tester, 'Task bank');
    expect(find.text('Gym'), findsNothing);
    await tapOn(tester, find.bySemanticsLabel('Back'));
    expect(find.text('Gym'), findsOneWidget);
  });

  testWidgets('says that the library is loading, then shows it', (
    tester,
  ) async {
    setView(tester);
    await tester.pumpWidget(libraryOf(tasks));
    expect(find.text('Opening your library'), findsOneWidget);
    expect(find.text('Create a task'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Opening your library'), findsNothing);
    expect(find.text('Create a task'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  testLibrary('a task that cannot be saved stays in the form', (tester) async {
    await tapText(tester, 'Create a task');
    await type(tester, 'Name', 'Gym');
    await tester.runAsync(
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE INSERT ON tasks '
        "BEGIN SELECT RAISE(FAIL, 'disk full'); END",
      ),
    );
    await tapText(tester, 'Save');
    expect(find.text('The task was not saved'), findsOneWidget);
    expect(textIn(tester, 'Name'), 'Gym');

    await tester.runAsync(() => db.customStatement('DROP TRIGGER full'));
    await tapText(tester, 'Save');
    expect((await stored(tester)).single.name, 'Gym');
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  const workday = Schedule(
    weekdays: {1, 2, 3, 4, 5},
    frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
  );
  const work = Task(
    id: 'work',
    name: 'Work',
    type: TaskType.other,
    closing: Closing.optionalNote,
    usualSchedule: workday,
  );
  const inside = 'Work has tasks inside in Work week';
  for (final size in [phone, desktop]) {
    for (final removing in [false, true]) {
      testLibrary(
        'a block with tasks inside stays one at ${size.width} px, removing: '
        '$removing',
        library: [gym, work],
        size: size,
        (tester) async {
          await tester.runAsync(
            () => routines.save(
              const Routine(
                id: 'week',
                name: 'Work week',
                entries: [
                  RoutineEntry(id: 'e-work', task: work),
                  RoutineEntry(
                    id: 'e-gym',
                    task: gym,
                    blockEntryId: 'e-work',
                    ownSchedule: Schedule(weekdays: {}, frequency: Every(60)),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tapText(tester, 'Work');
          await type(tester, 'Name', 'Job');
          removing
              ? await tapText(tester, 'Remove the usual schedule')
              : await chooseFrequency(tester, 'Every');
          await tapText(tester, 'Save');
          expect(find.textContaining(inside).hitTestable(), findsOneWidget);
          expect(textIn(tester, 'Name'), 'Job');
          expect(await stored(tester), [gym, work]);

          // Taking them out is enough.
          await tester.runAsync(() => routines.removeEntry('e-gym'));
          await tester.pumpAndSettle();
          await tapText(tester, 'Save');
          expect(find.byType(TaskForm), findsNothing);
          final job = (await stored(tester)).last;
          expect(job.name, 'Job');
          expect(job.usualSchedule?.frequency, isNot(workday.frequency));
        },
      );
    }
  }

  group('while a write is running', () {
    const question = 'Leave without saving?';

    SlowTasks slow() => SlowTasks(db);

    /// Taps [text] and stops in the middle of the write it starts.
    Future<void> startWrite(WidgetTester tester, String text) async {
      await tester.tap(find.text(text));
      await tester.pump(const Duration(milliseconds: 20));
    }

    Future<void> finishWrite(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
    }

    Future<void> cancel(WidgetTester tester) => tester.tap(find.text('Cancel'));
    Future<void> back(WidgetTester tester) => tester.binding.handlePopRoute();

    void expectLibrary() {
      expect(find.byType(TaskForm), findsNothing);
      expect(find.text(question), findsNothing);
      expect(find.text('Library').hitTestable(), findsOneWidget);
    }

    for (final (how, leave) in [('Cancel', cancel), ('back', back)]) {
      for (final name in ['Gym', 'Swimming']) {
        final what = name == 'Gym' ? 'an unchanged' : 'a changed';
        testLibrary(
          '$how waits for the save of $what task',
          library: [gym],
          repository: slow,
          (tester) async {
            await tapText(tester, 'Gym');
            if (name != 'Gym') await type(tester, 'Name', name);
            await startWrite(tester, 'Save');
            await leave(tester);
            await tester.pump(const Duration(milliseconds: 10));
            expect(find.byType(TaskForm).hitTestable(), findsOneWidget);
            expect(find.text(question), findsNothing);

            await finishWrite(tester);
            expect(tester.takeException(), isNull);
            expectLibrary();
            expect((await stored(tester)).single.name, name);
          },
        );
      }
    }

    testLibrary(
      'back waits for a deletion',
      library: [gym, english],
      repository: slow,
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Delete task');
        await startWrite(tester, 'Delete');
        await back(tester);
        await tester.pump(const Duration(milliseconds: 10));
        expect(find.byType(TaskForm), findsOneWidget);

        await finishWrite(tester);
        expectLibrary();
        expect(await stored(tester), [english]);
      },
    );

    testLibrary(
      'a page on top of the form is left alone',
      library: [gym],
      repository: slow,
      (tester) async {
        await tapText(tester, 'Gym');
        await startWrite(tester, 'Save');
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const Text('On top')),
          ),
        );
        await finishWrite(tester);
        expect(find.text('On top'), findsOneWidget);

        navigator.pop();
        await tester.pumpAndSettle();
        expectLibrary();
      },
    );

    for (final name in ['Gym', 'Swimming']) {
      for (final next in ['English', 'New task', 'Task bank']) {
        testLibrary(
          'beside the list, "$next" waits for the save of $name',
          library: [gym, english],
          size: desktop,
          repository: slow,
          (tester) async {
            await tapText(tester, 'Gym');
            await type(tester, 'Name', name);
            await startWrite(tester, 'Save');
            await tester.tap(find.text(next));
            await tester.pump(const Duration(milliseconds: 10));
            expect(textIn(tester, 'Name'), name);
            expect(find.text(question), findsNothing);

            await finishWrite(tester);
            expectLibrary();
            expect(await stored(tester), [english, gym.copyWith(name: name)]);
          },
        );
      }
    }

    for (final size in [phone, desktop]) {
      testLibrary(
        'a save that fails gives the form back at ${size.width} px',
        library: [gym],
        size: size,
        repository: () => SlowTasks(db, fails: true),
        (tester) async {
          await tapText(tester, 'Gym');
          await type(tester, 'Name', 'Swimming');
          await startWrite(tester, 'Save');
          await cancel(tester);
          await finishWrite(tester);
          expect(find.text('The task was not saved'), findsOneWidget);
          expect(find.text(question), findsNothing);
          expect(textIn(tester, 'Name'), 'Swimming');
          expect(await stored(tester), [gym]);

          await type(tester, 'Name', 'Rowing');
          await tapText(tester, 'Cancel');
          await tapText(tester, 'Leave');
          expect(find.byType(TaskForm), findsNothing);
          await tester.pumpAndSettle(const Duration(seconds: 10));
        },
      );
    }
  });

  late ScriptedTasks scripted;
  testLibrary(
    'an error in the list keeps the open form',
    size: desktop,
    repository: () => scripted = ScriptedTasks(db)..lists.add([gym]),
    (tester) async {
      await tapText(tester, 'Gym');
      await type(tester, 'Name', 'Swimming');
      scripted.lists.addError(Exception('unreadable'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Your library could not be opened'),
        findsOneWidget,
      );
      expect(textIn(tester, 'Name'), 'Swimming');

      tester.view.physicalSize = phone;
      await tester.pumpAndSettle();
      expect(textIn(tester, 'Name'), 'Swimming');
    },
  );

  group('on a wide window', () {
    testLibrary(
      'a task is edited beside the list',
      library: [gym, english],
      size: desktop,
      (tester) async {
        await tapText(tester, 'Gym');
        expect(find.text('English').hitTestable(), findsOneWidget);
        expect(textIn(tester, 'Name'), 'Gym');
        await type(tester, 'Name', 'Swimming');
        await tapText(tester, 'Save');
        expect(find.byType(TaskForm), findsNothing);
        expect(
          [for (final t in await stored(tester)) t.name],
          ['English', 'Swimming'],
        );
      },
    );

    testLibrary(
      'choosing another task asks about unsaved changes',
      library: [gym, english],
      size: desktop,
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'English');
        expect(textIn(tester, 'Name'), 'English');

        await type(tester, 'Name', 'French');
        await tapText(tester, 'Gym');
        await tapText(tester, 'Keep editing');
        expect(textIn(tester, 'Name'), 'French');

        await tapText(tester, 'New task');
        await tapText(tester, 'Leave');
        expect(textIn(tester, 'Name'), '');
        expect(await stored(tester), [english, gym]);
      },
    );

    testLibrary(
      'deleting the open task closes its form',
      library: [gym, english],
      size: desktop,
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Delete task');
        await tapText(tester, 'Delete');
        expect(find.byType(TaskForm), findsNothing);
        expect(await stored(tester), [english]);
      },
    );

    testLibrary(
      'narrowing the window keeps what was typed',
      library: [gym, english],
      size: desktop,
      (tester) async {
        await tapText(tester, 'Gym');
        await type(tester, 'Name', 'Swimming');
        tester.view.physicalSize = phone;
        await tester.pumpAndSettle();
        expect(textIn(tester, 'Name'), 'Swimming');

        // The back button closes the form, not the app.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapText(tester, 'Leave');
        expect(find.byType(TaskForm), findsNothing);
        expect(find.text('English'), findsOneWidget);
      },
    );
  });

  final long = 'Extraordinarily${'long' * 12} name';
  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 2.0),
    (const Size(900, 412), 2.0),
    (desktop, 1.0),
  ])) {
    final t = textsIn(locale.languageCode);
    final language = AppLanguage.values.singleWhere(
      (language) => language.code == locale.languageCode,
    );
    testLibrary(
      'everything is reachable at ${size.width} px and '
      '$textScale text in $locale',
      locale: locale,
      library: [
        gym.copyWith(name: long),
        english,
        for (var i = 0; i < 15; i++)
          Task(
            id: '$i',
            name: 'Task $i',
            type: TaskType.other,
            closing: Closing.optionalNote,
          ),
      ],
      routinesWithGym: 1,
      size: size,
      textScale: textScale,
      (tester) async {
        final semantics = tester.ensureSemantics();
        await expectFits(tester, names: [long]);
        await tester.scrollUntilVisible(
          find.text('Task 9'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tapText(tester, 'Task 9');
        await tapText(tester, t.cancel);
        await tester.scrollUntilVisible(
          find.text(long),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tapText(tester, long);
        await expectFits(tester, names: [long]);
        await tapText(tester, t.deleteTask);
        await expectFits(tester, names: [long]);
        await tapText(tester, t.keepIt);
        await tapText(tester, t.cancel);
        await tester.scrollUntilVisible(
          find.text(t.taskBank),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tapText(tester, t.taskBank);
        await expectFits(tester, names: [long]);
        await chooseSubject(tester, t.subjectPetsAndPlants);
        await expectFits(tester, names: [long]);
        await type(tester, t.search, 'zzz');
        await expectFits(tester, names: [long]);
        await tapText(tester, t.showEveryTask);
        await tapText(tester, taskBank(language).values.last.last.name);
        await expectFits(tester, names: [long]);
        await tapText(tester, t.cancel);
        semantics.dispose();
      },
    );

    testLibrary(
      'the empty library fits ${size.width} px and $textScale text in $locale',
      locale: locale,
      size: size,
      textScale: textScale,
      (tester) async {
        final semantics = tester.ensureSemantics();
        await expectFits(tester, names: [long]);
        await tapText(tester, t.openTaskBank);
        semantics.dispose();
      },
    );
  }

  group('a download while the form is open', () {
    Future<void> behind(
      WidgetTester tester,
      Future<void> Function() change,
    ) async {
      await tester.runAsync(change);
      await tester.pumpAndSettle();
    }

    for (final size in [phone, desktop]) {
      testLibrary(
        'keeps what was typed when the task changes, at ${size.width}',
        library: [gym],
        size: size,
        (tester) async {
          await tapText(tester, 'Gym');
          await type(tester, 'Name', 'Swimming');
          await behind(
            tester,
            () => tasks.save(gym.copyWith(name: 'Gym at noon')),
          );
          expect(textIn(tester, 'Name'), 'Swimming');
          await tapText(tester, 'Save');
          expect((await stored(tester)).single.name, 'Swimming');
        },
      );

      testLibrary(
        'follows a download in what was not touched, at ${size.width}',
        library: [gym],
        size: size,
        (tester) async {
          await tapText(tester, 'Gym');
          await tapText(tester, 'Study');
          await behind(
            tester,
            () => tasks.save(
              gym.copyWith(name: 'Gym at noon', goal: const Minutes(30)),
            ),
          );
          expect(textIn(tester, 'Name'), 'Gym at noon');
          await tapText(tester, 'Save');
          final saved = (await stored(tester)).single;
          expect(saved.name, 'Gym at noon');
          expect(saved.goal, const Minutes(30));
          expect(saved.type, TaskType.study);
        },
      );

      testLibrary(
        'offers to save as new a task deleted meanwhile, at ${size.width}',
        library: [gym],
        size: size,
        (tester) async {
          await tapText(tester, 'Gym');
          await type(tester, 'Name', 'Swimming');
          await behind(tester, () => tasks.delete('gym'));
          expect(textIn(tester, 'Name'), 'Swimming');
          await tapText(tester, 'Save');
          expect(find.text('Deleted on another device'), findsOneWidget);
          expect(
            find.textContaining('Gym was deleted on another device.'),
            findsOneWidget,
          );
          expect(
            find.textContaining('not be in the routines that Gym was in'),
            findsOneWidget,
          );

          await tapOn(tester, find.text('Cancel').last);
          expect(find.byType(TaskForm), findsOneWidget);
          expect(textIn(tester, 'Name'), 'Swimming');
          expect(await stored(tester), isEmpty);

          await tapText(tester, 'Save');
          await tapText(tester, 'Save as new');
          expect(find.byType(TaskForm), findsNothing);
          final saved = (await stored(tester)).single;
          expect(saved.name, 'Swimming');
          expect(saved.id, isNot('gym'));
          expect(saved.goal, gym.goal);
        },
      );
    }

    testLibrary(
      'saves as new what a download changed before deleting it',
      library: [gym],
      size: desktop,
      (tester) async {
        await tapText(tester, 'Gym');
        await tapText(tester, 'Study');
        await behind(
          tester,
          () => tasks.save(
            gym.copyWith(name: 'Gym at noon', goal: const Minutes(30)),
          ),
        );
        await behind(tester, () => tasks.delete('gym'));
        expect(textIn(tester, 'Name'), 'Gym at noon');
        await tapText(tester, 'Save');
        await tapText(tester, 'Save as new');
        final saved = (await stored(tester)).single;
        expect(saved.id, isNot('gym'));
        expect(saved.name, 'Gym at noon');
        expect(saved.goal, const Minutes(30));
        expect(saved.type, TaskType.study);
      },
    );

    testLibrary(
      'the question of a deleted task fits 320 px and 2x text in Spanish',
      library: [gym],
      size: const Size(320, 568),
      textScale: 2,
      locale: const Locale('es'),
      (tester) async {
        await tapText(tester, 'Gym');
        await behind(tester, () => tasks.delete('gym'));
        await tapText(tester, 'Guardar');
        await expectFits(tester);
        await tapText(tester, 'Guardar como nueva');
        expect((await stored(tester)).single.name, 'Gym');
      },
    );
  });
}
