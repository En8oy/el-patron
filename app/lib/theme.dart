import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'domain/look.dart';
import 'theme/palette.dart';

/// The dance poster theme: loud colors, a chunky title face, big controls.
/// See docs/superpowers/design/stage-1a.md.

const _titleFamily = 'Chango';
const _bodyFamily = 'Archivo';
const _radius = 14.0;
const _minTarget = 44.0;
const _borderWidth = 2.0;

/// The header band is the strip at the top of a screen and above a
/// call-out. The block card is [ShadColorScheme.card], used for a routine's
/// block. Screens read both from the theme, never from a hex value.
extension PatronColors on ShadColorScheme {
  Color get band => custom['band']!;
  Color get bandForeground => custom['bandForeground']!;

  /// The gold line under the band. In the other styles it is the band.
  Color get bandLine => custom['bandLine']!;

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
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString(asset));
    }
  });
}

TextStyle _title(double size, double height) => TextStyle(
  fontFamily: _titleFamily,
  fontWeight: FontWeight.w400,
  fontSize: size,
  height: height,
);

// The variation makes the one variable font file draw the requested weight.
TextStyle _body(double size, FontWeight weight, double height) => TextStyle(
  fontFamily: _bodyFamily,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  fontSize: size,
  height: height,
);

ShadThemeData patronTheme(Brightness brightness, [Look look = const Look()]) {
  final colors = colorsOf(look, brightness);
  const radius = BorderRadius.all(Radius.circular(_radius));
  final border = ShadBorder.all(
    width: _borderWidth,
    color: colors.border,
    radius: radius,
  );
  const target = ShadButtonSizeTheme(
    height: _minTarget,
    padding: EdgeInsets.symmetric(horizontal: 16),
  );
  final muted = _body(
    14,
    FontWeight.w400,
    1.4,
  ).copyWith(color: colors.mutedForeground);
  final option = _body(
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
      family: _bodyFamily,
      h1Large: _title(40, 1.08),
      h1: _title(32, 1.08),
      h2: _title(22, 1.15),
      h3: _title(21, 1.15),
      h4: _body(17, FontWeight.w700, 1.3),
      p: _body(17, FontWeight.w400, 1.35),
      blockquote: _body(16, FontWeight.w400, 1.4),
      table: _body(15, FontWeight.w400, 1.35),
      list: _body(16, FontWeight.w400, 1.4),
      lead: _body(16, FontWeight.w400, 1.4),
      large: _body(17, FontWeight.w600, 1.3),
      small: _body(15, FontWeight.w600, 1.3),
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
      style: _body(17, FontWeight.w600, 1.35),
      placeholderStyle: muted.copyWith(fontSize: 17, height: 1.35),
      fieldPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      fieldDecoration: ShadDecoration(border: border),
    ),
  );
}
