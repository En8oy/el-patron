import 'package:el_patron/components/frequency_picker.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:el_patron/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:shadcn_ui/shadcn_ui.dart';

/// Plays the parent that owns the value: keeps the last one reported.
class Host<T> extends StatefulWidget {
  const Host({super.key, required this.initial, required this.builder});

  final T initial;
  final Widget Function(T value, ValueChanged<T> onChanged) builder;

  @override
  State<Host<T>> createState() => HostState<T>();
}

class HostState<T> extends State<Host<T>> {
  late T value = widget.initial;
  final reported = <T>[];

  /// Replaces the value from outside the component.
  void replace(T next) => setState(() => value = next);

  @override
  Widget build(BuildContext context) => widget.builder(value, (next) {
    reported.add(next);
    setState(() => value = next);
  });
}

/// Sets the window and text size until the end of the test.
void setView(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Every control is at least 44 by 44 and has a name.
Future<void> expectReachableControls(WidgetTester tester) async {
  await expectLater(
    tester,
    meetsGuideline(
      const MinimumTapTargetGuideline(size: Size(44, 44), link: ''),
    ),
  );
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
}

/// The app around [home]: its theme, light or dark like the system, and its
/// texts in the language of [locale].
ShadApp testApp({required Widget home, Locale locale = const Locale('en')}) =>
    ShadApp(
      theme: patronTheme(Brightness.light),
      darkTheme: patronTheme(Brightness.dark),
      locale: locale,
      supportedLocales: AppTexts.supportedLocales,
      localizationsDelegates: const [AppTexts.delegate],
      home: home,
    );

/// The texts in [language], for tests without widgets. It also loads the names
/// of the days and months, as the app does.
AppTexts textsIn(String language) {
  final locale = Locale(language);
  GlobalMaterialLocalizations.delegate.load(locale);
  return lookupAppTexts(locale);
}

/// Pumps a component in a scrolling page with the app theme.
Future<HostState<T>> pumpHost<T>(
  WidgetTester tester, {
  required T initial,
  required Widget Function(T value, ValueChanged<T> onChanged) builder,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  setView(tester, size: size, textScale: textScale);
  await tester.pumpWidget(
    testApp(
      home: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Host<T>(initial: initial, builder: builder),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<HostState<T>>(find.byType(Host<T>));
}

/// The text field a screen reader announces as [name].
Finder field(String name) => find.descendant(
  of: find.bySemanticsLabel(name),
  matching: find.byType(EditableText),
);

String textIn(WidgetTester tester, String name) =>
    tester.widget<EditableText>(field(name)).controller.text;

/// Types [text] into the field called [name], replacing what it holds.
Future<void> type(WidgetTester tester, String name, String text) async {
  await tester.ensureVisible(field(name));
  await tester.enterText(field(name), text);
  await tester.pumpAndSettle();
}

/// Presses the backspace key [times] times at the end of the field called
/// [name], without leaving it. With [settle] false, no frame is drawn between
/// the presses, as when a key repeats quickly.
Future<void> backspace(
  WidgetTester tester,
  String name, {
  required int times,
  bool settle = true,
}) async {
  if (!hasFocus(tester, name)) {
    await tester.ensureVisible(field(name));
    await tester.showKeyboard(field(name));
    await tester.pumpAndSettle();
  }
  final text = tester.widget<EditableText>(field(name)).controller;
  text.selection = TextSelection.collapsed(offset: text.text.length);
  for (var i = 0; i < times; i++) {
    final before = textIn(tester, name);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    expect(textIn(tester, name), before.substring(0, before.length - 1));
    if (settle) await tester.pumpAndSettle();
  }
  await tester.pumpAndSettle();
  expect(hasFocus(tester, name), isTrue);
}

bool hasFocus(WidgetTester tester, String name) =>
    tester.widget<EditableText>(field(name)).focusNode.hasFocus;

/// Moves the focus away from every field.
Future<void> leaveField(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

/// Scrolls to [finder] and taps it. Fails when something covers it.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens the frequency select and picks the option called [name].
Future<void> chooseFrequency(WidgetTester tester, String name) async {
  await tapOn(tester, find.byType(ShadSelect<FrequencyType>));
  await tapOn(
    tester,
    find.descendant(
      of: find.byType(ShadOption<FrequencyType>),
      matching: find.text(name),
    ),
  );
}
