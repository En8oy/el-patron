/// The colors of every look. See
/// docs/superpowers/specs/2026-12-22-styles-and-colors-design.md.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/look.dart';
import 'oklch.dart';

const _white = Color(0xFFFFFFFF);

const _colors = <PatronColor, Oklch>{
  PatronColor.red: (l: .55, c: .20, h: 25),
  PatronColor.orange: (l: .70, c: .17, h: 55),
  PatronColor.yellow: (l: .85, c: .17, h: 90),
  PatronColor.green: (l: .55, c: .14, h: 150),
  PatronColor.turquoise: (l: .64, c: .11, h: 195),
  PatronColor.blue: (l: .52, c: .20, h: 262),
  PatronColor.purple: (l: .50, c: .22, h: 295),
  PatronColor.pink: (l: .57, c: .22, h: 355),
  PatronColor.gray: (l: .42, c: 0, h: 0),
};

/// The spot of a color in Settings.
Color swatchOf(PatronColor color) => toColor(_underText(_colors[color]!));

/// The colors that the two chosen ones replace.
typedef _Palette = ({
  Color ground,
  Color ink,
  Color muted,
  Color band,
  Color bandInk,
  Color card,
  Color primary,
  Color onPrimary,
  Color border,
});

_Palette _original(PatronStyle style, Brightness brightness) {
  final light = brightness == Brightness.light;
  return switch (style) {
    PatronStyle.comic when light => (
      ground: _white,
      ink: const Color(0xFF1B1208),
      muted: const Color(0xFF5E5140),
      band: const Color(0xFFFFC31F),
      bandInk: const Color(0xFF1B1208),
      card: const Color(0xFFFFF0C2),
      primary: const Color(0xFFD10050),
      onPrimary: _white,
      border: const Color(0xFF1B1208),
    ),
    PatronStyle.comic => (
      ground: const Color(0xFF1B1208),
      ink: const Color(0xFFFFF3D1),
      muted: const Color(0xFFD6C39A),
      band: const Color(0xFFD10050),
      bandInk: _white,
      card: const Color(0xFF3A2912),
      primary: const Color(0xFFFFC31F),
      onPrimary: const Color(0xFF1B1208),
      border: const Color(0xFF8A7443),
    ),
    PatronStyle.pixel when light => (
      ground: const Color(0xFFEDF3FB),
      ink: const Color(0xFF1C2150),
      muted: const Color(0xFF50568A),
      band: const Color(0xFF4353D0),
      bandInk: _white,
      card: const Color(0xFFD3E0F7),
      primary: const Color(0xFFC42847),
      onPrimary: _white,
      border: const Color(0xFF1C2150),
    ),
    PatronStyle.pixel => (
      ground: const Color(0xFF14173A),
      ink: const Color(0xFFEAF0FF),
      muted: const Color(0xFFA9B4E6),
      band: const Color(0xFF1D7A55),
      bandInk: _white,
      card: const Color(0xFF232859),
      primary: const Color(0xFFFFD23F),
      onPrimary: const Color(0xFF14173A),
      border: const Color(0xFF7482D8),
    ),
    PatronStyle.neon when light => (
      ground: const Color(0xFFF8F5FF),
      ink: const Color(0xFF1E1440),
      muted: const Color(0xFF5F5486),
      band: const Color(0xFF5B21C9),
      bandInk: _white,
      card: const Color(0xFFE9E0FF),
      primary: const Color(0xFFC4147A),
      onPrimary: _white,
      border: const Color(0xFF5B21C9),
    ),
    PatronStyle.neon => (
      ground: const Color(0xFF0B0818),
      ink: const Color(0xFFF1ECFF),
      muted: const Color(0xFFABA0D0),
      band: const Color(0xFF150D30),
      bandInk: const Color(0xFFFF7CC0),
      card: const Color(0xFF1A1238),
      primary: const Color(0xFF3DE8EC),
      onPrimary: const Color(0xFF0B0818),
      border: const Color(0xFF6D4BD8),
    ),
    PatronStyle.elegant when light => (
      ground: const Color(0xFFF8FAF8),
      ink: const Color(0xFF13251E),
      muted: const Color(0xFF52655C),
      band: const Color(0xFF12382B),
      bandInk: const Color(0xFFF3E9CF),
      card: const Color(0xFFE7EEE9),
      primary: const Color(0xFF12382B),
      onPrimary: const Color(0xFFF3E9CF),
      border: const Color(0xFF8FA398),
    ),
    PatronStyle.elegant => (
      ground: const Color(0xFF0C1512),
      ink: const Color(0xFFEDEBE0),
      muted: const Color(0xFFA3B3AA),
      band: const Color(0xFF0F241C),
      bandInk: const Color(0xFFE3C988),
      card: const Color(0xFF15261F),
      primary: const Color(0xFFE3C988),
      onPrimary: const Color(0xFF0C1512),
      border: const Color(0xFF4E665A),
    ),
  };
}

/// The color scheme of [look], in light or dark.
ShadColorScheme colorsOf(Look look, Brightness brightness) {
  final light = brightness == Brightness.light;
  var palette = _original(look.style, brightness);
  if (look.main case final main?) {
    palette = _tinted(palette, look, _colors[main]!, brightness);
  }
  final (
    :ground,
    :ink,
    :muted,
    :band,
    :bandInk,
    :card,
    :primary,
    :onPrimary,
    :border,
  ) = palette;
  final grounds = [ground, card];

  var button = primary;
  var onButton = onPrimary;
  // The button color as text, icon or ring, before it is made readable.
  var asText = primary;
  if (look.accent case final accent?) {
    var base = _colors[accent]!;
    if (look.style == PatronStyle.neon && !light) {
      base = (l: .82, c: base.c, h: base.h);
    } else if (look.style == PatronStyle.elegant) {
      base = (l: base.l, c: math.min(base.c, .12), h: base.h);
    }
    asText = toColor(base);
    // In dark it also has to stand out from what it is on.
    final standing = light ? asText : readable(asText, grounds, brightness, 3);
    (button, onButton) = _inked(_underText(toOklch(standing)));
  }
  final primaryText = readable(asText, grounds, brightness);

  var destructive = readable(
    light ? const Color(0xFF8F2D00) : const Color(0xFFFF8A65),
    grounds,
    brightness,
  );
  if (destructive == button) {
    final shade = toOklch(destructive);
    destructive = toColor((
      l: shade.l + (light ? -.01 : .01),
      c: shade.c,
      h: shade.h,
    ));
  }

  final line = readable(border, [ground], brightness, 3);
  final popover = light ? ground : card;

  // A button on the band turns it inside out under the pointer and keeps its
  // ring in the ink of the band: those two read on each other in every look.
  // Comic with its original colors keeps the card and the ring of the rest.
  final asBefore = look == const Look();

  // The other bands nearly vanish on a dark ground, so the bars use the buttons.
  final (barSpot, onBarSpot) = look.style == PatronStyle.comic
      ? (band, bandInk)
      : (button, onButton);

  return ShadColorScheme(
    background: ground,
    foreground: ink,
    card: card,
    cardForeground: ink,
    popover: popover,
    popoverForeground: ink,
    primary: button,
    primaryForeground: onButton,
    secondary: card,
    secondaryForeground: ink,
    muted: card,
    mutedForeground: muted,
    accent: card,
    accentForeground: ink,
    destructive: destructive,
    destructiveForeground: ground,
    border: line,
    input: line,
    ring: primaryText,
    selection: primaryText.withAlpha(0x40),
    custom: {
      'band': band,
      'bandForeground': bandInk,
      'bandHover': asBefore ? card : bandInk,
      'bandHoverForeground': asBefore ? bandInk : band,
      'bandRing': asBefore ? primaryText : bandInk,
      'bandLine': _bandLine(look, band),
      'barSpot': barSpot,
      'barSpotForeground': onBarSpot,
      'primaryText': primaryText,
    },
  );
}

/// [original] with everything that belongs to the main color painted in it.
_Palette _tinted(
  _Palette original,
  Look look,
  Oklch main,
  Brightness brightness,
) {
  final light = brightness == Brightness.light;
  // A gray stays gray in every role.
  final k = main.c == 0 ? 0.0 : 1.0;
  Color shade(double l, double c) => toColor((l: l, c: c * k, h: main.h));

  final ink = light ? shade(.23, .04) : shade(.96, .012);

  final Color band;
  final Color bandInk;
  switch (look.style) {
    case PatronStyle.comic || PatronStyle.pixel:
      (band, bandInk) = _inked(_underText(main));
    case PatronStyle.neon when light:
      (band, bandInk) = _inked((
        l: math.min(main.l, .46),
        c: main.c,
        h: main.h,
      ));
    case PatronStyle.neon:
      band = shade(.20, .06);
      bandInk = readable(shade(.78, main.c), [band], brightness);
    case PatronStyle.elegant:
      band = toColor((
        l: light ? .32 : .25,
        c: math.min(main.c, .07),
        h: main.h,
      ));
      // Softly in the hue of the buttons, or a cream with the original ones.
      final accent = look.accent == null ? null : _colors[look.accent]!;
      final gray = (accent ?? main).c == 0;
      bandInk = toColor((l: .93, c: gray ? 0 : .04, h: accent?.h ?? 90));
  }

  return (
    ground: light ? shade(.98, .008) : shade(.19, .03),
    ink: ink,
    muted: light ? shade(.45, .05) : shade(.77, .04),
    band: band,
    bandInk: bandInk,
    card: light ? shade(.93, .035) : shade(.28, .05),
    primary: original.primary,
    onPrimary: original.onPrimary,
    border: !light
        ? shade(.60, .08)
        : look.style == PatronStyle.elegant
        ? shade(.65, .04)
        : ink,
  );
}

/// The gold line under the band of elegant. The other styles have none of
/// their own, so it is the band.
Color _bandLine(Look look, Color band) {
  if (look.style != PatronStyle.elegant) return band;
  if (look.accent case final accent?) {
    final color = _colors[accent]!;
    return toColor((l: .74, c: math.min(color.c, .11), h: color.h));
  }
  return const Color(0xFFC9A95C);
}

/// The color of [fill] and what is written on it: the dark ink of its hue or
/// white, the one that contrasts more.
(Color, Color) _inked(Oklch fill) {
  final color = toColor(fill);
  // A gray read back from a color keeps a trace of chroma.
  final dark = toColor((l: .2, c: fill.c < .001 ? 0 : .02, h: fill.h));
  final ink = contrast(dark, color) >= contrast(_white, color) ? dark : _white;
  return (color, ink);
}

/// [fill], lighter if neither ink reaches 4.5:1 on it.
Oklch _underText(Oklch fill) {
  var result = fill;
  while (result.l < 1) {
    final (color, ink) = _inked(result);
    if (contrast(ink, color) >= 4.5) break;
    result = (l: result.l + .01, c: result.c, h: result.h);
  }
  return result;
}
