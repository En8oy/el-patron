/// What a style has that is not a color. See the table of section 4 of
/// docs/superpowers/specs/2026-12-22-styles-and-colors-design.md.
library;

import 'package:flutter/widgets.dart';

import '../domain/look.dart';
import 'stepped_border.dart';

/// What hangs from the lower edge of the band.
enum BandEdge {
  none,

  /// A row of small squares.
  squares,

  /// A line that glows, only in dark.
  glow,

  /// A thin line.
  line,
}

/// How a style draws El Patrón.
enum BossDrawing {
  /// Filled shapes.
  flat,

  /// Squares.
  pixels,

  /// Outlines, like tubes of light.
  tubes,

  /// Fine limbs, a pointed brow, a monocle and a cane.
  fine,
}

/// The fonts, sizes, shapes and effects of a style.
class StyleDetails {
  const StyleDetails({
    required this.titleFamily,
    required this.bodyFamily,
    required this.titleWeight,
    this.titleAxes = const [],
    required this.h1,
    required this.h2,
    required this.h3,
    required this.radius,
    required this.outline,
    required this.longestTitle,
    required this.longestHeading,
    required this.longestSection,
    required this.surface,
    required this.tag,
    required this.bandEdge,
    required this.boss,
    this.capHeight = .7,
    this.bandExtraPadding = 0,
    this.buttonStrip = 0,
    this.glows = false,
  });

  final String titleFamily, bodyFamily;
  final FontWeight titleWeight;

  /// The axes of the title font, if it is a variable one: `wght`, the weight,
  /// and `opsz`, which draws finer strokes the larger the text is.
  final List<String> titleAxes;

  /// The sizes of the titles.
  final double h1, h2, h3;

  /// Of the corners of outlined controls.
  final double radius;

  final double outline;

  /// The width of "Biblioteca" at [h1], and a little more for the space that
  /// the page adds between letters, which does not grow with the text.
  final double longestTitle;

  /// Like [longestTitle], for "Languages" as a heading, in font sizes.
  final double longestHeading;

  /// The width of "Biblioteca" in the bar, as the current section.
  final double longestSection;

  /// The shape of cards, filled buttons and selected choices.
  final OutlinedBorder surface;

  /// The shape of tags, and of the spot of the current section in the bars.
  final OutlinedBorder tag;

  final BandEdge bandEdge;

  /// How El Patrón is drawn.
  final BossDrawing boss;

  /// The height of the capitals of the title font, in font sizes.
  final double capHeight;

  /// Padding that the band has above and below, besides the usual.
  final double bandExtraPadding;

  /// The height of the darker strip along the bottom of a primary button.
  final double buttonStrip;

  /// Whether titles, bands and primary buttons glow. They do only in dark.
  final bool glows;

  bool glowsIn(Brightness brightness) => glows && brightness == Brightness.dark;

  /// The variations that draw a title of [size], or null for a font that has
  /// only one drawing.
  List<FontVariation>? titleVariations(double size) => titleAxes.isEmpty
      ? null
      : [
          for (final axis in titleAxes)
            FontVariation(
              axis,
              axis == 'opsz' ? size : titleWeight.value.toDouble(),
            ),
        ];
}

StyleDetails detailsOf(PatronStyle style) => switch (style) {
  PatronStyle.comic => _comic,
  PatronStyle.pixel => _pixel,
  PatronStyle.neon => _neon,
  PatronStyle.elegant => _elegant,
};

RoundedRectangleBorder _round(double radius) => RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(radius)),
);

final _comic = StyleDetails(
  titleFamily: 'Chango',
  bodyFamily: 'Archivo',
  titleWeight: FontWeight.w400,
  h1: 32,
  h2: 22,
  h3: 21,
  radius: 14,
  outline: 2,
  longestTitle: 222,
  longestHeading: 7.4,
  longestSection: 73,
  surface: _round(14),
  tag: const StadiumBorder(),
  bandEdge: BandEdge.none,
  boss: BossDrawing.flat,
);

final _pixel = StyleDetails(
  titleFamily: 'Pixelify Sans',
  bodyFamily: 'Archivo',
  titleWeight: FontWeight.w700,
  titleAxes: const ['wght'],
  h1: 36,
  h2: 26,
  h3: 25,
  radius: 0,
  outline: 3,
  longestTitle: 192,
  longestHeading: 5.8,
  longestSection: 73,
  surface: const SteppedBorder(),
  tag: _round(0),
  bandEdge: BandEdge.squares,
  boss: BossDrawing.pixels,
  buttonStrip: 6,
);

final _neon = StyleDetails(
  titleFamily: 'Righteous',
  bodyFamily: 'Figtree',
  titleWeight: FontWeight.w400,
  h1: 34,
  h2: 23,
  h3: 22,
  radius: 24,
  outline: 2,
  longestTitle: 168,
  longestHeading: 5.6,
  longestSection: 72,
  surface: _round(24),
  tag: const StadiumBorder(),
  bandEdge: BandEdge.glow,
  boss: BossDrawing.tubes,
  glows: true,
);

final _elegant = StyleDetails(
  titleFamily: 'Bodoni Moda',
  bodyFamily: 'Figtree',
  titleWeight: FontWeight.w500,
  titleAxes: const ['wght', 'opsz'],
  h1: 35,
  h2: 24,
  h3: 23,
  radius: 3,
  outline: 1,
  longestTitle: 174,
  longestHeading: 5.45,
  longestSection: 72,
  surface: _round(3),
  tag: _round(3),
  bandEdge: BandEdge.line,
  boss: BossDrawing.fine,
  capHeight: .75,
  bandExtraPadding: 8,
);

/// Gives the details of the style in use to the shared pieces that draw them.
class StyleScope extends InheritedWidget {
  const StyleScope({super.key, required this.details, required super.child});

  final StyleDetails details;

  /// Those of comic where there is no scope.
  static StyleDetails of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StyleScope>()?.details ??
      detailsOf(PatronStyle.comic);

  @override
  bool updateShouldNotify(StyleScope oldWidget) => details != oldWidget.details;
}
