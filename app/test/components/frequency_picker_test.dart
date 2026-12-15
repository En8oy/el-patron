import 'package:el_patron/components/frequency_picker.dart';
import 'package:el_patron/components/number_field.dart';
import 'package:el_patron/components/time_field.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'harness.dart';

const window = Window(ClockTime(9, 0), ClockTime(12, 0));

Future<HostState<Frequency>> pump(
  WidgetTester tester,
  Frequency initial, {
  bool insideBlock = false,
}) => pumpHost<Frequency>(
  tester,
  initial: initial,
  builder: (value, onChanged) => FrequencyPicker(
    value: value,
    insideBlock: insideBlock,
    onChanged: onChanged,
  ),
);

List<ClockTime?> shownTimes(WidgetTester tester) => [
  for (final field in tester.widgetList<TimeField>(find.byType(TimeField)))
    field.value,
];

void main() {
  testWidgets('opens empty and filled in', (tester) async {
    final cases = <(Frequency, String, List<ClockTime?>)>[
      (const ExactTimes([]), 'Exact times', []),
      (
        const ExactTimes([ClockTime(18, 0), ClockTime(7, 30)]),
        'Exact times',
        [const ClockTime(18, 0), const ClockTime(7, 30)],
      ),
      (const Every(45), 'Every', [null, null]),
      (const Every(45, window: window), 'Every', [window.from, window.to]),
      (const TimesPerDay(3), 'Times a day', [null, null]),
      (
        const TimesPerDay(4, window: window),
        'Times a day',
        [window.from, window.to],
      ),
      (const Block(window), 'Time block', [window.from, window.to]),
    ];
    for (final (frequency, name, times) in cases) {
      await tester.pumpWidget(const SizedBox());
      final host = await pump(tester, frequency);
      expect(find.text(name), findsOneWidget);
      expect(shownTimes(tester), times, reason: name);
      switch (frequency) {
        case Every():
          expect(textIn(tester, 'Minutes between alerts'), '45');
        case TimesPerDay(:final count):
          expect(textIn(tester, 'Alerts a day'), '$count');
        case ExactTimes() || Block():
          expect(find.byType(NumberField), findsNothing);
      }
      expect(host.reported, isEmpty);
    }
  });

  testWidgets('changing the frequency type keeps the window', (tester) async {
    final host = await pump(tester, const Every(45, window: window));
    await chooseFrequency(tester, 'Times a day');
    expect(host.value, isA<TimesPerDay>());
    expect((host.value as TimesPerDay).window, window);
    await chooseFrequency(tester, 'Time block');
    expect(host.value, const Block(window));
    await chooseFrequency(tester, 'Every');
    expect((host.value as Every).window, window);
  });

  testWidgets('choosing the same type again reports nothing', (tester) async {
    final host = await pump(tester, const Every(45, window: window));
    await chooseFrequency(tester, 'Every');
    expect(host.reported, isEmpty);
  });

  testWidgets('coming from exact times gives a valid window', (tester) async {
    final host = await pump(tester, const ExactTimes([ClockTime(7, 0)]));
    await chooseFrequency(tester, 'Every');
    expect(
      validate(Schedule(weekdays: const {1}, frequency: host.value)),
      isEmpty,
    );
  });

  testWidgets('inside a block there is no block type, and hours are its own', (
    tester,
  ) async {
    final host = await pump(
      tester,
      const ExactTimes([ClockTime(7, 0)]),
      insideBlock: true,
    );
    await tapOn(tester, find.byType(ShadSelect<FrequencyType>));
    expect(find.byType(ShadOption<FrequencyType>), findsNWidgets(3));
    expect(find.text('Time block'), findsNothing);
    await tapOn(tester, find.text('Every'));
    expect((host.value as Every).window, isNull);
  });

  testWidgets('changing a number or a time keeps the rest', (tester) async {
    final host = await pump(tester, const Every(45, window: window));
    await type(tester, 'Minutes between alerts', '90');
    expect(host.value, const Every(90, window: window));
    await type(tester, 'From, hour', '10');
    expect(
      host.value,
      const Every(90, window: Window(ClockTime(10, 0), ClockTime(12, 0))),
    );
    await type(tester, 'To, minute', '30');
    expect(
      host.value,
      const Every(90, window: Window(ClockTime(10, 0), ClockTime(12, 30))),
    );
  });

  for (final (label, frequency, changed) in [
    (
      'Minutes between alerts',
      const Every(60, window: window),
      const Every(7, window: window),
    ),
    (
      'Alerts a day',
      const TimesPerDay(12, window: window),
      const TimesPerDay(7, window: window),
    ),
  ]) {
    testWidgets('erasing "$label" digit by digit goes back to its value', (
      tester,
    ) async {
      final host = await pump(tester, frequency);
      final original = textIn(tester, label);
      await backspace(tester, label, times: 2);
      expect(textIn(tester, label), '');
      expect(host.value, frequency, reason: 'Save can be pressed right now');
      await leaveField(tester);
      expect(textIn(tester, label), original);
      expect(host.value, frequency);
    });

    testWidgets('erasing "$label" without a frame in between also does', (
      tester,
    ) async {
      final host = await pump(tester, frequency);
      await backspace(tester, label, times: 2, settle: false);
      expect(host.value, frequency);
    });

    testWidgets('a zero after erasing "$label" keeps its value', (
      tester,
    ) async {
      final host = await pump(tester, frequency);
      await backspace(tester, label, times: 1);
      tester.testTextInput.enterText('0');
      await tester.pumpAndSettle();
      expect(host.value, frequency);
    });

    testWidgets('a new number after erasing "$label" is reported', (
      tester,
    ) async {
      final host = await pump(tester, frequency);
      await backspace(tester, label, times: 2);
      tester.testTextInput.enterText('7');
      await tester.pumpAndSettle();
      expect(host.value, changed);
      expect(hasFocus(tester, label), isTrue);
      expect(
        tester.widget<EditableText>(field(label)).controller.selection,
        const TextSelection.collapsed(offset: 1),
      );
    });
  }

  testWidgets('a text that is no positive number keeps the value', (
    tester,
  ) async {
    final host = await pump(tester, const TimesPerDay(4, window: window));
    for (final text in ['', '0', '00', '-', 'abc']) {
      await type(tester, 'Alerts a day', text);
    }
    expect(host.reported, isEmpty);
    await leaveField(tester);
    expect(textIn(tester, 'Alerts a day'), '4');
    await type(tester, 'Alerts a day', '99999999999999999999999');
    expect((host.value as TimesPerDay).count, inInclusiveRange(1, 9999));
  });

  testWidgets('a half-typed number survives a rebuild', (tester) async {
    final host = await pump(tester, const Every(45, window: window));
    await type(tester, 'Minutes between alerts', '');
    host.replace(const Every(45, window: window));
    await tester.pumpAndSettle();
    expect(textIn(tester, 'Minutes between alerts'), '');
    host.replace(const Every(20, window: window));
    await tester.pumpAndSettle();
    expect(textIn(tester, 'Minutes between alerts'), '20');
  });

  testWidgets('a missing window is reported once both ends are set', (
    tester,
  ) async {
    final host = await pump(tester, const Every(45));
    await type(tester, 'From, hour', '09');
    await type(tester, 'From, minute', '00');
    await type(tester, 'To, hour', '12');
    expect(host.reported, isEmpty);
    expect(textIn(tester, 'From, hour'), '09');
    await type(tester, 'To, minute', '00');
    expect(host.reported, [const Every(45, window: window)]);
  });

  testWidgets('exact times can be added, changed and removed', (tester) async {
    final host = await pump(
      tester,
      const ExactTimes([ClockTime(18, 0), ClockTime(7, 30)]),
    );
    await type(tester, 'Time 2, hour', '08');
    expect(host.value, const ExactTimes([ClockTime(18, 0), ClockTime(8, 30)]));
    await tapOn(tester, find.text('Add a time'));
    expect(
      host.value,
      const ExactTimes([ClockTime(18, 0), ClockTime(8, 30), ClockTime(19, 0)]),
    );
    await tapOn(tester, find.bySemanticsLabel('Remove time 1'));
    expect(host.value, const ExactTimes([ClockTime(8, 30), ClockTime(19, 0)]));
    expect(textIn(tester, 'Time 1, hour'), '08');
    expect(textIn(tester, 'Time 2, hour'), '19');
  });

  testWidgets('the time or number being typed can go away', (tester) async {
    final host = await pump(
      tester,
      const ExactTimes([ClockTime(7, 0), ClockTime(8, 0)]),
    );
    await type(tester, 'Time 2, hour', '9');
    await tapOn(tester, find.bySemanticsLabel('Remove time 2'));
    expect(host.value, const ExactTimes([ClockTime(7, 0)]));
    await type(tester, 'Time 1, minute', '');
    await chooseFrequency(tester, 'Every');
    await type(tester, 'Minutes between alerts', '');
    await chooseFrequency(tester, 'Times a day');
    expect(textIn(tester, 'Alerts a day'), '3');
    await type(tester, 'Alerts a day', '');
    await chooseFrequency(tester, 'Time block');
    expect(host.value, isA<Block>());
  });

  testWidgets('an added time is always a new one', (tester) async {
    final host = await pump(tester, const ExactTimes([]));
    for (var i = 1; i <= 20; i++) {
      await tapOn(tester, find.text('Add a time'));
      expect(timesFor(host.value), hasLength(i));
    }
  });

  testWidgets('the select and its options can be read aloud', (tester) async {
    await pump(tester, const Every(45, window: window));
    final select = find.bySemanticsLabel('How often: Every');
    expect(
      tester.getSemantics(select),
      isSemantics(isButton: true, hasTapAction: true),
    );
    await tapOn(tester, find.byType(ShadSelect<FrequencyType>));
    for (final name in ['Exact times', 'Every', 'Times a day', 'Time block']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(name)),
        isSemantics(
          label: name,
          isButton: true,
          hasTapAction: true,
          isSelected: name == 'Every',
        ),
      );
    }
  });
}
