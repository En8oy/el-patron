/// The shape of the face of El Patrón, without its color or style.
library;

import 'dart:math' as math;
import 'dart:ui';

/// How El Patrón is feeling.
enum BossTemper { watching, suspicious, angry, furious, proud, asleep }

/// The face as numbers, so that one can turn into another.
///
/// Everything is in a square of 256, which the brow leaves a little. The face
/// is the Ó of the name: a ring that is also an eye, and an accent that is also
/// a brow. Distances go up from the center of the ring, square to the brow.
class BossFace {
  const BossFace({
    required this.angle,
    this.cut = ringRadius,
    required this.lid,
    this.lower = 80,
    required this.eye,
    required this.pupil,
    this.gaze = Offset.zero,
    this.glint = 0,
    required this.brow,
    required this.thickness,
    required this.halfLength,
    this.slide = 0,
    this.monocle = 80,
  });

  static const center = Offset(128, 150);
  static const ringRadius = 94.0;

  /// Of the brow and the lid, in degrees. It lowers the inner end of the brow.
  final double angle;

  /// Where the brow cuts the ring. At [ringRadius] it is whole.
  final double cut;

  /// How far up the eye opens, and how far down. Beyond [eye] it is round.
  final double lid, lower;

  /// The radius of the eye, of the pupil and of the light in it.
  final double eye, pupil, glint;

  /// The pupil, from the center.
  final Offset gaze;

  /// The lower edge of the brow, its thickness, half its length, and how far it
  /// is moved along itself.
  final double brow, thickness, halfLength, slide;

  /// Like [lid], for the monocle of elegant.
  final double monocle;

  static BossFace of(BossTemper temper) => switch (temper) {
    BossTemper.watching => const BossFace(
      angle: 20,
      cut: 60,
      lid: 14,
      eye: 55,
      pupil: 27,
      gaze: Offset(-4.8, -13.2),
      brow: 74,
      thickness: 36,
      halfLength: 88,
      slide: 18,
    ),
    BossTemper.suspicious => const BossFace(
      angle: 14,
      lid: 80,
      eye: 58,
      pupil: 25,
      gaze: Offset(-20, 6),
      brow: 102,
      thickness: 30,
      halfLength: 68,
      slide: 8,
    ),
    BossTemper.angry => const BossFace(
      angle: 30,
      cut: 48,
      lid: -2,
      eye: 57,
      pupil: 22,
      gaze: Offset(1, 1.7),
      brow: 58,
      thickness: 44,
      halfLength: 94,
      slide: 8,
      monocle: 6,
    ),
    BossTemper.furious => const BossFace(
      angle: 36,
      cut: 34,
      lid: -14,
      eye: 60,
      pupil: 15,
      gaze: Offset(8.2, 11.3),
      brow: 42,
      thickness: 54,
      halfLength: 98,
      monocle: -8,
    ),
    BossTemper.proud => const BossFace(
      angle: 12,
      lid: 80,
      eye: 60,
      pupil: 41,
      gaze: Offset(0, -4),
      glint: 13,
      brow: 102,
      thickness: 30,
      halfLength: 68,
      slide: 8,
    ),
    BossTemper.asleep => const BossFace(
      angle: 0,
      lid: -10,
      lower: 22,
      eye: 56,
      pupil: 0,
      gaze: Offset(0, 16),
      brow: 106,
      thickness: 24,
      halfLength: 62,
    ),
  };

  /// Between [a] and [b]. It can go a little past them, as a spring does.
  static BossFace lerp(BossFace a, BossFace b, double t) {
    if (t == 0) return a;
    if (t == 1) return b;
    double mix(double Function(BossFace face) of) =>
        lerpDouble(of(a), of(b), t)!;
    double size(double Function(BossFace face) of) => math.max(0, mix(of));
    return BossFace(
      angle: mix((f) => f.angle),
      cut: mix((f) => f.cut),
      lid: mix((f) => f.lid),
      lower: mix((f) => f.lower),
      eye: size((f) => f.eye),
      pupil: size((f) => f.pupil),
      gaze: Offset.lerp(a.gaze, b.gaze, t)!,
      glint: size((f) => f.glint),
      brow: mix((f) => f.brow),
      thickness: size((f) => f.thickness),
      halfLength: size((f) => f.halfLength),
      slide: mix((f) => f.slide),
      monocle: mix((f) => f.monocle),
    );
  }

  /// A point at [along] the brow from the center, and [up] from it.
  Offset at(double along, double up) {
    final a = angle * math.pi / 180;
    final (cos, sin) = (math.cos(a), math.sin(a));
    return center + Offset(along * cos - up * sin, -along * sin - up * cos);
  }

  Path _band(double from, double to) => Path()
    ..addPolygon([
      at(-200, from),
      at(-200, to),
      at(200, to),
      at(200, from),
    ], true);

  Path _circle(double radius, [Offset center = center]) =>
      Path()..addOval(Rect.fromCircle(center: center, radius: radius));

  /// The part of a circle that is between two lines along the brow.
  Path _between(double radius, double from, double to) =>
      from <= -radius && to >= radius
      ? _circle(radius)
      : Path.combine(
          PathOperation.intersect,
          _circle(radius),
          _band(math.max(from, -200), math.min(to, 200)),
        );

  /// The ring and everything inside it.
  Path get headPath => _between(ringRadius, -ringRadius, cut);

  Path get eyePath => _between(eye, -lower, lid);

  Path get pupilPath => pupil == 0
      ? Path()
      : Path.combine(
          PathOperation.intersect,
          _circle(pupil, center + gaze),
          eyePath,
        );

  Path get glintPath => _circle(glint, center + gaze + const Offset(15, -16));

  Path get browPath => Path()
    ..addPolygon([
      at(slide - halfLength, brow),
      at(slide - halfLength, brow + thickness),
      at(slide + halfLength, brow + thickness),
      at(slide + halfLength, brow),
    ], true);

  /// The brow of elegant, a single stroke that ends in points.
  Path get finePath {
    final heavy = thickness > 40 ? 1.25 : 1.0;
    final start = at(-88, brow - 4);
    final a = at(-40, brow + 14 * heavy);
    final b = at(30, brow + 26 * heavy);
    final end = at(112, brow + 22 * heavy);
    final c = at(80, brow + 10);
    final d = at(40, brow + 2);
    return Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy)
      ..cubicTo(c.dx, c.dy, d.dx, d.dy, start.dx, start.dy)
      ..close();
  }

  Path get monoclePath => _between(70, -80, monocle);
}

/// What El Patrón does with his arms.
enum BossPose { hips, fist, hat }

/// The arms and legs as lines, and what is at their ends.
({Path lines, Path ends}) bossLimbs(BossPose pose) {
  final lines = Path()
    ..moveTo(96, 238)
    ..lineTo(96, 304)
    ..moveTo(160, 238)
    ..lineTo(160, 304)
    // On the hip.
    ..moveTo(42, 176)
    ..cubicTo(2, 180, -10, 214, 46, 214);
  final ends = Path()
    // The shoes.
    ..moveTo(54, 318)
    ..arcToPoint(const Offset(80, 292), radius: const Radius.circular(26))
    ..lineTo(104, 292)
    ..lineTo(104, 318)
    ..close()
    ..moveTo(152, 292)
    ..lineTo(176, 292)
    ..arcToPoint(const Offset(202, 318), radius: const Radius.circular(26))
    ..lineTo(152, 318)
    ..close();
  void hand(double left, double top) => ends.addRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, 42, 40),
      const Radius.circular(14),
    ),
  );
  switch (pose) {
    case BossPose.hips:
      lines
        ..moveTo(214, 176)
        ..cubicTo(254, 180, 266, 214, 210, 214);
    case BossPose.fist:
      lines
        ..moveTo(216, 178)
        ..cubicTo(262, 182, 272, 150, 266, 112);
      hand(245, 74);
    case BossPose.hat:
      lines
        ..moveTo(216, 178)
        ..cubicTo(276, 168, 276, 70, 220, 32);
      hand(196, 6);
  }
  return (lines: lines, ends: ends);
}

/// The letters over him while he sleeps.
Path bossSnore() => Path()
  ..addPolygon(const [
    Offset(206, 60),
    Offset(232, 60),
    Offset(232, 67),
    Offset(217, 84),
    Offset(232, 84),
    Offset(232, 92),
    Offset(205, 92),
    Offset(205, 85),
    Offset(220, 68),
    Offset(206, 68),
  ], true)
  ..addPolygon(const [
    Offset(234, 22),
    Offset(254, 22),
    Offset(254, 28),
    Offset(243, 41),
    Offset(254, 41),
    Offset(254, 48),
    Offset(233, 48),
    Offset(233, 42),
    Offset(244, 29),
    Offset(234, 29),
  ], true);

/// The same, drawn for the squares of pixel art, which are 8 wide.
Path bossPixelSnore(double cell, Offset origin) {
  final path = Path();
  for (final (left, top) in [(28, 3), (32, 0)]) {
    for (final (x, y) in const [
      (0, 0), (1, 0), (2, 0), //
      (1, 1), //
      (0, 2), (1, 2), (2, 2),
    ]) {
      path.addRect(
        origin + Offset((left + x) * cell, (top + y) * cell) &
            Size.square(cell),
      );
    }
  }
  return path;
}
