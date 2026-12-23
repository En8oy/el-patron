import 'package:el_patron/components/boss.dart';
import 'package:el_patron/components/boss_page.dart';
import 'package:el_patron/components/growing_button.dart';
import 'package:el_patron/components/screen_band.dart';
import 'package:el_patron/domain/look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _phone = Size(390, 844);
const _wide = Size(1200, 800);
const _small = Size(320, 568);

void main() {
  setUpAll(loadStyleFonts);

  Future<void> open(
    WidgetTester tester, {
    Size size = _phone,
    double textScale = 1,
    Locale locale = const Locale('en'),
    PatronStyle style = PatronStyle.comic,
    VoidCallback? onBack,
    VoidCallback? onSkip,
    int contents = 1,
  }) async {
    setView(tester, size: size, textScale: textScale);
    await tester.pumpWidget(
      testApp(
        locale: locale,
        look: Look(style: style),
        home: BossPage(
          progress: (step: 2, count: 4),
          temper: BossTemper.watching,
          pose: BossPose.hips,
          title: 'Biblioteca',
          subtitle: 'What he says about it.',
          onBack: onBack ?? () {},
          onSkip: onSkip ?? () {},
          footer: GrowingButton(label: 'Go on', large: true, onPressed: () {}),
          children: [
            for (var i = 0; i < contents; i++)
              GrowingButton(
                label: i == 0 ? 'The content' : 'More $i',
                fills: true,
                onPressed: () {},
              ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final boss = find.byType(Boss);
  final content = find.text('The content');

  testWidgets('puts the boss beside the content in a wide window', (
    tester,
  ) async {
    await open(tester, size: _wide);
    expect(tester.getRect(boss).right, lessThan(600));
    expect(tester.getRect(content).left, greaterThan(600));
    expect(tester.getSize(boss), const Size.square(320));
  });

  testWidgets('puts the boss above the content on a phone', (tester) async {
    await open(tester);
    expect(tester.getRect(boss).bottom, lessThan(tester.getRect(content).top));
    expect(tester.getSize(boss), const Size.square(180));
  });

  testWidgets('leaves only his face where there is little height', (
    tester,
  ) async {
    await open(tester, size: _small);
    expect(tester.widget<Boss>(boss).pose, isNull);
    expect(tester.getSize(boss), const Size.square(96));
  });

  testWidgets('reads the progress aloud', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    expect(find.bySemanticsLabel('Step 2 of 4'), findsOneWidget);
    await open(tester, locale: const Locale('es'));
    expect(find.bySemanticsLabel('Paso 2 de 4'), findsOneWidget);
    semantics.dispose();
  });

  for (final size in [_small, _phone, _wide]) {
    testWidgets('keeps the footer at the bottom of $size', (tester) async {
      final footer = find.text('Go on');
      await open(tester, size: size, contents: 30);
      expect(footer.hitTestable(), findsOneWidget);
      final place = tester.getRect(footer);
      expect(place.bottom, greaterThan(size.height - 60));
      await open(tester, size: size);
      expect(tester.getRect(footer), place);
    });
  }

  testWidgets('says the subtitle beside the boss without a content', (
    tester,
  ) async {
    await open(tester, size: _wide, contents: 0);
    expect(tester.getRect(boss).right, lessThan(600));
    expect(
      tester.getRect(find.text('What he says about it.')).left,
      greaterThan(600),
    );
  });

  for (final size in [_small, _phone]) {
    testWidgets('gives the band the whole of $size without a content', (
      tester,
    ) async {
      await open(tester, size: size, contents: 0);
      final band = tester.getRect(find.byType(ScreenBand));
      expect(band.width, size.width);
      expect(band.bottom, greaterThan(size.height - 120));
      expect(tester.getRect(boss).center.dx, size.width / 2);
    });
  }

  testWidgets('keeps the way out in the same place', (tester) async {
    for (final size in [_phone, _wide]) {
      await open(tester, size: size, contents: 0);
      final skip = tester.getRect(find.text('Skip'));
      expect(skip.top, lessThan(80));
      await open(tester, size: size);
      expect(tester.getRect(find.text('Skip')), skip);
    }
  });

  testWidgets('goes back and skips', (tester) async {
    final asked = <String>[];
    await open(
      tester,
      onBack: () => asked.add('back'),
      onSkip: () => asked.add('skip'),
    );
    await tapOn(tester, find.text('Back'));
    await tapOn(tester, find.text('Skip'));
    expect(asked, ['back', 'skip']);
  });

  for (final (size, textScale, locale) in inEveryLanguage([
    (_small, 2),
    (_phone, 1),
    (_wide, 1),
    (_wide, 2),
  ])) {
    for (final style in PatronStyle.values) {
      testWidgets('fits $size with text at $textScale in $locale with '
          '${style.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        await open(
          tester,
          size: size,
          textScale: textScale,
          locale: locale,
          style: style,
        );
        await expectFits(tester);
        await tapOn(tester, content);
        semantics.dispose();
      });
    }
  }
}
