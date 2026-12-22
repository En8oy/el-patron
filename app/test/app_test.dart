import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:el_patron/components/plan_row.dart';
import 'package:el_patron/components/task_form.dart';
import 'package:el_patron/components/heading.dart';
import 'package:el_patron/components/screen_band.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/library_screen.dart';
import 'package:el_patron/screens/routine_screen.dart';
import 'package:el_patron/screens/routines_screen.dart';
import 'package:el_patron/screens/settings_screen.dart';
import 'package:el_patron/screens/today_screen.dart';
import 'package:flutter/services.dart';
import 'package:el_patron/theme.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'components/harness.dart';
import 'screens/signed_in_app.dart';

const phone = Size(390, 844);
const desktop = Size(1200, 800);
const leaveQuestion = 'Leave without saving?';

const gym = Task(
  id: 'gym',
  name: 'Gym',
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: Schedule(
    weekdays: {1, 2, 3, 4, 5},
    frequency: ExactTimes([ClockTime(18, 0)]),
  ),
);
const week = Routine(
  id: 'week',
  name: 'Work week',
  entries: [RoutineEntry(id: 'e-gym', task: gym)],
);

void main() {
  setUpAll(() async {
    await loadTitleFont();
    await loadBodyFont();
  });

  late AppDatabase db;
  late TaskRepository tasks;
  late RoutineRepository routines;
  // Tuesday.
  final now = DateTime(2026, 12, 15, 11, 5);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tasks = TaskRepository(db);
    routines = RoutineRepository(db, now: () => now);
  });
  tearDown(() => db.close());

  void testWholeApp(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    bool withWeek = true,
    List<Task> library = const [],
    Size size = phone,
    double textScale = 1,
    Locale locale = const Locale('en'),
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.runAsync(() async {
      if (withWeek) {
        await tasks.save(gym);
        await routines.save(week);
      }
      for (final task in library) {
        await tasks.save(task);
      }
    });
    await tester.pumpWidget(signedInApp(db, now: () => now));
    await tester.pumpAndSettle();
    await body(tester);
    // Closing the streams of the database takes one more frame.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  Future<void> tapText(WidgetTester tester, String text) =>
      tapOn(tester, find.text(text));

  /// The item of the navigation bar called [name].
  Finder item(String name) =>
      find.byKey(ValueKey('go to ${name.toLowerCase()}'));
  Future<void> goTo(WidgetTester tester, String name) =>
      tapOn(tester, item(name));
  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// Which section is shown, and marked as the current one.
  void expectSection(WidgetTester tester, Type screen, String name) {
    expect(find.byType(screen), findsOneWidget);
    for (final other in ['Today', 'Routines', 'Library', 'Settings']) {
      expect(
        tester.getSemantics(item(other)),
        isSemantics(
          label: other,
          isButton: true,
          isSelected: other == name,
          hasTapAction: true,
        ),
      );
    }
  }

  testWholeApp(
    'create a task from the bank, add it to a routine, play it, see it today',
    withWeek: false,
    (tester) async {
      await goTo(tester, 'Library');
      await tapText(tester, 'Open the task bank');
      await tapText(tester, 'Read');
      await type(tester, 'Name', 'Read a novel');
      await tapText(tester, 'Save');

      await goTo(tester, 'Routines');
      await tapText(tester, 'Create a routine');
      await type(tester, 'Name', 'Vacation');
      await tapText(tester, 'Create');
      await tapText(tester, 'Add a task');
      await tapText(tester, 'Read a novel');
      await tapText(tester, 'Save');
      await tapText(tester, 'Play');
      await tapOn(
        tester,
        find.descendant(
          of: find.byType(ShadDialog),
          matching: find.text('Play'),
        ),
      );
      await tapText(tester, 'Back');

      await goTo(tester, 'Today');
      expect(find.text('Vacation is playing'), findsOneWidget);
      expect(find.widgetWithText(PlanRow, 'Read a novel'), findsOneWidget);
    },
  );

  for (final size in [phone, desktop]) {
    testWholeApp('moves between the sections at ${size.width} px', size: size, (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      expectSection(tester, TodayScreen, 'Today');
      await tapText(tester, 'Choose a routine');
      expectSection(tester, RoutinesScreen, 'Routines');
      expect(find.text('Back'), findsNothing);
      await goTo(tester, 'Library');
      expectSection(tester, LibraryScreen, 'Library');
      await goTo(tester, 'Settings');
      expectSection(tester, SettingsScreen, 'Settings');
      await goTo(tester, 'Today');
      expectSection(tester, TodayScreen, 'Today');
      semantics.dispose();
    });
  }

  testWholeApp('the bar is at the bottom on phones and at the side when wide', (
    tester,
  ) async {
    Rect bar() => tester.getRect(item('Today'));
    expect(bar().top, greaterThan(700));
    tester.view.physicalSize = const Size(899, 800);
    await tester.pumpAndSettle();
    expect(bar().top, greaterThan(700));

    await goTo(tester, 'Library');
    tester.view.physicalSize = const Size(900, 800);
    await tester.pumpAndSettle();
    expect(bar().top, lessThan(100));
    expect(bar().right, lessThan(240));
    expect(tester.getRect(item('Library')).top, greaterThan(bar().bottom - 1));
    // Still in the same place.
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWholeApp(
    'switching keeps the place in each section',
    library: [
      for (var i = 10; i < 40; i++)
        Task(
          id: '$i',
          name: 'Task $i',
          type: TaskType.other,
          closing: Closing.optionalNote,
        ),
    ],
    (tester) async {
      await goTo(tester, 'Library');
      await tester.drag(find.text('Task 12'), const Offset(0, -600));
      await tester.pumpAndSettle();
      final place = tester.getTopLeft(find.text('Task 20'));
      await goTo(tester, 'Routines');
      expect(find.text('Task 20'), findsNothing);
      await goTo(tester, 'Library');
      expect(tester.getTopLeft(find.text('Task 20')), place);
    },
  );

  testWholeApp('leaving an open form asks about its changes', size: desktop, (
    tester,
  ) async {
    await goTo(tester, 'Library');
    await tapText(tester, 'Gym');
    await type(tester, 'Name', 'Swimming');
    await goTo(tester, 'Routines');
    expect(find.text(leaveQuestion), findsOneWidget);
    await tapText(tester, 'Keep editing');
    expect(textIn(tester, 'Name'), 'Swimming');
    expect(find.byType(LibraryScreen), findsOneWidget);

    await goTo(tester, 'Routines');
    await tapText(tester, 'Leave');
    expect(find.byType(RoutinesScreen), findsOneWidget);
    // An old copy left open could undo a change made from a routine.
    await goTo(tester, 'Library');
    expect(find.byType(TaskForm), findsNothing);

    // Without changes there is nothing to ask.
    await tapText(tester, 'Gym');
    await goTo(tester, 'Today');
    expect(find.byType(TodayScreen), findsOneWidget);
  });

  testWidgets('nothing leaves during a write', (tester) async {
    setView(tester, size: desktop);
    final slow = SlowExecutor(NativeDatabase.memory());
    await tester.runAsync(() async {
      await db.close();
      db = AppDatabase(slow);
      await TaskRepository(db).save(gym);
    });
    await tester.pumpWidget(signedInApp(db, now: () => now));
    await tester.pumpAndSettle();
    await goTo(tester, 'Library');
    await tapText(tester, 'Gym');
    await type(tester, 'Name', 'Swimming');

    slow.hold();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.tap(item('Today'));
    await tester.pump();
    await back(tester);
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(textIn(tester, 'Name'), 'Swimming');
    expect(find.text(leaveQuestion), findsNothing);

    slow.release();
    await tester.pumpAndSettle();
    expect(find.byType(TaskForm), findsNothing);
    await goTo(tester, 'Today');
    expect(find.byType(TodayScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  group('the back button', () {
    /// Whether the app asked the system to close it.
    Future<bool> closes(WidgetTester tester) async {
      var closed = false;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemNavigator.pop') closed = true;
        return null;
      });
      await back(tester);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      return closed;
    }

    testWholeApp('goes to Today first, and then closes the app', (
      tester,
    ) async {
      await goTo(tester, 'Settings');
      expect(await closes(tester), isFalse);
      expect(find.byType(TodayScreen), findsOneWidget);
      await goTo(tester, 'Routines');
      await tapText(tester, 'Work week');
      expect(await closes(tester), isFalse);
      expect(find.byType(RoutineScreen), findsNothing);
      expect(find.byType(RoutinesScreen), findsOneWidget);
      expect(await closes(tester), isFalse);
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(await closes(tester), isTrue);
    });

    testWholeApp(
      'closes a form beside the library before that',
      size: desktop,
      (tester) async {
        await goTo(tester, 'Library');
        await tapText(tester, 'Gym');
        await type(tester, 'Name', 'Swimming');
        await back(tester);
        expect(find.text(leaveQuestion), findsOneWidget);
        await tapText(tester, 'Leave');
        expect(find.byType(TaskForm), findsNothing);
        expect(find.byType(LibraryScreen), findsOneWidget);
        await back(tester);
        expect(find.byType(TodayScreen), findsOneWidget);
      },
    );
  });

  // Looks whose band and ground take different icons.
  for (final (mode, look, overBand, overGround) in const [
    (
      Brightness.light,
      Look(style: PatronStyle.pixel),
      Brightness.light,
      Brightness.dark,
    ),
    (
      Brightness.dark,
      Look(main: PatronColor.yellow),
      Brightness.dark,
      Brightness.light,
    ),
  ]) {
    testWholeApp('the status bar icons suit what is behind them in $mode', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = mode;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.view.padding = const FakeViewPadding(top: 32);
      final settings = SettingsRepository(db);
      await tester.runAsync(() => settings.setStyle(look.style));
      await tester.pumpAndSettle();
      await tester.runAsync(() => settings.setMainColor(look.main));
      await tester.pumpAndSettle();
      Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;

      await goTo(tester, 'Settings');
      expect(icons(), overBand);
      final page = find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(page, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.byType(ScreenBand)).dy, lessThan(0));
      expect(icons(), overGround);
      await tester.drag(page, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(icons(), overBand);
    });
  }

  testWidgets('says so when the database cannot be opened', (tester) async {
    setView(tester);
    await tester.runAsync(db.close);
    // Never closed: it never opened.
    final broken = AppDatabase(LazyDatabase(() => throw Exception('no disk')));
    await tester.pumpWidget(signedInApp(broken, now: () => now));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Your tasks could not be opened'),
      findsOneWidget,
    );
    await goTo(tester, 'Routines');
    expect(
      find.textContaining('Your routines could not be opened'),
      findsOneWidget,
    );
    await goTo(tester, 'Library');
    expect(
      find.textContaining('Your library could not be opened'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  // Not the icons, which are drawn as text too.
  final buttonTexts = find.descendant(
    of: find.byType(ShadButton),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is RichText && widget.text.style?.fontFamily == 'Archivo',
    ),
  );
  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(900, 412), 2.0),
    (desktop, 1.0),
  ])) {
    final t = textsIn(locale.languageCode);
    final longName = 'Extraordinarily${'long' * 12} name';
    testWholeApp(
      'every section is reachable at ${size.width} px and '
      '$textScale text in $locale',
      locale: locale,
      library: [gym.copyWith(name: longName)],
      size: size,
      textScale: textScale,
      (tester) async {
        final semantics = tester.ensureSemantics();
        for (final name in ['Routines', 'Library', 'Settings', 'Today']) {
          await goTo(tester, name);
          await expectFits(tester, names: [longName]);
          expectWholeWords(tester, buttonTexts, names: [longName]);
        }
        await goTo(tester, 'Library');
        await tapText(tester, longName);
        await expectFits(tester, names: [longName]);
        expectWholeWords(tester, buttonTexts, names: [longName]);
        await tapText(tester, t.cancel);
        semantics.dispose();
      },
    );
  }

  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 2.0),
    (const Size(360, 740), 2.0),
    (phone, 2.0),
    (const Size(1280, 800), 2.0),
  ])) {
    final t = textsIn(locale.languageCode);
    testWholeApp(
      'titles grow as much as their words let them at ${size.width} px in '
      '$locale',
      locale: locale,
      withWeek: false,
      size: size,
      textScale: textScale,
      (tester) async {
        final theme = patronTheme(Brightness.light).textTheme;
        double growth(Finder text) =>
            tester.renderObject<RenderParagraph>(text).textScaler.scale(1);

        final semantics = tester.ensureSemantics();
        await goTo(tester, 'Library');
        final inBar = find.descendant(
          of: item('Library'),
          matching: find.text(t.library),
        );
        final title = find.descendant(
          of: find.byType(ScreenBand),
          matching: find.text(t.library),
        );
        if (size.width > 320) {
          expect(growth(title), 1.4);
          // Four names share the bottom bar.
          expect(
            growth(inBar),
            size.width < 900 ? greaterThan(1.15) : equals(1.8),
          );
        }
        await expectFits(tester);
        expectWholeWords(tester, buttonTexts);

        await tapText(tester, t.openTaskBank);
        final headings = find.descendant(
          of: find.byType(Heading),
          matching: find.byType(RichText),
        );
        for (final text in [
          find.descendant(of: find.byType(ScreenBand), matching: titleTexts),
          headings,
        ].expand(tester.renderObjectList<RenderParagraph>)) {
          expect(
            text.textScaler.scale(text.text.style!.fontSize!),
            greaterThan(theme.p.fontSize! * textScale),
            reason: text.text.toPlainText(),
          );
        }
        if (size.width >= 390) expect(growth(headings.first), 2);
        await expectFits(tester);
        semantics.dispose();
      },
    );
  }
}

/// Keeps writes waiting between [hold] and [release].
class SlowExecutor extends LazyDatabase {
  SlowExecutor(QueryExecutor inner) : super(() => inner);

  Completer<void>? _gate;

  void hold() => _gate = Completer();
  void release() => _gate!.complete();

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) async {
    await _gate?.future;
    return super.ensureOpen(user);
  }
}
