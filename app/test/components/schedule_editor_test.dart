import 'package:el_patron/components/frequency_picker.dart';
import 'package:el_patron/components/schedule_editor.dart';
import 'package:el_patron/components/weekday_picker.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'harness.dart';

const window = Window(ClockTime(9, 0), ClockTime(12, 0));
const workHours = Window(ClockTime(8, 0), ClockTime(16, 0));
const work = Schedule(weekdays: {1, 2, 3, 4, 5}, frequency: Block(workHours));
const filledIn = Schedule(
  weekdays: {1, 3},
  frequency: Every(60, window: window),
  reminderMinutes: 10,
);

Future<HostState<Schedule?>> pump(
  WidgetTester tester,
  Schedule? initial, {
  Schedule? block,
  Size size = const Size(390, 844),
  double textScale = 1,
  Locale locale = const Locale('en'),
}) => pumpHost<Schedule?>(
  tester,
  initial: initial,
  size: size,
  textScale: textScale,
  locale: locale,
  builder: (value, onChanged) =>
      ScheduleEditor(value: value, block: block, onChanged: onChanged),
);

Set<int> shownDays(WidgetTester tester) =>
    tester.widget<WeekdayPicker>(find.byType(WeekdayPicker)).value;

void main() {
  testWidgets('opens empty with a valid default it does not report', (
    tester,
  ) async {
    final host = await pump(tester, null);
    expect(find.textContaining('alerts a day'), findsOneWidget);
    expect(host.reported, isEmpty);
    await tapOn(tester, find.bySemanticsLabel('Sunday'));
    expect(host.reported, hasLength(1));
    expect(validate(host.value!), isEmpty);
  });

  testWidgets('opens filled in', (tester) async {
    final host = await pump(tester, filledIn);
    expect(shownDays(tester), {1, 3});
    expect(textIn(tester, 'Minutes between alerts'), '60');
    expect(textIn(tester, 'From, hour'), '09');
    expect(textIn(tester, 'To, hour'), '12');
    expect(textIn(tester, 'Reminder, minutes before'), '10');
    expect(host.reported, isEmpty);
  });

  for (final (name, frequency) in [
    ('exact times', const ExactTimes([ClockTime(18, 0), ClockTime(7, 30)])),
    ('every', const Every(60, window: window)),
    ('times a day', const TimesPerDay(3, window: window)),
    ('block', const Block(window)),
  ]) {
    testWidgets('returns the same schedule when nothing changes: $name', (
      tester,
    ) async {
      final schedule = Schedule(
        weekdays: const {1, 3},
        frequency: frequency,
        reminderMinutes: 10,
      );
      final host = await pump(tester, schedule);
      // Visit every field without typing.
      for (final element in find.byType(EditableText).evaluate().toList()) {
        (element.widget as EditableText).focusNode.requestFocus();
        await tester.pumpAndSettle();
      }
      await leaveField(tester);
      expect(host.reported, isEmpty);

      // Toggle a day on and off: the rest comes back untouched.
      await tapOn(tester, find.bySemanticsLabel('Sunday'));
      await tapOn(tester, find.bySemanticsLabel('Sunday'));
      expect(host.value, schedule);
    });
  }

  testWidgets('changing the frequency keeps the days and the reminder', (
    tester,
  ) async {
    final host = await pump(tester, filledIn);
    await chooseFrequency(tester, 'Times a day');
    expect(host.value!.weekdays, {1, 3});
    expect(host.value!.reminderMinutes, 10);
    expect((host.value!.frequency as TimesPerDay).window, window);
  });

  testWidgets('the preview lists the times from timesFor', (tester) async {
    await pump(tester, filledIn);
    expect(find.text('09:00, 10:00, 11:00, 12:00'), findsOneWidget);
    expect(find.text('4 alerts a day'), findsOneWidget);
    await chooseFrequency(tester, 'Time block');
    expect(find.text('1 alert a day'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
  });

  testWidgets('a backwards window explains the problem', (tester) async {
    final host = await pump(tester, filledIn);
    await type(tester, 'To, hour', '08');
    expect(
      find.text('The end must be later than the start, on the same day'),
      findsOneWidget,
    );
    expect(find.textContaining('alerts a day'), findsNothing);
    // The parent hears about it and decides.
    expect(
      host.value!.frequency,
      const Every(60, window: Window(ClockTime(9, 0), ClockTime(8, 0))),
    );
  });

  testWidgets('shows the first problem of each kind', (tester) async {
    final cases = {
      ScheduleProblem.noDays: const Schedule(
        weekdays: {},
        frequency: Every(1, window: window),
      ),
      ScheduleProblem.noTimes: const Schedule(
        weekdays: {1},
        frequency: ExactTimes([]),
      ),
      ScheduleProblem.noWindow: const Schedule(
        weekdays: {1},
        frequency: Every(60),
      ),
      ScheduleProblem.windowBackwards: const Schedule(
        weekdays: {1},
        frequency: Block(Window(ClockTime(9, 0), ClockTime(9, 0))),
      ),
      ScheduleProblem.tooOften: const Schedule(
        weekdays: {1},
        frequency: Every(4, window: window),
      ),
    };
    expect(cases.keys, unorderedEquals(ScheduleProblem.values));
    for (final MapEntry(key: problem, value: schedule) in cases.entries) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, schedule);
      for (final other in ScheduleProblem.values) {
        expect(
          find.text(other.messageIn(textsIn('en'))),
          other == problem ? findsOneWidget : findsNothing,
        );
      }
    }
  });

  testWidgets('the reminder can be set and cleared', (tester) async {
    final host = await pump(tester, filledIn);
    await type(tester, 'Reminder, minutes before', '0');
    expect(host.reported, isEmpty);
    await type(tester, 'Reminder, minutes before', '');
    expect(
      host.value,
      const Schedule(
        weekdays: {1, 3},
        frequency: Every(60, window: window),
      ),
    );
    expect(host.reported, hasLength(1));
    await type(tester, 'Reminder, minutes before', '0');
    await type(tester, 'Reminder, minutes before', '');
    expect(host.reported, hasLength(1), reason: 'it was already empty');
    await type(tester, 'Reminder, minutes before', '10');
    expect(host.value, filledIn);
  });

  testWidgets('erasing the reminder digit by digit clears it', (tester) async {
    final host = await pump(tester, filledIn);
    await backspace(tester, 'Reminder, minutes before', times: 2);
    expect(host.value!.reminderMinutes, isNull);
    await leaveField(tester);
    expect(textIn(tester, 'Reminder, minutes before'), '');
    expect(host.value!.reminderMinutes, isNull);
    expect(host.value!.frequency, filledIn.frequency);
  });

  group('inside a block', () {
    const inherited = Schedule(
      weekdays: {},
      frequency: Every(60),
      reminderMinutes: 5,
    );
    const hoursNote = 'Same hours as the block, 08:00 to 16:00';
    const daysNote = 'Same days as the block: Mon, Tue, Wed, Thu, Fri';

    testWidgets('days and hours can be left to the block', (tester) async {
      final host = await pump(tester, inherited, block: work);
      expect(find.text(hoursNote), findsOneWidget);
      expect(find.text(daysNote), findsOneWidget);
      expect(shownDays(tester), {1, 2, 3, 4, 5});
      expect(find.text('9 alerts a day'), findsOneWidget);

      await type(tester, 'Minutes between alerts', '120');
      expect(
        host.value,
        const Schedule(weekdays: {}, frequency: Every(120), reminderMinutes: 5),
      );
      await chooseFrequency(tester, 'Times a day');
      expect((host.value!.frequency as TimesPerDay).window, isNull);
      expect(host.value!.weekdays, isEmpty);
    });

    testWidgets('opened empty it takes both from the block', (tester) async {
      final host = await pump(tester, null, block: work);
      expect(find.text(hoursNote), findsOneWidget);
      expect(find.text(daysNote), findsOneWidget);
      expect(host.reported, isEmpty);
    });

    testWidgets('own hours replace the block ones and can go back', (
      tester,
    ) async {
      final host = await pump(tester, inherited, block: work);
      expect(find.text("Use the block's hours"), findsNothing);
      await type(tester, 'From, hour', '10');
      expect(
        host.value,
        const Schedule(
          weekdays: {},
          frequency: Every(
            60,
            window: Window(ClockTime(10, 0), ClockTime(16, 0)),
          ),
          reminderMinutes: 5,
        ),
      );
      expect(find.text(hoursNote), findsNothing);
      expect(find.text('7 alerts a day'), findsOneWidget);
      await leaveField(tester);
      await tapOn(tester, find.text("Use the block's hours"));
      expect(host.value, inherited);
      expect(textIn(tester, 'From, hour'), '08');
    });

    testWidgets('erasing an hour of the block leaves it to the block', (
      tester,
    ) async {
      final host = await pump(tester, inherited, block: work);
      await backspace(tester, 'From, hour', times: 2);
      expect(host.value, inherited);
      await leaveField(tester);
      expect(host.value, inherited);
      expect(textIn(tester, 'From, hour'), '08');
    });

    testWidgets('erasing an own hour equal to the block one keeps it own', (
      tester,
    ) async {
      const own = Schedule(
        weekdays: {},
        frequency: Every(60, window: workHours),
      );
      final host = await pump(tester, own, block: work);
      await backspace(tester, 'From, hour', times: 2);
      expect(host.value, own);
    });

    testWidgets('own hours equal to the block ones stay own', (tester) async {
      const own = Schedule(
        weekdays: {},
        frequency: Every(60, window: workHours),
      );
      final host = await pump(tester, own, block: work);
      await type(tester, 'Minutes between alerts', '30');
      expect(host.value!.frequency, const Every(30, window: workHours));
    });

    testWidgets('own days replace the block ones and can go back', (
      tester,
    ) async {
      final host = await pump(tester, inherited, block: work);
      expect(find.text("Use the block's days"), findsNothing);
      await tapOn(tester, find.bySemanticsLabel('Friday'));
      expect(host.value!.weekdays, {1, 2, 3, 4});
      expect(host.value!.frequency, const Every(60));
      expect(find.text(daysNote), findsNothing);
      await tapOn(tester, find.text("Use the block's days"));
      expect(host.value, inherited);
    });

    testWidgets('exact times say nothing about the block hours', (
      tester,
    ) async {
      await pump(
        tester,
        const Schedule(weekdays: {}, frequency: ExactTimes([ClockTime(9, 0)])),
        block: work,
      );
      expect(find.textContaining('hours'), findsNothing);
    });

    testWidgets('too many alerts for the block hours is a problem', (
      tester,
    ) async {
      await pump(
        tester,
        const Schedule(weekdays: {}, frequency: TimesPerDay(500)),
        block: work,
      );
      expect(
        find.text(ScheduleProblem.tooOften.messageIn(textsIn('en'))),
        findsOneWidget,
      );
    });
  });

  for (final locale in AppTexts.supportedLocales) {
    final t = textsIn(locale.languageCode);
    group('works at 320 px wide with text scaled to 200% in $locale', () {
      final cases = <(String, Schedule, Schedule?)>[
        (
          'exact times',
          const Schedule(
            weekdays: {1},
            frequency: ExactTimes([ClockTime(8, 0), ClockTime(9, 0)]),
          ),
          null,
        ),
        ('every', filledIn, null),
        (
          'every 5 minutes all day',
          const Schedule(
            weekdays: {1},
            frequency: Every(
              5,
              window: Window(ClockTime(0, 0), ClockTime(23, 59)),
            ),
          ),
          null,
        ),
        (
          'a problem',
          const Schedule(
            weekdays: {1},
            frequency: Every(4, window: window),
          ),
          null,
        ),
        (
          'own days and hours in a block',
          const Schedule(
            weekdays: {1},
            frequency: TimesPerDay(3, window: window),
          ),
          work,
        ),
        (
          'all from the block',
          const Schedule(weekdays: {}, frequency: Every(60)),
          work,
        ),
      ];
      for (final (name, schedule, block) in cases) {
        testWidgets(name, (tester) async {
          // An overflow fails the test by itself.
          await pump(
            tester,
            schedule,
            block: block,
            size: const Size(320, 640),
            textScale: 2,
            locale: locale,
          );
          final controls = [
            for (final type in [ShadInput, ShadButton])
              ...find.byType(type).evaluate(),
            ...find.byType(ShadSelect<FrequencyType>).evaluate(),
          ];
          expect(controls, isNotEmpty);
          for (final control in controls) {
            final finder = find.byElementPredicate((e) => e == control);
            await tester.ensureVisible(finder);
            await tester.pumpAndSettle();
            expect(finder.hitTestable(), findsOneWidget, reason: '$control');
            final rect = tester.getRect(finder);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(320));
            expect(rect.height, greaterThanOrEqualTo(44), reason: '$control');
            expect(rect.width, greaterThanOrEqualTo(44), reason: '$control');
          }
        });
      }

      testWidgets('every frequency type can be chosen', (tester) async {
        final host = await pump(
          tester,
          filledIn,
          size: const Size(320, 640),
          textScale: 2,
          locale: locale,
        );
        for (final (name, type) in [
          (t.frequencyBlock, isA<Block>()),
          (t.frequencyTimesADay, isA<TimesPerDay>()),
          (t.frequencyExactTimes, isA<ExactTimes>()),
          (t.frequencyEvery, isA<Every>()),
        ]) {
          await chooseFrequency(tester, name);
          expect(host.value!.frequency, type);
        }
      });
    });

    testWidgets(
      'text buttons grow instead of clipping their label in $locale',
      (tester) async {
        await pump(
          tester,
          const Schedule(
            weekdays: {1},
            frequency: TimesPerDay(3, window: window),
          ),
          block: work,
          size: const Size(320, 640),
          textScale: 2,
          locale: locale,
        );
        final label = find.text(t.useBlockHours);
        final button = find.ancestor(
          of: label,
          matching: find.byType(ShadButton),
        );
        expect(
          tester.getSize(button).height,
          greaterThanOrEqualTo(tester.getSize(label).height),
        );
      },
    );
  }
}
