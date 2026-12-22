import 'package:el_patron/components/boss.dart';
import 'package:el_patron/components/boss_face.dart';
import 'package:el_patron/components/boss_painter.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/theme.dart';
import 'package:el_patron/theme/oklch.dart';
import 'package:el_patron/theme/style_details.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'harness.dart';

Widget _in(
  Look look,
  Widget child, {
  Brightness brightness = Brightness.light,
  bool still = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: MediaQueryData(disableAnimations: still),
    child: StyleScope(
      details: detailsOf(look.style),
      child: ShadTheme(
        data: patronTheme(brightness, look),
        child: Center(child: child),
      ),
    ),
  ),
);

BossPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<BossPainter>()
    .single;

void main() {
  setUpAll(loadStyleFonts);

  testWidgets('his brow moves to the next temper and stays there', (
    tester,
  ) async {
    await tester.pumpWidget(
      _in(const Look(), const Boss(BossTemper.watching, size: 100)),
    );
    expect(_painter(tester).face.angle, 20);

    await tester.pumpWidget(
      _in(const Look(), const Boss(BossTemper.angry, size: 100)),
    );
    await tester.pump(const Duration(milliseconds: 60));
    expect(_painter(tester).face.angle, inExclusiveRange(20, 30));

    await tester.pumpAndSettle();
    expect(_painter(tester).face.angle, 30);
  });

  testWidgets('without animations he changes at once', (tester) async {
    await tester.pumpWidget(
      _in(
        const Look(),
        const Boss(BossTemper.watching, size: 100),
        still: true,
      ),
    );
    await tester.pumpWidget(
      _in(const Look(), const Boss(BossTemper.furious, size: 100), still: true),
    );
    await tester.pump();
    expect(_painter(tester).face.angle, 36);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('screen readers read the name, and skip him', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _in(
        const Look(),
        const Column(
          children: [
            BossName(style: TextStyle(fontFamily: 'Chango', fontSize: 40)),
            Boss(BossTemper.angry, pose: BossPose.fist, size: 100),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('El Patrón'), findsOneWidget);
    expect(find.semantics.byLabel(RegExp('.')), findsOne);
    handle.dispose();
  });

  testWidgets('the name fits in a narrow phone in every style', (tester) async {
    for (final style in PatronStyle.values) {
      final details = detailsOf(style);
      await tester.pumpWidget(
        _in(
          Look(style: style),
          SizedBox(
            width: 200,
            child: BossName(
              style: TextStyle(
                fontFamily: details.titleFamily,
                fontSize: details.h1 + 8,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: style.name);
      expect(tester.getSize(find.byType(BossName)).width, 200);
    }
  });

  testWidgets('every temper, pose and step between them can be drawn', (
    tester,
  ) async {
    for (final style in PatronStyle.values) {
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(
          _in(
            Look(style: style),
            Wrap(
              children: [
                for (final temper in BossTemper.values)
                  for (final pose in [null, ...BossPose.values])
                    Boss(temper, pose: pose, size: 60),
              ],
            ),
            brightness: brightness,
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
    for (final a in BossTemper.values) {
      for (final b in BossTemper.values) {
        // The spring goes past the end.
        for (final t in [.3, .7, 1.1]) {
          final face = BossFace.lerp(BossFace.of(a), BossFace.of(b), t);
          for (final path in [
            face.headPath,
            face.eyePath,
            face.pupilPath,
            face.browPath,
            face.monoclePath,
          ]) {
            expect(path.getBounds().isFinite, isTrue);
          }
        }
      }
    }
  });

  test('he stands out from the ground and the card in every look', () {
    for (final style in PatronStyle.values) {
      for (final main in [null, ...PatronColor.values]) {
        for (final accent in [null, ...PatronColor.values]) {
          for (final brightness in Brightness.values) {
            final look = Look(style: style, main: main, accent: accent);
            final theme = patronTheme(brightness, look);
            final drawing = detailsOf(style).boss;
            final colors = BossColors.of(theme, drawing);
            final scheme = theme.colorScheme;
            for (final ground in [scheme.background, scheme.card]) {
              for (final color in [colors.body, colors.brow]) {
                expect(
                  contrast(color, ground),
                  greaterThanOrEqualTo(3),
                  reason: '$style $main $accent $brightness',
                );
              }
            }
            if (drawing != BossDrawing.tubes) {
              expect(contrast(colors.pupil, colors.eye), greaterThan(4.5));
            }
            final onBand = BossColors.of(theme, drawing, onBand: true);
            expect(contrast(onBand.body, scheme.band), greaterThan(3));
          }
        }
      }
    }
  });
}
