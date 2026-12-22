import 'package:el_patron/components/frequency_picker.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:el_patron/theme.dart';
import 'package:el_patron/theme/style_details.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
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

/// Makes the system light or dark until the end of the test.
void setBrightness(WidgetTester tester, Brightness brightness) {
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

/// Takes the app away. Closing the streams of its database takes one more frame.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(Duration.zero);
}

/// Each of these sizes and text scales, once per language of the app.
List<(Size, double, Locale)> inEveryLanguage(List<(Size, double)> windows) => [
  for (final locale in AppTexts.supportedLocales)
    for (final (size, textScale) in windows) (size, textScale, locale),
];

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

/// Draws titles in their own font until the end of the file, so that they are as
/// wide as in the app. Tests use a font with square letters otherwise.
Future<void> loadTitleFont([PatronStyle style = PatronStyle.comic]) =>
    _loadFont(detailsOf(style).titleFamily);

/// Like [loadTitleFont], for the font of everything else.
Future<void> loadBodyFont([PatronStyle style = PatronStyle.comic]) =>
    _loadFont(detailsOf(style).bodyFamily);

/// The fonts of every style.
Future<void> loadStyleFonts() async {
  for (final style in PatronStyle.values) {
    await loadTitleFont(style);
    await loadBodyFont(style);
  }
}

const _fontFiles = {
  'Chango': 'Chango-Regular.ttf',
  'Archivo': 'Archivo-Variable.ttf',
  'Pixelify Sans': 'PixelifySans-Variable.ttf',
  'Righteous': 'Righteous-Regular.ttf',
  'Bodoni Moda': 'BodoniModa-Variable.ttf',
  'Figtree': 'Figtree-Variable.ttf',
};

Future<void> _loadFont(String family) {
  TestWidgetsFlutterBinding.ensureInitialized();
  return (FontLoader(
    family,
  )..addFont(rootBundle.load('assets/fonts/${_fontFiles[family]}'))).load();
}

/// Everything on the page can be used and read: see [expectReachableControls],
/// and no title splits a word between two lines. The words of [names] can be
/// split: people choose them, and they may be longer than a line.
Future<void> expectFits(
  WidgetTester tester, {
  List<String> names = const [],
}) async {
  await expectReachableControls(tester);
  expectWholeWords(tester, titleTexts, names: names);
}

/// What is drawn in the font of the titles of any style.
final titleTexts = find.byWidgetPredicate(
  (widget) =>
      widget is RichText && _titleFonts.contains(widget.text.style?.fontFamily),
);

final _titleFonts = {
  for (final style in PatronStyle.values) detailsOf(style).titleFamily,
};

/// No text in [texts] splits a word between two lines, except those of [names].
void expectWholeWords(
  WidgetTester tester,
  Finder texts, {
  List<String> names = const [],
}) {
  expect(texts, findsWidgets);
  final free = {for (final name in names) ...name.split(' ')};
  for (final text in tester.renderObjectList<RenderParagraph>(texts)) {
    final plain = text.text.toPlainText();
    for (final word in RegExp(r'\S+').allMatches(plain)) {
      if (free.contains(word[0])) continue;
      final lines = {
        // Without the drawings inside a word, which have a height of their own.
        for (final run in RegExp(r'[^\uFFFC]+').allMatches(word[0]!))
          for (final box in text.getBoxesForSelection(
            TextSelection(
              baseOffset: word.start + run.start,
              extentOffset: word.start + run.end,
            ),
          ))
            box.top.round(),
      };
      expect(lines, hasLength(1), reason: '"${word[0]}" is split in "$plain"');
    }
  }
}

/// The app around [home]: its theme, light or dark like the system, in the style
/// and colors of [look], and its texts in the language of [locale].
Widget testApp({
  required Widget home,
  Locale locale = const Locale('en'),
  Look look = const Look(),
}) => StyleScope(
  details: detailsOf(look.style),
  child: ShadApp(
    theme: patronTheme(Brightness.light, look),
    darkTheme: patronTheme(Brightness.dark, look),
    locale: locale,
    supportedLocales: AppTexts.supportedLocales,
    localizationsDelegates: const [AppTexts.delegate],
    home: home,
  ),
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
  Locale locale = const Locale('en'),
}) async {
  setView(tester, size: size, textScale: textScale);
  await tester.pumpWidget(
    testApp(
      locale: locale,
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
