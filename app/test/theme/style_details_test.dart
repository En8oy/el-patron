import 'package:el_patron/domain/look.dart';
import 'package:el_patron/theme.dart';
import 'package:el_patron/theme/stepped_border.dart';
import 'package:el_patron/theme/style_details.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../components/harness.dart';

/// The table of styles of section 4 of the spec.
const table = {
  PatronStyle.comic: (
    title: 'Chango',
    body: 'Archivo',
    weight: FontWeight.w400,
    sizes: [32.0, 22.0, 21.0],
    radius: 14.0,
    outline: 2.0,
  ),
  PatronStyle.pixel: (
    title: 'Pixelify Sans',
    body: 'Archivo',
    weight: FontWeight.w700,
    sizes: [36.0, 26.0, 25.0],
    radius: 0.0,
    outline: 3.0,
  ),
  PatronStyle.neon: (
    title: 'Righteous',
    body: 'Figtree',
    weight: FontWeight.w400,
    sizes: [34.0, 23.0, 22.0],
    radius: 24.0,
    outline: 2.0,
  ),
  PatronStyle.elegant: (
    title: 'Bodoni Moda',
    body: 'Figtree',
    weight: FontWeight.w500,
    sizes: [35.0, 24.0, 23.0],
    radius: 3.0,
    outline: 1.0,
  ),
};

double widthOf(String text, TextStyle style) => (TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: TextDirection.ltr,
)..layout()).width;

void main() {
  group('details', () {
    for (final MapEntry(key: style, value: row) in table.entries) {
      test('${style.name} has the fonts, sizes and corners of the spec', () {
        final details = detailsOf(style);
        expect(details.titleFamily, row.title);
        expect(details.bodyFamily, row.body);
        expect(details.titleWeight, row.weight);
        expect([details.h1, details.h2, details.h3], row.sizes);
        expect(details.radius, row.radius);
        expect(details.outline, row.outline);
      });
    }

    test('each style has its shapes and effects', () {
      RoundedRectangleBorder round(double radius) => RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(radius)),
      );
      final shapes = {
        for (final style in PatronStyle.values)
          style: (detailsOf(style).surface, detailsOf(style).tag),
      };
      expect(shapes, {
        PatronStyle.comic: (round(14), const StadiumBorder()),
        PatronStyle.pixel: (const SteppedBorder(), round(0)),
        PatronStyle.neon: (round(24), const StadiumBorder()),
        PatronStyle.elegant: (round(3), round(3)),
      });
      final effects = [
        for (final style in PatronStyle.values)
          (
            detailsOf(style).barSpotIsBand,
            detailsOf(style).bandEdge,
            detailsOf(style).bandExtraPadding,
            detailsOf(style).buttonStrip,
            detailsOf(style).glows,
          ),
      ];
      expect(effects, [
        (true, BandEdge.none, 0.0, 0.0, false),
        (false, BandEdge.squares, 0.0, 6.0, false),
        (false, BandEdge.glow, 0.0, 0.0, true),
        (false, BandEdge.line, 8.0, 0.0, false),
      ]);
    });

    test('comic keeps the widths of its longest words', () {
      final details = detailsOf(PatronStyle.comic);
      expect(details.longestTitle, 222);
      expect(details.longestHeading, 7.4);
      expect(details.longestSection, 73);
    });
  });

  group('the longest words', () {
    for (final style in PatronStyle.values) {
      test(
        'fit in the widths of ${style.name}, without much to spare',
        () async {
          await loadTitleFont(style);
          await loadBodyFont(style);
          final details = detailsOf(style);
          final text = patronTheme(
            Brightness.light,
            Look(style: style),
          ).textTheme;

          void fits(double width, double limit, String word) {
            expect(width, lessThanOrEqualTo(limit), reason: word);
            expect(limit, lessThanOrEqualTo(width * 1.1), reason: word);
          }

          fits(widthOf('Biblioteca', text.h1), details.longestTitle, 'title');
          for (final heading in [text.h2, text.h3]) {
            fits(
              widthOf('Languages', heading) / heading.fontSize!,
              details.longestHeading,
              'heading of ${heading.fontSize}',
            );
          }
          // As the bars of the home screen write the current section.
          fits(
            widthOf(
              'Biblioteca',
              text.h4.copyWith(fontSize: text.small.fontSize),
            ),
            details.longestSection,
            'section',
          );
        },
      );
    }
  });

  group('the theme of a style', () {
    for (final MapEntry(key: style, value: row) in table.entries) {
      for (final mode in Brightness.values) {
        test('${style.name} has its fonts and corners in ${mode.name}', () {
          final theme = patronTheme(mode, Look(style: style));
          final text = theme.textTheme;
          final radius = BorderRadius.all(Radius.circular(row.radius));

          expect(
            [text.h1.fontSize, text.h2.fontSize, text.h3.fontSize],
            [...row.sizes],
          );
          for (final title in [text.h1Large, text.h1, text.h2, text.h3]) {
            expect(title.fontFamily, row.title);
            expect(title.fontWeight, row.weight);
          }
          for (final body in [
            text.h4,
            text.p,
            text.small,
            text.large,
            text.muted,
            theme.inputTheme.style!,
            theme.inputTheme.placeholderStyle!,
            theme.optionTheme.textStyle!,
            theme.timePickerTheme.style!,
            theme.timePickerTheme.placeholderStyle!,
          ]) {
            expect(body.fontFamily, row.body);
          }

          expect(theme.radius, radius);
          for (final border in [
            theme.outlineButtonTheme.decoration!.border!,
            theme.inputTheme.decoration!.border!,
            theme.selectTheme.decoration!.border!,
            theme.timePickerTheme.fieldDecoration!.border!,
          ]) {
            expect(border.radius, radius);
            expect(border.top!.width, row.outline);
          }
        });
      }
    }

    test('titles of a variable font are drawn in their weight', () {
      List<FontVariation>? variations(PatronStyle style) => patronTheme(
        Brightness.light,
        Look(style: style),
      ).textTheme.h1.fontVariations;

      expect(variations(PatronStyle.comic), isNull);
      expect(variations(PatronStyle.neon), isNull);
      expect(variations(PatronStyle.pixel), const [FontVariation('wght', 700)]);
      // Bodoni also draws finer strokes the larger it is.
      expect(variations(PatronStyle.elegant), const [
        FontVariation('wght', 500),
        FontVariation('opsz', 35),
      ]);
      expect(
        patronTheme(
          Brightness.light,
          const Look(style: PatronStyle.elegant),
        ).textTheme.h3.fontVariations,
        const [FontVariation('wght', 500), FontVariation('opsz', 23)],
      );
    });
  });

  testWidgets('without a scope the details are those of comic', (tester) async {
    late StyleDetails found;
    final reader = Builder(
      builder: (context) {
        found = StyleScope.of(context);
        return const SizedBox();
      },
    );
    await tester.pumpWidget(reader);
    expect(found, same(detailsOf(PatronStyle.comic)));

    await tester.pumpWidget(
      StyleScope(details: detailsOf(PatronStyle.neon), child: reader),
    );
    expect(found, same(detailsOf(PatronStyle.neon)));
  });

  group('the stepped corner', () {
    /// Expects [path] to hold or not each point near the top left corner of a
    /// square of [size], and the same near the other three.
    void expectCorners(
      Path path,
      double size, {
      required List<Offset> outside,
      required List<Offset> inside,
    }) {
      for (final (points, held) in [(outside, false), (inside, true)]) {
        for (final p in points) {
          for (final point in [
            p,
            Offset(size - p.dx, p.dy),
            Offset(p.dx, size - p.dy),
            Offset(size - p.dx, size - p.dy),
          ]) {
            expect(path.contains(point), held, reason: '$point');
          }
        }
      }
    }

    test('cuts two steps of 4 from each corner', () {
      expectCorners(
        const SteppedBorder().getOuterPath(const Rect.fromLTWH(0, 0, 40, 40)),
        40,
        outside: const [Offset(1, 1), Offset(5, 1), Offset(1, 5)],
        inside: const [
          Offset(5, 5),
          Offset(9, 1),
          Offset(1, 9),
          Offset(20, 20),
        ],
      );
    });

    test('has smaller steps in a box too small for them', () {
      expectCorners(
        const SteppedBorder().getOuterPath(const Rect.fromLTWH(0, 0, 8, 8)),
        8,
        outside: const [Offset(1, 1), Offset(3, 1), Offset(1, 3)],
        inside: const [Offset(3, 3), Offset(4, 4)],
      );
    });

    testWidgets('draws its outline along the steps', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: SteppedBorder(side: BorderSide(width: 2)),
            ),
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      );
      expect(
        find.byType(DecoratedBox),
        paints..path(
          includes: const [Offset(9, 1), Offset(5, 5), Offset(39, 20)],
          excludes: const [Offset(1, 1), Offset(20, 20), Offset(10, 10)],
        ),
      );
    });
  });
}
