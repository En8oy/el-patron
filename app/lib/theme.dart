import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'domain/look.dart';
import 'theme/palette.dart';
import 'theme/style_details.dart';

/// The theme of a look. Comic, the first one, is a dance poster: loud colors, a
/// chunky title face, big controls. See docs/superpowers/design/stage-1a.md.

const _minTarget = 44.0;

/// The header band is the strip at the top of a screen and above a
/// call-out. The block card is [ShadColorScheme.card], used for a routine's
/// block. Screens read both from the theme, never from a hex value.
extension PatronColors on ShadColorScheme {
  Color get band => custom['band']!;
  Color get bandForeground => custom['bandForeground']!;

  /// A button on the band, under the pointer: its fill and its label.
  Color get bandHover => custom['bandHover']!;
  Color get bandHoverForeground => custom['bandHoverForeground']!;

  /// The focus ring on the band, where [ring] may not read.
  Color get bandRing => custom['bandRing']!;

  /// The gold line under the band. In the other styles it is the band.
  Color get bandLine => custom['bandLine']!;

  /// Behind the icon of the current section in the bars, and that icon.
  Color get barSpot => custom['barSpot']!;
  Color get barSpotForeground => custom['barSpotForeground']!;

  /// [primary] where it is text, an icon or a ring on the ground: a shade of
  /// it that reads there. [primary] itself is only a fill.
  Color get primaryText => custom['primaryText']!;
}

/// Lists the licenses of the bundled fonts on Flutter's license page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (name, asset) in [
      ('Chango', 'assets/fonts/OFL-chango.txt'),
      ('Archivo', 'assets/fonts/OFL-archivo.txt'),
      ('Pixelify Sans', 'assets/fonts/OFL-pixelify-sans.txt'),
      ('Righteous', 'assets/fonts/OFL-righteous.txt'),
      ('Bodoni Moda', 'assets/fonts/OFL-bodoni-moda.txt'),
      ('Figtree', 'assets/fonts/OFL-figtree.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString(asset));
    }
  });
}

TextStyle _title(StyleDetails details, double size, double height) => TextStyle(
  fontFamily: details.titleFamily,
  fontWeight: details.titleWeight,
  fontVariations: details.titleVariations(size),
  fontSize: size,
  height: height,
);

// The variation makes the one variable font file draw the requested weight.
TextStyle _body(
  StyleDetails details,
  double size,
  FontWeight weight,
  double height,
) => TextStyle(
  fontFamily: details.bodyFamily,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  fontSize: size,
  height: height,
);

ShadThemeData patronTheme(Brightness brightness, [Look look = const Look()]) {
  final colors = colorsOf(look, brightness);
  final details = detailsOf(look.style);
  final radius = BorderRadius.all(Radius.circular(details.radius));
  final border = ShadBorder.all(
    width: details.outline,
    color: colors.border,
    radius: radius,
  );
  const target = ShadButtonSizeTheme(
    height: _minTarget,
    padding: EdgeInsets.symmetric(horizontal: 16),
  );
  final muted = _body(
    details,
    14,
    FontWeight.w400,
    1.4,
  ).copyWith(color: colors.mutedForeground);
  final option = _body(
    details,
    17,
    FontWeight.w600,
    1.35,
  ).copyWith(color: colors.popoverForeground);

  return ShadThemeData(
    brightness: brightness,
    colorScheme: colors,
    radius: radius,
    // Not merged with the package defaults, which carry their own spacing.
    textTheme: ShadTextTheme.custom(
      canMerge: false,
      family: details.bodyFamily,
      // The spec gives no size for it: as much above h1 as in comic.
      h1Large: _title(details, details.h1 + 8, 1.08),
      h1: _title(details, details.h1, 1.08),
      h2: _title(details, details.h2, 1.15),
      h3: _title(details, details.h3, 1.15),
      h4: _body(details, 17, FontWeight.w700, 1.3),
      p: _body(details, 17, FontWeight.w400, 1.35),
      blockquote: _body(details, 16, FontWeight.w400, 1.4),
      table: _body(details, 15, FontWeight.w400, 1.35),
      list: _body(details, 16, FontWeight.w400, 1.4),
      lead: _body(details, 16, FontWeight.w400, 1.4),
      large: _body(details, 17, FontWeight.w600, 1.3),
      small: _body(details, 15, FontWeight.w600, 1.3),
      muted: muted,
    ),
    buttonSizesTheme: const ShadButtonSizesTheme(
      regular: target,
      sm: target,
      lg: ShadButtonSizeTheme(
        height: 54,
        padding: EdgeInsets.symmetric(horizontal: 24),
      ),
      icon: ShadButtonSizeTheme(
        height: _minTarget,
        width: _minTarget,
        padding: EdgeInsets.zero,
      ),
    ),
    outlineButtonTheme: ShadButtonTheme(
      foregroundColor: colors.foreground,
      hoverForegroundColor: colors.foreground,
      decoration: ShadDecoration(border: border),
    ),
    ghostButtonTheme: ShadButtonTheme(
      foregroundColor: colors.foreground,
      hoverForegroundColor: colors.foreground,
    ),
    inputTheme: ShadInputTheme(
      // The default is the fill color, too pale for a thin line in some looks.
      cursorColor: colors.primaryText,
      style: _body(
        details,
        17,
        FontWeight.w400,
        1.35,
      ).copyWith(color: colors.foreground),
      placeholderStyle: muted,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      constraints: const BoxConstraints(minHeight: _minTarget - 2 * 10),
      decoration: ShadDecoration(border: border),
    ),
    selectTheme: ShadSelectTheme(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: ShadDecoration(border: border),
    ),
    optionTheme: ShadOptionTheme(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      textStyle: option,
      selectedTextStyle: option,
      // The accent color is the popover color in dark mode.
      hoveredBackgroundColor: colors.selection,
    ),
    timePickerTheme: ShadTimePickerTheme(
      style: _body(details, 17, FontWeight.w600, 1.35),
      placeholderStyle: muted.copyWith(fontSize: 17, height: 1.35),
      fieldPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      fieldDecoration: ShadDecoration(border: border),
    ),
  );
}

/// [theme] for what is drawn on the band, where outline buttons have colors of
/// their own, also under the pointer and for the focus ring.
ShadThemeData onBand(ShadThemeData theme, StyleDetails details) {
  final colors = theme.colorScheme;
  return theme.copyWith(
    outlineButtonTheme: theme.outlineButtonTheme.merge(
      ShadButtonTheme(
        foregroundColor: colors.bandForeground,
        hoverForegroundColor: colors.bandHoverForeground,
        hoverBackgroundColor: colors.bandHover,
        decoration: ShadDecoration(
          border: ShadBorder.all(
            width: details.outline,
            color: colors.bandForeground,
            radius: theme.radius,
          ),
          // Only the color changes: the rest of the ring is the theme's.
          secondaryFocusedBorder: ShadBorder.all(
            width: 2,
            color: colors.bandRing,
          ),
        ),
      ),
    ),
  );
}
