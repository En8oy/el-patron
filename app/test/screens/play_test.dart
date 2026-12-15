import 'dart:async';

import 'package:drift/native.dart';
import 'package:el_patron/components/playing_text.dart';
import 'package:el_patron/components/problem_notice.dart';
import 'package:el_patron/components/tag.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/activation.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:el_patron/screens/routine_screen.dart';
import 'package:el_patron/screens/routines_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';

const phone = Size(390, 844);
const desktop = Size(1200, 800);
const week = Routine(id: 'week', name: 'Work week', entries: []);
const trip = Routine(id: 'trip', name: 'Vacation', entries: []);

const untilChanged = 'Until I change it';
const untilDay = 'Until a day I choose';
const chooseDay = 'Choose a day';

/// Keeps writes waiting until [finish].
class HeldRoutines extends RoutineRepository {
  HeldRoutines(super.db, {super.now});

  final _gate = Completer<void>();

  void finish({bool failing = false}) =>
      failing ? _gate.completeError(Exception('disk full')) : _gate.complete();

  @override
  Future<void> play(String routineId, {DateTime? until}) async {
    await _gate.future;
    await super.play(routineId, until: until);
  }

  @override
  Future<void> pause() async {
    await _gate.future;
    await super.pause();
  }

  @override
  Future<void> update(
    String id,
    Routine Function(Routine latest) change, {
    Future<void> Function()? afterwards,
  }) async {
    await _gate.future;
    await super.update(id, change, afterwards: afterwards);
  }
}

/// Reads what plays normally until [fail].
class UnreadableRoutines extends RoutineRepository {
  UnreadableRoutines(super.db, {super.now});

  final _open = <StreamController<List<Activation>>>[];

  void fail() {
    for (final stream in _open) {
      stream.addError(Exception('unreadable'));
    }
  }

  @override
  Stream<List<Activation>> watchActivations() {
    final stream = StreamController<List<Activation>>();
    final source = super.watchActivations().listen(stream.add);
    stream.onCancel = source.cancel;
    _open.add(stream);
    return stream.stream;
  }
}

void main() {
  setUpAll(loadTitleFont);

  late AppDatabase db;
  late RoutineRepository routines;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    // Tuesday.
    now = DateTime(2026, 12, 15, 11, 5);
    routines = RoutineRepository(db, now: () => now);
  });
  tearDown(() => db.close());

  void testRoutines(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    List<Routine> saved = const [week, trip],
    String? playing,
    Size size = phone,
    double textScale = 1,
    Locale locale = const Locale('en'),
    RoutineRepository Function()? repository,
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    final opened = now;
    now = DateTime(2026, 12);
    await tester.runAsync(() async {
      for (final routine in saved) {
        await routines.save(routine);
      }
      if (playing != null) await routines.play(playing);
    });
    now = opened;
    await tester.pumpWidget(
      testApp(
        locale: locale,
        home: RoutinesScreen(
          tasks: TaskRepository(db),
          routines: repository?.call() ?? routines,
          now: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await body(tester);
    // Closing the streams of the database takes one more frame.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  // The database answers in real time, which a widget test does not have.
  Future<Activation?> active(WidgetTester tester) async => activeAt(
    (await tester.runAsync(() => routines.watchActivations().first))!,
    now,
  );

  Future<void> behind(
    WidgetTester tester,
    Future<void> Function() change,
  ) async {
    await tester.runAsync(change);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tapOn(tester, find.text(text));
  Finder inDialog(String text) =>
      find.descendant(of: find.byType(ShadDialog), matching: find.text(text));
  Finder called(String name) =>
      find.byWidgetPredicate((w) => w is Text && w.semanticsLabel == name);

  Future<void> openPlay(WidgetTester tester, String name) =>
      tapOn(tester, called('Play $name'));
  Future<void> play(WidgetTester tester) => tapOn(tester, inDialog('Play'));

  testRoutines('plays from the list until changed', (tester) async {
    expect(find.byType(Tag), findsNothing);
    await openPlay(tester, 'Work week');
    expect(await active(tester), isNull);
    await play(tester);

    final activation = (await active(tester))!;
    expect(activation.routineId, 'week');
    expect(activation.until, isNull);
    expect(find.byType(ShadDialog), findsNothing);
  });

  testRoutines(
    'marks the one that plays, which can be paused',
    playing: 'trip',
    (tester) async {
      expect(find.widgetWithText(Tag, 'Playing'), findsOneWidget);
      expect(find.text('No tasks yet. Until you change it.'), findsOneWidget);
      expect(called('Play Vacation'), findsNothing);
      expect(called('Pause Work week'), findsNothing);

      await tapOn(tester, called('Pause Vacation'));
      expect((await active(tester))!.routineId, isNull);
      expect(find.byType(Tag), findsNothing);
      expect(called('Play Vacation'), findsOneWidget);
    },
  );

  testRoutines('playing another one replaces it', playing: 'week', (
    tester,
  ) async {
    await openPlay(tester, 'Vacation');
    await play(tester);
    expect((await active(tester))!.routineId, 'trip');
    expect(called('Pause Vacation'), findsOneWidget);
    expect(called('Play Work week'), findsOneWidget);
  });

  testRoutines('plays through a day, and says what returns', playing: 'week', (
    tester,
  ) async {
    await openPlay(tester, 'Vacation');
    expect(find.text('Last day'), findsNothing);
    await tapText(tester, untilDay);

    // A day is needed.
    await play(tester);
    expect(inDialog('Choose the last day'), findsOneWidget);
    expect((await active(tester))!.routineId, 'week');

    await tapText(tester, chooseDay);
    expect(find.text('December 2026'), findsOneWidget);
    await tapText(tester, '18');
    expect(find.text('December 2026'), findsNothing);
    expect(inDialog('Friday, December 18'), findsOneWidget);
    expect(find.byType(ProblemNotice), findsNothing);
    await play(tester);

    final activation = (await active(tester))!;
    expect(activation.routineId, 'trip');
    expect(activation.until, DateTime(2026, 12, 18));
    expect(
      find.text(
        'No tasks yet. Until Friday, December 18. Then Work week returns.',
      ),
      findsOneWidget,
    );

    now = DateTime(2026, 12, 19);
    await tester.pump(const Duration(minutes: 1));
    expect(called('Pause Work week'), findsOneWidget);
  });

  testRoutines('the last day can be today or in another month, never past', (
    tester,
  ) async {
    await openPlay(tester, 'Vacation');
    await tapText(tester, untilDay);
    await tapText(tester, chooseDay);
    await tester.tap(find.text('14'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Monday, December 14'), findsNothing);
    await tapText(tester, '15');
    expect(inDialog('Tuesday, December 15'), findsOneWidget);

    await tapText(tester, 'Tuesday, December 15');
    await tapOn(tester, find.bySemanticsLabel('Next month'));
    await tapOn(tester, find.bySemanticsLabel('Next month'));
    expect(find.text('February 2027'), findsOneWidget);
    await tapOn(tester, find.bySemanticsLabel('Previous month'));
    await tapText(tester, '6');
    expect(inDialog('Wednesday, January 6, 2027'), findsOneWidget);
    await play(tester);
    expect((await active(tester))!.until, DateTime(2027, 1, 6));
  });

  testRoutines('a day that ends while choosing is refused', (tester) async {
    await openPlay(tester, 'Vacation');
    await tapText(tester, untilDay);
    await tapText(tester, chooseDay);
    await tapText(tester, '15');
    now = DateTime(2026, 12, 16, 0, 1);
    await play(tester);
    expect(inDialog('That day is over. Choose another'), findsOneWidget);
    expect(await active(tester), isNull);
  });

  testRoutines('cancelling plays nothing', playing: 'week', (tester) async {
    await openPlay(tester, 'Vacation');
    await tapText(tester, 'Cancel');
    expect((await active(tester))!.routineId, 'week');
  });

  group('deleting', () {
    Future<void> askToDelete(WidgetTester tester, String name) =>
        tapOn(tester, find.bySemanticsLabel('Delete $name'));
    Finder says(String text) => find.descendant(
      of: find.byType(ShadDialog),
      matching: find.textContaining(text),
    );
    const isPlaying = 'Vacation is playing.';
    const untilFriday = 'no routine plays until the end of Friday, December 18';

    /// Plays [id] from a day of December on.
    Future<void> playFrom(int day, String id, {DateTime? until}) async {
      final opened = now;
      now = DateTime(2026, 12, day);
      await routines.play(id, until: until);
      now = opened;
    }

    testRoutines('one that does not play says nothing about playing', (
      tester,
    ) async {
      await askToDelete(tester, 'Vacation');
      expect(says('playing'), findsNothing);
      expect(says('no routine plays'), findsNothing);
    }, playing: 'week');

    testRoutines('the one that plays says that then nothing does', (
      tester,
    ) async {
      await askToDelete(tester, 'Vacation');
      expect(says(isPlaying), findsOneWidget);
      expect(says('Without it, no routine plays.'), findsOneWidget);
      expect(says('Its tasks stay in your library.'), findsOneWidget);

      await tapOn(tester, inDialog('Delete'));
      expect((await active(tester))!.routineId, isNull);
      expect(find.byType(Tag), findsNothing);
    }, playing: 'trip');

    testRoutines('one with a last day says when the earlier one returns', (
      tester,
    ) async {
      await behind(
        tester,
        () => playFrom(14, 'trip', until: DateTime(2026, 12, 18)),
      );
      await askToDelete(tester, 'Vacation');
      expect(says(isPlaying), findsOneWidget);
      expect(says('$untilFriday. Then Work week returns.'), findsOneWidget);

      await tapOn(tester, inDialog('Delete'));
      now = DateTime(2026, 12, 18, 23, 59);
      expect((await active(tester))!.routineId, isNull);
      now = DateTime(2026, 12, 19);
      expect((await active(tester))!.routineId, 'week');
    }, playing: 'week');

    testRoutines('one with a last day says when nothing returns', (
      tester,
    ) async {
      await behind(
        tester,
        () => playFrom(14, 'trip', until: DateTime(2026, 12, 18)),
      );
      await askToDelete(tester, 'Vacation');
      expect(says('Without it, no routine plays.'), findsOneWidget);
      expect(says('returns'), findsNothing);
    });

    testRoutines('one played twice counts until its later last day', (
      tester,
    ) async {
      for (final (from, until) in [(13, 18), (14, 16)]) {
        await behind(
          tester,
          () => playFrom(from, 'trip', until: DateTime(2026, 12, until)),
        );
      }
      await askToDelete(tester, 'Vacation');
      expect(says('$untilFriday. Then Work week returns.'), findsOneWidget);

      await tapOn(tester, inDialog('Delete'));
      now = DateTime(2026, 12, 17);
      expect((await active(tester))!.routineId, isNull);
      now = DateTime(2026, 12, 19);
      expect((await active(tester))!.routineId, 'week');
    }, playing: 'week');
  });

  testRoutines('playing one deleted meanwhile says so', playing: 'week', (
    tester,
  ) async {
    await openPlay(tester, 'Vacation');
    await behind(tester, () => routines.delete('trip'));
    await play(tester);
    expect(find.text('The routine was not played'), findsOneWidget);
    expect(find.text('This routine no longer exists.'), findsOneWidget);
    expect((await active(tester))!.routineId, 'week');
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  testRoutines('plays and pauses from its own screen', playing: 'week', (
    tester,
  ) async {
    await tapText(tester, 'Vacation');
    expect(find.byType(RoutineScreen), findsOneWidget);
    expect(find.text('Pause'), findsNothing);
    await tapText(tester, 'Play');
    await play(tester);
    expect((await active(tester))!.routineId, 'trip');
    expect(find.text('Playing'), findsOneWidget);
    expect(find.text('Until you change it.'), findsOneWidget);

    await tapText(tester, 'Pause');
    expect((await active(tester))!.routineId, isNull);
    expect(find.text('Playing'), findsNothing);
    expect(find.text('Play'), findsOneWidget);
  });

  group('the screen of a routine stays during', () {
    Future<void> tapPause(WidgetTester tester) => tapText(tester, 'Pause');
    Future<void> tapPlay(WidgetTester tester) async {
      await tapText(tester, 'Play');
      await play(tester);
    }

    Future<void> rename(WidgetTester tester) async {
      await tapText(tester, 'Rename');
      await type(tester, 'Name', 'Holidays');
      await tapOn(tester, inDialog('Rename'));
    }

    Future<void> backButton(WidgetTester tester) => tapText(tester, 'Back');
    Future<void> systemBack(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    for (final (how, back) in [
      ('the Back button', backButton),
      ('the system back', systemBack),
    ]) {
      for (final (what, start, playing, failing, after) in [
        ('a pause', tapPause, 'trip', false, 'Play'),
        ('a pause that fails', tapPause, 'trip', true, 'Pause'),
        ('a play', tapPlay, 'week', false, 'Pause'),
        ('a play that fails', tapPlay, 'week', true, 'Play'),
        ('a rename', rename, 'trip', false, 'Holidays'),
      ]) {
        late HeldRoutines held;
        testRoutines(
          '$what, against $how',
          playing: playing,
          repository: () => held = HeldRoutines(db, now: () => now),
          (tester) async {
            await tapText(tester, 'Vacation');
            await start(tester);
            await back(tester);
            expect(find.byType(RoutineScreen), findsOneWidget);

            held.finish(failing: failing);
            await tester.pumpAndSettle();
            expect(find.byType(RoutineScreen), findsOneWidget);
            expect(find.text(after), findsOneWidget);
            expect(
              find.text('Nothing is lost. Try again.'),
              failing ? findsOneWidget : findsNothing,
            );
            await tester.pumpAndSettle(const Duration(seconds: 10));

            await back(tester);
            expect(find.byType(RoutineScreen), findsNothing);
          },
        );
      }
    }
  });

  late UnreadableRoutines unreadable;
  testRoutines(
    'the screen of a routine says that what plays could not be read',
    playing: 'trip',
    repository: () => unreadable = UnreadableRoutines(db, now: () => now),
    (tester) async {
      await tapText(tester, 'Vacation');
      unreadable.fail();
      await tester.pumpAndSettle();
      expect(find.byType(RoutineScreen), findsOneWidget);
      expect(
        find.textContaining('What is playing could not be read'),
        findsOneWidget,
      );
      expect(find.text('Play'), findsNothing);
      expect(find.text('Pause'), findsNothing);
      // The routine itself can still be seen and changed.
      expect(find.text('Add a task'), findsOneWidget);
    },
  );

  final longName = 'Extraordinarily${'long' * 12} name';
  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 2.0),
    (const Size(844, 390), 1.0),
    (const Size(900, 412), 2.0),
    (desktop, 1.0),
  ])) {
    final t = textsIn(locale.languageCode);
    testRoutines(
      'everything is reachable at ${size.width} px and '
      '$textScale text in $locale',
      locale: locale,
      saved: [
        week,
        trip.copyWith(name: longName),
      ],
      playing: 'trip',
      size: size,
      textScale: textScale,
      (tester) async {
        final semantics = tester.ensureSemantics();
        await expectFits(tester, names: [longName]);
        await tapOn(tester, called(t.pauseRoutine(longName)));
        await tapOn(tester, called(t.playRoutine(longName)));
        await tapText(tester, t.untilADay);
        await expectFits(tester, names: [longName]);
        await tapText(tester, t.chooseADay);
        await expectFits(tester, names: [longName]);
        // May 2027 takes six weeks, the tallest a month gets.
        for (var month = 0; month < 5; month++) {
          await tapOn(tester, find.bySemanticsLabel(t.nextMonth));
        }
        final last = find.text('31');
        final button = tester.getRect(
          find.ancestor(of: last, matching: find.byType(ShadButton)),
        );
        expect(button.size, const Size(44, 44));
        expect(
          (Offset.zero & size).expandToInclude(button),
          Offset.zero & size,
        );
        await tapOn(tester, last);
        final lastDay = dayText(DateTime(2027, 5, 31), now: now, t: t);
        expect(inDialog(lastDay.capitalized), findsOneWidget);
        await tapOn(tester, inDialog(t.play));
        await expectFits(tester, names: [longName]);
        await tapOn(tester, find.text(longName));
        await expectFits(tester, names: [longName]);
        await tapText(tester, t.back);
        await tapOn(tester, find.bySemanticsLabel(t.deleteNamed(longName)));
        await expectFits(tester, names: [longName]);
        expect(
          find.textContaining(t.deletingPlaying(longName)),
          findsOneWidget,
        );
        await tapText(tester, t.keepIt);
        semantics.dispose();
      },
    );
  }
}
