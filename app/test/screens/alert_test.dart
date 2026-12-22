import 'package:el_patron/alerts/alert_content.dart';
import 'package:el_patron/alerts/alert_device.dart';
import 'package:el_patron/components/boss.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/screens/alert_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';

AlertContent _content({
  bool canSnooze = true,
  AppLanguage language = AppLanguage.english,
  PatronStyle style = PatronStyle.comic,
  Brightness brightness = Brightness.light,
  String? aim = '20 minutes',
}) => AlertContent(
  id: 'id',
  at: DateTime(2026, 12, 22, 6, 5),
  title: 'Lagartijas',
  aim: aim,
  message: 'Good technique before weight.',
  canSnooze: canSnooze,
  language: language,
  look: Look(style: style),
  brightness: brightness,
);

void main() {
  setUpAll(loadStyleFonts);

  late List<AlertAnswer> answers;
  setUp(() => answers = []);

  Future<void> show(
    WidgetTester tester,
    AlertContent content, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    setView(tester, size: size, textScale: textScale);
    await tester.pumpWidget(
      // The app around it has another language and look: the alert has its own.
      testApp(
        home: AlertScreen(content: content, onAnswer: answers.add),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the time, the name, the aim and the message', (
    tester,
  ) async {
    await show(tester, _content());
    expect(find.text('06:05'), findsOneWidget);
    expect(find.text('Lagartijas'), findsOneWidget);
    expect(find.text('20 minutes'), findsOneWidget);
    expect(find.text('Good technique before weight.'), findsOneWidget);
    expect(find.byType(Boss), findsOneWidget);
    expect(find.text('Yes, patrón'), findsOneWidget);
    expect(find.text('In 5 minutes'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('has no snooze when it cannot, nor an aim without one', (
    tester,
  ) async {
    await show(tester, _content(canSnooze: false, aim: null));
    expect(find.text('In 5 minutes'), findsNothing);
    expect(find.text('20 minutes'), findsNothing);
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('has the language, style and brightness of the alert', (
    tester,
  ) async {
    await show(
      tester,
      _content(
        language: AppLanguage.spanish,
        style: PatronStyle.pixel,
        brightness: Brightness.dark,
      ),
    );
    expect(find.text('Sí, patrón'), findsOneWidget);
    expect(find.text('En 5 minutos'), findsOneWidget);
    final theme = ShadTheme.of(tester.element(find.text('Lagartijas')));
    expect(theme.brightness, Brightness.dark);
    expect(theme.textTheme.h1.fontFamily, 'Pixelify Sans');
  });

  for (final (label, answer) in [
    ('Yes, patrón', AlertAnswer.start),
    ('In 5 minutes', AlertAnswer.snooze),
    ('Skip', AlertAnswer.skip),
  ]) {
    testWidgets('"$label" answers ${answer.name}, once', (tester) async {
      await show(tester, _content());
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.tap(find.text(label));
      await tester.pump(const Duration(minutes: 11));
      expect(answers, [answer]);
    });
  }

  testWidgets('closes by itself after 10 minutes', (tester) async {
    await show(tester, _content());
    await tester.pump(const Duration(minutes: 9, seconds: 59));
    expect(answers, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(answers, [AlertAnswer.timeout]);
  });

  testWidgets('waits for nothing once it is gone', (tester) async {
    await show(tester, _content());
    await closeApp(tester);
    await tester.pump(const Duration(minutes: 11));
    expect(answers, isEmpty);
  });

  testWidgets('the back button does not close it', (tester) async {
    await show(tester, _content());
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(AlertScreen), findsOneWidget);
    expect(answers, isEmpty);
  });

  for (final (tabs, answer) in [
    (0, AlertAnswer.start),
    (1, AlertAnswer.snooze),
    (2, AlertAnswer.skip),
  ]) {
    testWidgets('$tabs tabs and Enter answer ${answer.name}', (tester) async {
      await show(tester, _content());
      for (var i = 0; i < tabs; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(answers, [answer]);
    });
  }

  for (final (size, textScale) in [
    (const Size(320, 568), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(1280, 800), 1.0),
  ]) {
    for (final language in AppLanguage.values) {
      for (final style in PatronStyle.values) {
        testWidgets('fits ${size.width} px and $textScale text in '
            '${language.name} with ${style.name}', (tester) async {
          final semantics = tester.ensureSemantics();
          await show(
            tester,
            _content(language: language, style: style),
            size: size,
            textScale: textScale,
          );
          await expectFits(tester, names: ['Lagartijas']);
          final t = textsIn(language.code);
          for (final label in [t.alertStart, t.alertSnooze, t.alertSkip]) {
            expectWholeWords(tester, find.text(label, findRichText: true));
            await tester.ensureVisible(find.text(label));
            await tester.pumpAndSettle();
            expect(find.text(label).hitTestable(), findsOneWidget);
          }
          semantics.dispose();
          await closeApp(tester);
        });
      }
    }
  }
}
