import 'package:el_patron/components/problem_notice.dart';
import 'package:el_patron/components/schedule_editor.dart';
import 'package:el_patron/components/task_form.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'harness.dart';

const evenings = Schedule(
  weekdays: {1, 3, 5},
  frequency: ExactTimes([ClockTime(19, 0)]),
  reminderMinutes: 10,
);

const gym = Task(
  id: 'gym',
  name: 'Gym',
  type: TaskType.exercise,
  closing: Closing.optionalNote,
  goal: Minutes(45),
  messages: ['Move', 'Now'],
  steps: ['Warm up', 'Lift'],
  usualSchedule: evenings,
);

/// Opens the form as a page over one that says Home, and returns the list of
/// tasks it saves.
Future<List<Task>> pumpForm(
  WidgetTester tester, {
  Task? initial,
  Size size = const Size(390, 844),
  double textScale = 1,
  Locale locale = const Locale('en'),
}) async {
  setView(tester, size: size, textScale: textScale);
  final saved = <Task>[];
  await tester.pumpWidget(testApp(locale: locale, home: const Text('Home')));
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: TaskForm(initial: initial, onSave: saved.add),
          ),
        ),
      );
  await tester.pumpAndSettle();
  return saved;
}

Future<void> tapText(WidgetTester tester, String text) =>
    tapOn(tester, find.text(text));

Future<void> save(WidgetTester tester) => tapText(tester, 'Save');

/// Whether the choice called [label] is the selected one of its group.
bool isChosen(WidgetTester tester, String label) => tester
    .widget<ShadToggle>(
      find.ancestor(of: find.text(label), matching: find.byType(ShadToggle)),
    )
    .value;

/// [finder] is on the screen and nothing covers it.
void expectInView(Finder finder) =>
    expect(finder.hitTestable(), findsOneWidget);

void main() {
  setUpAll(loadTitleFont);

  testWidgets('saving an unchanged task returns an equal task', (tester) async {
    final saved = await pumpForm(tester, initial: gym);
    await save(tester);
    expect(saved, [gym]);
  });

  testWidgets('a new task gets every field and an id', (tester) async {
    final saved = await pumpForm(tester);
    await type(tester, 'Name', '  English ');
    await tapText(tester, 'Study');
    await tapText(tester, 'Minutes');
    await type(tester, 'Minutes each time', '30');
    await tapText(tester, 'Add a message');
    await type(tester, 'Message 1', ' Speak up ');
    await tapText(tester, 'Add a step');
    await type(tester, 'Step 1', 'Read aloud');
    await tapText(tester, 'Add a step');
    await type(tester, 'Step 2', 'Write');
    await tapText(tester, 'Add a usual schedule');
    await tapOn(tester, find.bySemanticsLabel('Saturday'));
    await save(tester);

    final task = saved.single;
    expect(task.id, isNotEmpty);
    expect(
      task,
      Task(
        id: task.id,
        name: 'English',
        type: TaskType.study,
        closing: Closing.requiredNote,
        goal: const Minutes(30),
        messages: const ['Speak up'],
        steps: const ['Read aloud', 'Write'],
        usualSchedule: const Schedule(
          weekdays: {1, 2, 3, 4, 5, 6},
          frequency: Every(
            60,
            window: Window(ClockTime(9, 0), ClockTime(17, 0)),
          ),
        ),
      ),
    );
  });

  testWidgets('only a name is needed', (tester) async {
    final saved = await pumpForm(tester);
    await type(tester, 'Name', 'Gym');
    await save(tester);
    expect(saved.single.goal, isNull);
    expect(saved.single.usualSchedule, isNull);
    expect(saved.single.messages, isEmpty);
    expect(saved.single.closing, defaultClosing(saved.single.type));
  });

  group('changing the type', () {
    testWidgets('suggests its closing', (tester) async {
      final saved = await pumpForm(tester);
      await type(tester, 'Name', 'Gym');
      await tapText(tester, 'Exercise');
      expect(isChosen(tester, 'Confirm how much'), isTrue);
      await tapText(tester, 'Study');
      expect(isChosen(tester, 'Write a note'), isTrue);
      await save(tester);
      expect(saved.single.closing, Closing.requiredNote);
    });

    testWidgets('keeps a closing the person chose', (tester) async {
      await pumpForm(tester);
      await tapText(tester, 'Write a note');
      await tapText(tester, 'Exercise');
      expect(isChosen(tester, 'Write a note'), isTrue);
    });

    testWidgets('keeps a closing confirmed by tapping it again', (
      tester,
    ) async {
      await pumpForm(tester);
      await tapText(tester, 'Note if you want');
      await tapText(tester, 'Study');
      expect(isChosen(tester, 'Note if you want'), isTrue);
    });

    testWidgets('keeps the closing of a task that had another one', (
      tester,
    ) async {
      await pumpForm(tester, initial: gym);
      await tapText(tester, 'Study');
      expect(isChosen(tester, 'Note if you want'), isTrue);
    });

    testWidgets('suggests it for a task that had the default one', (
      tester,
    ) async {
      await pumpForm(tester, initial: gym.copyWith(closing: Closing.quantity));
      await tapText(tester, 'Study');
      expect(isChosen(tester, 'Write a note'), isTrue);
    });
  });

  testWidgets('a name is required', (tester) async {
    final saved = await pumpForm(tester, initial: gym);
    await type(tester, 'Name', '   ');
    await tester.ensureVisible(find.byType(ScheduleEditor));
    await save(tester);
    expect(saved, isEmpty);
    expectInView(find.text('Give the task a name'));

    await type(tester, 'Name', 'Gym');
    expect(find.text('Give the task a name'), findsNothing);
    await save(tester);
    expect(saved, [gym]);
  });

  group('a goal must be greater than zero', () {
    const problem = 'Set a number greater than zero';

    testWidgets('a missing number is not saved', (tester) async {
      final saved = await pumpForm(tester);
      await type(tester, 'Name', 'Push-ups');
      await tapText(tester, 'Repetitions');
      expect(find.text(problem), findsNothing);
      await save(tester);
      expect(saved, isEmpty);
      expectInView(find.text(problem));

      await type(tester, 'Repetitions each time', '10');
      expect(find.text(problem), findsNothing);
      await save(tester);
      expect(saved.single.goal, const Repetitions(10));
    });

    for (final wrong in ['0', '']) {
      testWidgets('"$wrong" does not bring back the old goal', (tester) async {
        final saved = await pumpForm(tester, initial: gym);
        await type(tester, 'Minutes each time', wrong);
        await save(tester);
        expect(saved, isEmpty);
        expectInView(find.text(problem));
      });
    }

    testWidgets('no goal needs no number', (tester) async {
      final saved = await pumpForm(tester, initial: gym);
      await type(tester, 'Minutes each time', '');
      await tapText(tester, 'None');
      await save(tester);
      expect(saved, [gym.copyWith(clearGoal: true)]);
    });

    testWidgets('choosing none keeps the number for later', (tester) async {
      final saved = await pumpForm(tester, initial: gym);
      await tapText(tester, 'None');
      await tapText(tester, 'Minutes');
      await save(tester);
      expect(saved, [gym]);
    });
  });

  testWidgets('empty messages and steps are dropped', (tester) async {
    final saved = await pumpForm(tester, initial: gym);
    await type(tester, 'Message 1', '  ');
    await tapText(tester, 'Add a message');
    await type(tester, 'Step 2', '');
    await save(tester);
    expect(saved, [
      gym.copyWith(messages: ['Now'], steps: ['Warm up']),
    ]);
  });

  testWidgets('a pasted line break becomes a space', (tester) async {
    final saved = await pumpForm(tester, initial: gym);
    await type(tester, 'Step 1', 'warm up\nsquats\r\nlunges');
    expect(textIn(tester, 'Step 1'), 'warm up squats lunges');
    await save(tester);
    expect(saved.single.steps.first, 'warm up squats lunges');
  });

  testWidgets('a message can be removed', (tester) async {
    final saved = await pumpForm(tester, initial: gym);
    await tapOn(tester, find.bySemanticsLabel('Remove message 1'));
    expect(textIn(tester, 'Message 1'), 'Now');
    await save(tester);
    expect(saved, [
      gym.copyWith(messages: ['Now']),
    ]);
  });

  group('the usual schedule', () {
    testWidgets('can be removed, and comes back as it was', (tester) async {
      final saved = await pumpForm(tester, initial: gym);
      await tapText(tester, 'Remove the usual schedule');
      expect(find.byType(ScheduleEditor), findsNothing);
      await save(tester);
      expect(saved.single, gym.copyWith(clearUsualSchedule: true));

      await tapText(tester, 'Add a usual schedule');
      await save(tester);
      expect(saved.last, gym);
    });

    testWidgets('is not saved while it has a problem', (tester) async {
      final saved = await pumpForm(tester, initial: gym);
      for (final day in ['Monday', 'Wednesday', 'Friday']) {
        await tapOn(tester, find.bySemanticsLabel(day));
      }
      await tester.ensureVisible(find.text('Name'));
      await save(tester);
      expect(saved, isEmpty);
      expectInView(find.text(ScheduleProblem.noDays.messageIn(textsIn('en'))));
    });
  });

  testWidgets('the first problem is the one brought into view', (tester) async {
    await pumpForm(tester, initial: gym);
    await type(tester, 'Name', '');
    await type(tester, 'Minutes each time', '');
    await tester.ensureVisible(find.byType(ScheduleEditor));
    await save(tester);
    expect(find.byType(ProblemNotice), findsNWidgets(2));
    expectInView(find.text('Give the task a name'));
  });

  group('leaving', () {
    testWidgets('without changes does not ask', (tester) async {
      final saved = await pumpForm(tester, initial: gym);
      await type(tester, 'Name', 'Gyms');
      await type(tester, 'Name', 'Gym');
      await tapText(tester, 'Cancel');
      expect(find.text('Home'), findsOneWidget);
      expect(find.byType(TaskForm), findsNothing);
      expect(saved, isEmpty);
    });

    for (final (how, leave) in [
      ('Cancel', (WidgetTester t) => tapText(t, 'Cancel')),
      (
        'the back button',
        (WidgetTester t) async {
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        },
      ),
    ]) {
      testWidgets('with changes asks first: $how', (tester) async {
        final saved = await pumpForm(tester, initial: gym);
        await type(tester, 'Message 2', 'Faster');
        await leave(tester);
        await tapText(tester, 'Keep editing');
        expect(textIn(tester, 'Message 2'), 'Faster');

        await leave(tester);
        await tapText(tester, 'Leave');
        expect(find.byType(TaskForm), findsNothing);
        expect(saved, isEmpty);
      });
    }

    testWidgets('a goal without its number also counts as a change', (
      tester,
    ) async {
      await pumpForm(tester);
      await tapText(tester, 'Minutes');
      await tapText(tester, 'Cancel');
      expect(find.text('Keep editing'), findsOneWidget);
    });
  });

  testWidgets('the summary sits beside the schedule on a wide page', (
    tester,
  ) async {
    await pumpForm(tester, initial: gym, size: const Size(1200, 800));
    final summary = find.text('1 alert a day');
    await tester.ensureVisible(summary);
    expect(
      tester.getTopLeft(summary).dx,
      greaterThan(tester.getTopRight(find.byType(ShadInput).first).dx),
    );
    expect(tester.getSize(find.byType(ShadInput).first).width, 640);
  });

  for (final locale in AppTexts.supportedLocales) {
    final t = textsIn(locale.languageCode);
    testWidgets('works at 320 px wide with text scaled to 200% in $locale', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final long = 'Gymnastics' * 6;
      final saved = await pumpForm(
        tester,
        initial: gym.copyWith(
          name: long,
          messages: [long, 'Stop looking at the phone and start moving'],
          steps: [long],
        ),
        locale: locale,
        size: const Size(320, 568),
        textScale: 2,
      );
      await expectReachableControls(tester);
      await type(tester, t.name, '');
      await type(tester, t.minutesEachTime, '');
      await tapText(tester, t.save);
      expectInView(find.text(t.giveTaskAName));
      await tapText(tester, t.cancel);
      await expectFits(tester);
      await tapText(tester, t.keepEditing);
      await type(tester, t.name, long);
      await type(tester, t.minutesEachTime, '5');
      await tapText(tester, t.save);
      expect(saved.single.name, long);
      semantics.dispose();
    });
  }

  for (final locale in AppTexts.supportedLocales) {
    final t = textsIn(locale.languageCode);
    testWidgets('Save stays reachable above a keyboard in $locale', (
      tester,
    ) async {
      final saved = await pumpForm(
        tester,
        initial: gym,
        locale: locale,
        size: const Size(320, 568),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await type(tester, t.name, 'Gym 2');
      await tapText(tester, t.save);
      expect(saved.single.name, 'Gym 2');
    });
  }
}
