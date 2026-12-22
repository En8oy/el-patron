/// Colors as lightness, chroma and hue, in which a color can be made lighter
/// or darker without turning into another.
library;

import 'dart:math' as math;
import 'dart:ui';

/// Lightness from 0 to 1, chroma from 0 and hue in degrees, in OKLCH.
typedef Oklch = ({double l, double c, double h});

/// The color of the screen. One that it cannot show loses chroma until it can.
Color toColor(Oklch color) {
  final radians = color.h * math.pi / 180;
  for (var chroma = color.c; ; chroma -= .005) {
    final c = math.max(chroma, 0.0);
    final a = c * math.cos(radians);
    final b = c * math.sin(radians);
    final l = _cube(color.l + .3963377774 * a + .2158037573 * b);
    final m = _cube(color.l - .1055613458 * a - .0638541728 * b);
    final s = _cube(color.l - .0894841775 * a - 1.2914855480 * b);
    final linear = [
      4.0767416621 * l - 3.3077115913 * m + .2309699292 * s,
      -1.2684380046 * l + 2.6097574011 * m - .3413193965 * s,
      -.0041960863 * l - .7034186147 * m + 1.7076147010 * s,
    ];
    if (c == 0 || linear.every((v) => v >= -.002 && v <= 1.002)) {
      final [red, green, blue] = [for (final v in linear) _encode(v)];
      return Color.fromARGB(255, red, green, blue);
    }
  }
}

Oklch toOklch(Color color) {
  final r = _decode(color.r);
  final g = _decode(color.g);
  final b = _decode(color.b);
  final l = _cubeRoot(.4122214708 * r + .5363325363 * g + .0514459929 * b);
  final m = _cubeRoot(.2119034982 * r + .6806995451 * g + .1073969566 * b);
  final s = _cubeRoot(.0883024619 * r + .2817188376 * g + .6299787005 * b);
  final x = 1.9779984951 * l - 2.4285922050 * m + .4505937099 * s;
  final y = .0259040371 * l + .7827717662 * m - .8086757660 * s;
  return (
    l: .2104542553 * l + .7936177850 * m - .0040720468 * s,
    c: math.sqrt(x * x + y * y),
    h: math.atan2(y, x) * 180 / math.pi,
  );
}

/// The contrast ratio of WCAG, from 1 to 21.
double contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + .05) / (math.min(first, second) + .05);
}

/// [color] as it is if it reaches [target] on every one of [grounds]. If not,
/// its lightness moves away from them until it does: towards dark in light
/// mode and towards light in dark mode.
Color readable(
  Color color,
  List<Color> grounds,
  Brightness brightness, [
  double target = 4.5,
]) {
  final step = brightness == Brightness.light ? -.01 : .01;
  var shade = toOklch(color);
  var result = color;
  while (grounds.any((ground) => contrast(result, ground) < target) &&
      shade.l >= 0 &&
      shade.l <= 1) {
    shade = (l: shade.l + step, c: shade.c, h: shade.h);
    result = toColor(shade);
  }
  return result;
}

double _cube(double v) => v * v * v;

double _cubeRoot(double v) => math.pow(v, 1 / 3).toDouble();

// The transfer function of sRGB, both ways.
int _encode(double linear) {
  final v = linear.clamp(0.0, 1.0);
  final encoded = v <= .0031308
      ? 12.92 * v
      : 1.055 * math.pow(v, 1 / 2.4) - .055;
  return (encoded * 255).round();
}

double _decode(double v) =>
    v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
