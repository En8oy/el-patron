import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:el_patron/components/import_dialog.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/device/routine_file.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/routine_format.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/routine_screen.dart';
import 'package:el_patron/screens/routines_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';
import '../domain/routine_format_test.dart' show guideExamples;

XFile fileOf(String text) => XFile.fromData(utf8.encode(text));

/// The file of a routine called [name] with these [tasks].
String routineText(String name, List<Map<String, Object>> tasks) => jsonEncode({
  'format': 'el-patron-routine',
  'version': 1,
  'name': name,
  'tasks': tasks,
});

/// Seven tasks without a name: seven problems.
final sevenProblems = routineText('Broken', [
  for (var i = 0; i < 7; i++) <String, Object>{},
]);

/// Cannot save what is imported.
class FullRoutines extends RoutineRepository {
  FullRoutines(super.db);

  @override
  Future<void> add(Routine routine) async => throw Exception('disk full');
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

  /// The example of the guide called 'My week': 5 entries of 4 tasks.
  Future<XFile?> myWeek() async => fileOf(guideExamples[2]);

  /// Opens the list of routines, with those called [saved], where the chooser
  /// of files is [choose].
  void testImport(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    ChooseFile? choose,
    List<String> saved = const [],
    Size size = const Size(390, 844),
    double textScale = 1,
    Locale locale = const Locale('en'),
    RoutineRepository Function()? repository,
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    await tester.runAsync(() async {
      for (final (i, name) in saved.indexed) {
        await routines.save(
          Routine(id: 'saved $i', name: name, entries: const []),
        );
      }
    });
    await tester.pumpWidget(
      testApp(
        locale: locale,
        home: RoutinesScreen(
          tasks: tasks,
          routines: repository?.call() ?? routines,
          now: DateTime.now,
          chooseFile: choose ?? myWeek,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await body(tester);
    await closeApp(tester);
  });

  // The database answers in real time, which a widget test does not have.
  Future<List<Routine>> storedRoutines(WidgetTester tester) async =>
      (await tester.runAsync(() => routines.watchAll().first))!;
  Future<List<Task>> storedTasks(WidgetTester tester) async =>
      (await tester.runAsync(() => tasks.watchAll().first))!;

  Finder inDialog(String text) =>
      find.descendant(of: find.byType(ShadDialog), matching: find.text(text));
  Finder says(String text) => find.descendant(
    of: find.byType(ShadDialog),
    matching: find.textContaining(text),
  );

  testImport('imports a file and opens it', (tester) async {
    await tapOn(tester, find.text('Import'));
    expect(inDialog('Import "My week"?'), findsOneWidget);
    expect(says('5 tasks, Mon to Sat.'), findsOneWidget);
    expect(says('It is added as a new routine.'), findsOneWidget);
    expect(says('You already have'), findsNothing);
    expect(await storedRoutines(tester), isEmpty);

    await tapOn(tester, inDialog('Import'));
    expect(find.byType(RoutineScreen), findsOneWidget);
    final routine = (await storedRoutines(tester)).single;
    expect(routine.name, 'My week');
    expect(routine.entries, hasLength(5));
    expect(await storedTasks(tester), hasLength(4));
    final history = await tester.runAsync(
      () => routines.watchActivations().first,
    );
    expect(history, isEmpty);
  });

  testImport(
    'gives only the number of tasks when none has a day',
    choose: () async => fileOf(
      routineText('Later', [
        {'name': 'Read'},
      ]),
    ),
    (tester) async {
      await tapOn(tester, find.text('Import'));
      expect(says('1 task.'), findsOneWidget);
    },
  );

  testImport('cancelling the chooser does nothing', choose: () async => null, (
    tester,
  ) async {
    await tapOn(tester, find.text('Import'));
    expect(find.byType(ShadDialog), findsNothing);
    expect(find.byType(ShadToast), findsNothing);
    expect(await storedRoutines(tester), isEmpty);
  });

  testImport('cancelling the summary saves nothing', (tester) async {
    await tapOn(tester, find.text('Import'));
    await tapOn(tester, inDialog('Cancel'));
    expect(find.byType(RoutineScreen), findsNothing);
    expect(await storedRoutines(tester), isEmpty);
    expect(await storedTasks(tester), isEmpty);
  });

  testImport(
    'says when the name is taken, and still imports',
    saved: ['my WEEK'],
    (tester) async {
      await tapOn(tester, find.text('Import'));
      expect(
        says('You already have a routine with this name.'),
        findsOneWidget,
      );
      await tapOn(tester, inDialog('Import'));
      expect(await storedRoutines(tester), hasLength(2));
    },
  );

  late Completer<XFile?> open;
  testImport(
    'sees a name taken while the chooser was open',
    saved: ['Other'],
    choose: () => (open = Completer<XFile?>()).future,
    (tester) async {
      await tapOn(tester, find.text('Import'));
      await tester.runAsync(
        () => routines.save(
          const Routine(id: 'synced', name: 'My week', entries: []),
        ),
      );
      await tester.pumpAndSettle();
      open.complete(fileOf(guideExamples[2]));
      await tester.pumpAndSettle();
      expect(
        says('You already have a routine with this name.'),
        findsOneWidget,
      );
    },
  );

  testImport(
    'lists the first 5 problems and counts the rest',
    choose: () async => fileOf(sevenProblems),
    (tester) async {
      await tapOn(tester, find.text('Import'));
      expect(inDialog('This file cannot be imported'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        expect(says('tasks[$i].name: It is missing'), findsOneWidget);
      }
      expect(says('tasks[5]'), findsNothing);
      expect(says('And 2 more problems.'), findsOneWidget);
      await tapOn(tester, inDialog('Close'));
      expect(find.byType(ShadDialog), findsNothing);
      expect(await storedRoutines(tester), isEmpty);
    },
  );

  for (final (issue, text, why) in [
    ('notJson', 'not json', 'It is not a valid JSON file'),
    ('notARoutine', '{}', 'It is not a routine of El Patrón'),
    (
      'newerVersion',
      '{"format": "el-patron-routine", "version": 2}',
      'It needs a newer version of the app. Update it and try again',
    ),
    ('tooLarge', ' ' * (maxRoutineBytes + 1), 'It is larger than 1 MB'),
  ]) {
    testImport(
      'says only why, without places, for the whole file: $issue',
      choose: () async => fileOf(text),
      (tester) async {
        await tapOn(tester, find.text('Import'));
        expect(inDialog(why), findsOneWidget);
      },
    );
  }

  testImport(
    'says how a time is written',
    choose: () async => fileOf(
      routineText('Early', [
        {
          'name': 'Run',
          'schedule': {
            'days': ['mon'],
            'times': ['8:00'],
          },
        },
      ]),
    ),
    (tester) async {
      await tapOn(tester, find.text('Import'));
      expect(
        says(
          'tasks[0].schedule.times[0]: The value, or how it is written, is not '
          'valid. Times go as 08:00',
        ),
        findsOneWidget,
      );
    },
  );

  testImport(
    'counts every problem beyond the 100 that are kept',
    choose: () async => fileOf(
      routineText('Broken', List.filled(150, const <String, Object>{})),
    ),
    (tester) async {
      await tapOn(tester, find.text('Import'));
      expect(says('And 145 more problems.'), findsOneWidget);
    },
  );

  var chosen = 0;
  testImport(
    'says when the file cannot be opened',
    choose: () async {
      if (chosen++ == 0) throw PlatformException(code: 'unreadable');
      return myWeek();
    },
    (tester) async {
      await tapOn(tester, find.text('Import'));
      expect(find.text('The file could not be opened'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 10));
      await tapOn(tester, find.text('Import'));
      expect(inDialog('Import "My week"?'), findsOneWidget);
    },
  );

  testImport(
    'says when it cannot be saved',
    repository: () => FullRoutines(db),
    (tester) async {
      await tapOn(tester, find.text('Import'));
      await tapOn(tester, inDialog('Import'));
      expect(find.text('The routine was not imported'), findsOneWidget);
      expect(find.byType(RoutineScreen), findsNothing);
      expect(await storedRoutines(tester), isEmpty);
      await tester.pumpAndSettle(const Duration(seconds: 10));
    },
  );

  late Completer<XFile?> chooser;
  testImport(
    'shows nothing when the page closed meanwhile',
    choose: () => (chooser = Completer<XFile?>()).future,
    (tester) async {
      await tapOn(tester, find.text('Import'));
      await closeApp(tester);
      chooser.complete(fileOf(guideExamples[2]));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(await storedRoutines(tester), isEmpty);
    },
  );

  final longName = 'a' * 200;
  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 2.0),
  ])) {
    final t = textsIn(locale.languageCode);
    var files = 0;
    testImport(
      'everything is reachable at ${size.width} px and $textScale text in '
      '$locale',
      size: size,
      textScale: textScale,
      locale: locale,
      saved: [longName],
      choose: () async => fileOf(
        files++ == 0
            ? routineText(longName, [
                {'name': 'Read'},
              ])
            : sevenProblems,
      ),
      (tester) async {
        final semantics = tester.ensureSemantics();
        await tapOn(tester, find.text(t.importRoutine));
        expect(says(t.importNameTaken), findsOneWidget);
        await expectReachableControls(tester);
        await tapOn(tester, inDialog(t.cancel));

        await tapOn(tester, find.text(t.importRoutine));
        expect(says(t.moreProblems(2)), findsOneWidget);
        await expectReachableControls(tester);
        await tapOn(tester, inDialog(t.close));
        expect(find.byType(ShadDialog), findsNothing);

        files = 0;
        await tapOn(tester, find.text(t.importRoutine));
        await tapOn(tester, inDialog(t.importRoutine));
        expect(find.byType(RoutineScreen), findsOneWidget);
        semantics.dispose();
      },
    );
  }

  test('every issue has its own text', () {
    for (final language in ['en', 'es']) {
      final t = textsIn(language);
      final texts = {
        for (final issue in FormatIssue.values) issueText(issue, t),
      };
      expect(texts, hasLength(FormatIssue.values.length), reason: language);
    }
  });
}
