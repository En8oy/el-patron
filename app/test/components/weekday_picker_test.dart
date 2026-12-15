import 'package:el_patron/components/weekday_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'harness.dart';

const names = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

Future<HostState<Set<int>>> pump(
  WidgetTester tester,
  Set<int> initial, {
  Size size = const Size(390, 844),
  double textScale = 1,
  Locale locale = const Locale('en'),
}) => pumpHost<Set<int>>(
  tester,
  initial: initial,
  size: size,
  textScale: textScale,
  locale: locale,
  builder: (value, onChanged) =>
      WeekdayPicker(value: value, onChanged: onChanged),
);

Set<int> selected(WidgetTester tester) => {
  for (final (i, toggle)
      in tester.widgetList<ShadToggle>(find.byType(ShadToggle)).indexed)
    if (toggle.value) i + 1,
};

void main() {
  testWidgets('opens empty and filled in', (tester) async {
    var host = await pump(tester, {});
    expect(selected(tester), isEmpty);
    expect(find.byIcon(LucideIcons.check), findsNothing);
    await tester.pumpWidget(const SizedBox());
    host = await pump(tester, {1, 3, 7});
    expect(selected(tester), {1, 3, 7});
    // The color is not the only sign.
    expect(find.byIcon(LucideIcons.check), findsNWidgets(3));
    expect(host.reported, isEmpty);
  });

  testWidgets('a tap adds or removes only that day', (tester) async {
    const initial = {1, 2};
    final host = await pump(tester, initial);
    await tapOn(tester, find.bySemanticsLabel('Sunday'));
    expect(host.value, {1, 2, 7});
    await tapOn(tester, find.bySemanticsLabel('Monday'));
    expect(host.value, {2, 7});
    expect(initial, {1, 2});
  });

  testWidgets('each day says its name and whether it is on', (tester) async {
    await pump(tester, {1});
    for (final (i, name) in names.indexed) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(name)),
        isSemantics(
          label: name,
          isButton: true,
          hasToggledState: true,
          isToggled: i == 0,
          hasTapAction: true,
        ),
      );
    }
  });

  for (final (size, scale, locale) in inEveryLanguage([
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 1.0),
    (const Size(320, 640), 2.0),
  ])) {
    testWidgets(
      'days are at least 44 by 44 at ${size.width}, x$scale in $locale',
      (tester) async {
        await pump(
          tester,
          {1, 2, 3, 4, 5},
          size: size,
          textScale: scale,
          locale: locale,
        );
        for (final toggle in find.byType(ShadToggle).evaluate()) {
          expect(toggle.size!.width, greaterThanOrEqualTo(44));
          expect(toggle.size!.height, greaterThanOrEqualTo(44));
        }
        // A selected day, with its check, is as tall as the others.
        expect({
          for (final e in find.byType(ShadToggle).evaluate()) e.size!.height,
        }, hasLength(1));
      },
    );
  }
}
