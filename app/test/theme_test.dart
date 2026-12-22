import 'dart:math' as math;

import 'package:el_patron/domain/look.dart';
import 'package:el_patron/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'components/harness.dart';

double luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final la = luminance(a);
  final lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

const modes = [Brightness.light, Brightness.dark];

const families = [
  'Chango',
  'Archivo',
  'Pixelify Sans',
  'Righteous',
  'Bodoni Moda',
  'Figtree',
];

/// Makes the system light or dark until the end of the test.
void setBrightness(WidgetTester tester, Brightness brightness) {
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

void main() {
  group('text contrast', () {
    for (final mode in modes) {
      test('every text and ground pair reaches 4.5:1 in ${mode.name}', () {
        final c = patronTheme(mode).colorScheme;
        final pairs = <String, (Color, Color)>{
          'foreground on background': (c.foreground, c.background),
          'muted text on background': (c.mutedForeground, c.background),
          'text on block card': (c.cardForeground, c.card),
          'muted text on block card': (c.mutedForeground, c.card),
          'text on popover': (c.popoverForeground, c.popover),
          'text on primary': (c.primaryForeground, c.primary),
          'primary text on background': (c.primaryText, c.background),
          'primary text on block card': (c.primaryText, c.card),
          'text on secondary': (c.secondaryForeground, c.secondary),
          'text on muted': (c.mutedForeground, c.muted),
          'text on accent': (c.accentForeground, c.accent),
          'text on destructive': (c.destructiveForeground, c.destructive),
          'destructive text on background': (c.destructive, c.background),
          'destructive text on block card': (c.destructive, c.card),
          'text on header band': (c.bandForeground, c.band),
        };
        for (final entry in pairs.entries) {
          final (text, ground) = entry.value;
          expect(
            contrast(text, ground),
            greaterThanOrEqualTo(4.5),
            reason: entry.key,
          );
        }
      });

      test('the destructive color differs from primary in ${mode.name}', () {
        final c = patronTheme(mode).colorScheme;
        expect(c.destructive, isNot(c.primary));
        expect(contrast(c.destructive, c.primary), greaterThan(1.3));
      });

      test('borders stand out from the ground in ${mode.name}', () {
        final c = patronTheme(mode).colorScheme;
        expect(contrast(c.border, c.background), greaterThanOrEqualTo(3));
        expect(contrast(c.input, c.background), greaterThanOrEqualTo(3));
      });
    }
  });

  testWidgets('the cursor can be seen with yellow buttons', (tester) async {
    // In light, yellow is far too pale to be a thin line on the ground.
    final theme = patronTheme(
      Brightness.light,
      const Look(accent: PatronColor.yellow),
    );
    await tester.pumpWidget(
      testApp(
        home: ShadTheme(data: theme, child: const ShadInput()),
      ),
    );
    final cursor = tester
        .widget<EditableText>(find.byType(EditableText))
        .cursorColor;
    expect(cursor, theme.colorScheme.primaryText);
    expect(
      contrast(cursor, theme.colorScheme.background),
      greaterThanOrEqualTo(3),
    );
  });

  group('fonts', () {
    testWidgets('the six families are declared and their files bundled', (
      tester,
    ) async {
      final manifest = await rootBundle.loadString('FontManifest.json');
      for (final family in families) {
        expect(manifest, contains('"family":"$family"'));
      }
      for (final asset in [
        'assets/fonts/Chango-Regular.ttf',
        'assets/fonts/Archivo-Variable.ttf',
        'assets/fonts/PixelifySans-Variable.ttf',
        'assets/fonts/Righteous-Regular.ttf',
        'assets/fonts/BodoniModa-Variable.ttf',
        'assets/fonts/Figtree-Variable.ttf',
        'assets/fonts/OFL-chango.txt',
        'assets/fonts/OFL-archivo.txt',
        'assets/fonts/OFL-pixelify-sans.txt',
        'assets/fonts/OFL-righteous.txt',
        'assets/fonts/OFL-bodoni-moda.txt',
        'assets/fonts/OFL-figtree.txt',
      ]) {
        expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(0));
      }
    });

    testWidgets('titles use Chango and the rest uses Archivo', (tester) async {
      final text = patronTheme(Brightness.light).textTheme;
      expect(text.h1.fontFamily, 'Chango');
      expect(text.h2.fontFamily, 'Chango');
      expect(text.p.fontFamily, 'Archivo');
      expect(text.small.fontFamily, 'Archivo');
      expect(text.muted.fontFamily, 'Archivo');
    });

    // Each has one file for every weight.
    for (final (family, style) in [
      ('Archivo', PatronStyle.comic),
      ('Figtree', PatronStyle.neon),
    ]) {
      test('weights 400 to 700 of $family render differently', () async {
        // flutter test does not load the app fonts by itself.
        await loadBodyFont(style);

        final text = patronTheme(
          Brightness.light,
          Look(style: style),
        ).textTheme;
        final widths = [
          for (final style in [text.p, text.large, text.h4])
            (TextPainter(
                  text: TextSpan(
                    text: 'Push-ups at noon, every hour',
                    style: style,
                  ),
                  textDirection: TextDirection.ltr,
                )..layout()).width /
                style.fontSize!,
        ];
        // Weights 400, 600 and 700, as width per em: each is wider than the
        // last.
        expect(widths[0], lessThan(widths[1]));
        expect(widths[1], lessThan(widths[2]));
      });
    }

    test('the licenses are listed on the license page', () async {
      registerFontLicenses();
      final packages = <String>{};
      await for (final entry in LicenseRegistry.licenses) {
        packages.addAll(entry.packages);
      }
      expect(packages, containsAll(families));
    });
  });

  group('control text', () {
    for (final mode in modes) {
      testWidgets(
        'labels are 15 at weight 600 and text is ink in ${mode.name}',
        (tester) async {
          setBrightness(tester, mode);
          await tester.pumpWidget(
            testApp(
              home: Center(
                child: Column(
                  children: [
                    ShadButton(onPressed: () {}, child: const Text('Start')),
                    ShadButton.outline(
                      onPressed: () {},
                      child: const Text('Cancel'),
                    ),
                    ShadButton.ghost(
                      onPressed: () {},
                      child: const Text('Skip'),
                    ),
                    const ShadInput(initialValue: '10'),
                  ],
                ),
              ),
            ),
          );
          final colors = patronTheme(mode).colorScheme;
          for (final (label, color) in [
            ('Start', colors.primaryForeground),
            ('Cancel', colors.foreground),
            ('Skip', colors.foreground),
          ]) {
            final style = DefaultTextStyle.of(tester.element(find.text(label)))
                .style;
            expect(style.fontSize, 15, reason: label);
            expect(style.fontWeight, FontWeight.w600, reason: label);
            expect(style.color, color, reason: label);
          }
          // Typed text must not look like a placeholder.
          final input = tester.widget<EditableText>(find.byType(EditableText));
          expect(input.style.color, colors.foreground);
        },
      );
    }
  });

  group('touch targets', () {
    for (final mode in modes) {
      testWidgets('buttons and inputs are at least 44 high in ${mode.name}', (
        tester,
      ) async {
        setBrightness(tester, mode);
        await tester.pumpWidget(
          testApp(
            home: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ShadButton(key: const Key('primary'), child: Text('Start')),
                  ShadButton.outline(
                    key: const Key('outline'),
                    child: Text('Cancel'),
                  ),
                  ShadButton.destructive(
                    key: const Key('destructive'),
                    child: Text('Delete'),
                  ),
                  ShadButton(
                    key: const Key('small'),
                    size: ShadButtonSize.sm,
                    child: Text('Edit'),
                  ),
                  ShadIconButton(
                    key: const Key('icon'),
                    icon: Icon(LucideIcons.plus),
                  ),
                  const SizedBox(
                    width: 240,
                    child: ShadInput(key: Key('input'), initialValue: '10'),
                  ),
                ],
              ),
            ),
          ),
        );
        for (final key in [
          'primary',
          'outline',
          'destructive',
          'small',
          'icon',
          'input',
        ]) {
          final size = tester.getSize(find.byKey(Key(key)));
          expect(size.height, greaterThanOrEqualTo(44), reason: key);
        }
        expect(
          tester.getSize(find.byKey(const Key('icon'))).width,
          greaterThanOrEqualTo(44),
        );
      });
    }
  });
}
