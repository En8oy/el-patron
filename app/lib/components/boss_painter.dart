/// Draws El Patrón in the way of each style.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme.dart';
import '../theme/style_details.dart';
import 'boss_face.dart';

/// His colors. They come from the look, so they change with the main color and
/// the one of the buttons.
@immutable
class BossColors {
  const BossColors({
    required this.body,
    required this.eye,
    required this.pupil,
    required this.brow,
    required this.metal,
  });

  /// For what is on the ground or on a card, or with [onBand] on the band.
  factory BossColors.of(
    ShadThemeData theme,
    BossDrawing drawing, {
    bool onBand = false,
  }) {
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    if (onBand) {
      final ink = colors.bandForeground;
      // A light ink makes the eye the band itself: white on it would be lost.
      final light = ink.computeLuminance() > .4;
      return BossColors(
        body: ink,
        eye: drawing == BossDrawing.tubes || !light ? _eyeOn(ink) : colors.band,
        pupil: ink,
        brow: ink,
        metal: drawing == BossDrawing.fine ? colors.bandLine : ink,
      );
    }
    if (drawing == BossDrawing.tubes) {
      return BossColors(
        body: dark ? colors.bandForeground : colors.band,
        eye: colors.foreground,
        pupil: colors.primaryText,
        brow: colors.primaryText,
        metal: colors.primaryText,
      );
    }
    final body = dark ? colors.primaryText : colors.foreground;
    return BossColors(
      body: body,
      eye: _white,
      pupil: dark ? colors.background : body,
      brow: body,
      metal: dark ? colors.background : colors.bandLine,
    );
  }

  static Color _eyeOn(Color ink) => ink.computeLuminance() > .4 ? ink : _white;

  final Color body, eye, pupil, brow;

  /// The monocle and the cane.
  final Color metal;

  @override
  bool operator ==(Object other) =>
      other is BossColors &&
      other.body == body &&
      other.eye == eye &&
      other.pupil == pupil &&
      other.brow == brow &&
      other.metal == metal;

  @override
  int get hashCode => Object.hash(body, eye, pupil, brow, metal);
}

const _white = Color(0xFFFFFFFF);

/// What of the drawing fills the box: the face alone, or all of him.
const bossFaceBox = Rect.fromLTRB(-12, -14, 264, 262);
const bossBodyBox = Rect.fromLTRB(-24, -8, 312, 328);

/// The Ó in the name: from side to side of the ring, and from its cut to its
/// base. The brow goes above it.
const bossLetterBox = Rect.fromLTRB(30, 68, 226, 244);

class BossPainter extends CustomPainter {
  const BossPainter({
    required this.face,
    required this.drawing,
    required this.colors,
    this.pose,
    this.snores = false,
    this.glows = false,
    this.box = bossFaceBox,
  });

  final BossFace face;
  final BossDrawing drawing;
  final BossColors colors;

  /// Null for the face alone.
  final BossPose? pose;

  final bool snores, glows;

  /// The part of the drawing that takes all the size.
  final Rect box;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / box.width, size.height / box.height)
      ..translate(-box.left, -box.top);
    switch (drawing) {
      case BossDrawing.flat:
        _flat(canvas);
      case BossDrawing.pixels:
        _pixels(canvas);
      case BossDrawing.tubes:
        _tubes(canvas);
      case BossDrawing.fine:
        _fine(canvas);
    }
    canvas.restore();
  }

  static Paint _fill(Color color) => Paint()..color = color;

  static Paint _line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _pupil(Canvas canvas) {
    final path = face.pupilPath;
    canvas.drawPath(path, _fill(colors.pupil));
    if (colors.pupil == colors.body) {
      // So that no line of light is left between it and the lid.
      canvas.drawPath(path, _line(colors.pupil, 1.5));
    }
    if (face.glint > 0) canvas.drawPath(face.glintPath, _fill(colors.eye));
  }

  void _flat(Canvas canvas) {
    final body = _fill(colors.body);
    if (pose case final pose?) {
      final (:lines, :ends) = bossLimbs(pose);
      canvas
        ..drawPath(lines, _line(colors.body, 15))
        ..drawPath(ends, body);
    }
    canvas
      ..drawPath(face.headPath, body)
      ..drawPath(face.eyePath, _fill(colors.eye));
    _pupil(canvas);
    canvas.drawPath(face.browPath, _fill(colors.brow));
    if (snores) canvas.drawPath(bossSnore(), body);
  }

  void _tubes(Canvas canvas) {
    const width = 7.0;
    void tube(Path path, Color color) {
      if (glows) {
        canvas.drawPath(
          path,
          _line(color.withValues(alpha: .6), width + 4)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
        );
      }
      canvas.drawPath(path, _line(color, width));
    }

    if (pose case final pose?) {
      final (:lines, :ends) = bossLimbs(pose);
      canvas
        ..save()
        // The limbs begin at the ring, not inside it.
        ..clipPath(
          Path.combine(
            PathOperation.difference,
            Path()..addRect(bossBodyBox.inflate(20)),
            Path.combine(PathOperation.union, face.headPath, ends),
          ),
        );
      tube(lines, colors.body);
      canvas.restore();
      tube(ends, colors.body);
    }
    tube(face.headPath, colors.body);
    tube(face.eyePath, colors.eye);
    canvas.drawPath(face.pupilPath, _fill(colors.pupil));
    if (face.glint > 0) canvas.drawPath(face.glintPath, _fill(colors.eye));
    canvas.drawPath(face.browPath, _fill(colors.brow.withValues(alpha: .2)));
    tube(face.browPath, colors.brow);
    if (snores) canvas.drawPath(bossSnore(), _fill(colors.brow));
  }

  void _fine(Canvas canvas) {
    final body = _fill(colors.body);
    final metal = _line(colors.metal, 6);
    if (pose case final pose?) {
      // Metal of the color of the ground is only seen on him.
      final cane = colors.metal == colors.pupil && colors.pupil != colors.body
          ? colors.body
          : colors.metal;
      if (pose == BossPose.fist) {
        canvas
          ..drawLine(
            const Offset(296, 26),
            const Offset(238, 176),
            _line(cane, 6),
          )
          ..drawCircle(const Offset(298, 20), 11, _fill(cane));
      }
      final (:lines, ends: _) = bossLimbs(pose);
      canvas
        ..drawPath(lines, _line(colors.body, 8))
        ..drawPath(
          Path()
            ..moveTo(100, 318)
            ..lineTo(44, 318)
            ..cubicTo(60, 312, 80, 306, 90, 296)
            ..lineTo(100, 296)
            ..close()
            ..moveTo(156, 318)
            ..lineTo(212, 318)
            ..cubicTo(196, 312, 176, 306, 166, 296)
            ..lineTo(156, 296)
            ..close(),
          body,
        );
      if (pose == BossPose.fist) {
        canvas.drawCircle(const Offset(267, 100), 17, body);
      }
      if (pose == BossPose.hat) {
        canvas.drawCircle(const Offset(217, 28), 15, body);
      }
    }
    canvas
      ..drawPath(face.headPath, body)
      ..drawPath(face.eyePath, _fill(colors.eye));
    _pupil(canvas);
    canvas
      ..drawPath(face.monoclePath, metal)
      // Its chain, inside the ring.
      ..drawPath(
        Path()
          ..moveTo(190, 184)
          ..cubicTo(200, 204, 190, 222, 168, 232),
        _line(colors.metal, 4),
      )
      ..drawPath(face.finePath, _fill(colors.brow));
    if (snores) canvas.drawPath(bossSnore(), body);
  }

  static const _cell = 8.0;

  void _pixels(Canvas canvas) {
    // The edges of the ring fall between two squares.
    const origin = Offset(-22, -12);
    const columns = 42, rows = 42;
    final head = face.headPath;
    final eye = face.eyePath;
    final pupil = face.pupilPath;
    final glint = face.glint > 6
        ? (Path()..addRect(const Rect.fromLTWH(138, 116, 16, 16)))
        : null;
    final limbs = pose == null ? null : bossLimbs(pose!);
    final arms = limbs == null ? null : _thick(limbs.lines, 16);
    final snore = snores ? bossPixelSnore(_cell, origin) : null;
    Color? color(Offset p) {
      if (head.contains(p)) {
        if (glint != null && glint.contains(p)) return colors.eye;
        if (pupil.contains(p)) return colors.pupil;
        return eye.contains(p) ? colors.eye : colors.body;
      }
      if (limbs != null && (limbs.ends.contains(p) || arms!.contains(p))) {
        return colors.body;
      }
      return snore != null && snore.contains(p) ? colors.body : null;
    }

    final brow = face.browPath.shift(
      // A little higher when it cuts the ring, for a whole square between them.
      face.cut < BossFace.ringRadius ? const Offset(-3, -4) : Offset.zero,
    );
    Offset middle(int x, int y) =>
        origin + Offset((x + .5) * _cell, (y + .5) * _cell);
    final onBrow = {
      for (var y = 0; y < rows ~/ 2; y++)
        for (var x = 0; x < columns; x++)
          if (brow.contains(middle(x, y))) (x, y),
    };
    bool nextToBrow(int x, int y) {
      for (var dx = -1; dx <= 1; dx++) {
        if (onBrow.contains((x + dx, y - 1)) || onBrow.contains((x + dx, y))) {
          return true;
        }
      }
      return false;
    }

    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < rows; y++) {
      Color? current;
      var from = 0;
      for (var x = 0; x <= columns; x++) {
        final next = x == columns
            ? null
            : onBrow.contains((x, y))
            ? colors.brow
            : nextToBrow(x, y)
            ? null
            : color(middle(x, y));
        if (next == current) continue;
        // Squares in a line are one rectangle, without a seam between them.
        if (current != null) {
          canvas.drawRect(
            Rect.fromLTRB(
              origin.dx + from * _cell,
              origin.dy + y * _cell,
              origin.dx + x * _cell,
              origin.dy + (y + 1) * _cell,
            ),
            paint..color = current,
          );
        }
        current = next;
        from = x;
      }
    }
  }

  /// The area of [lines] drawn [width] wide.
  static Path _thick(Path lines, double width) {
    final area = Path();
    for (final line in lines.computeMetrics()) {
      for (var d = 0.0; d <= line.length; d += 4) {
        area.addOval(
          Rect.fromCircle(
            center: line
                .getTangentForOffset(math.min(d, line.length))!
                .position,
            radius: width / 2,
          ),
        );
      }
    }
    return area;
  }

  @override
  bool shouldRepaint(BossPainter old) =>
      face != old.face ||
      drawing != old.drawing ||
      colors != old.colors ||
      pose != old.pose ||
      snores != old.snores ||
      glows != old.glows ||
      box != old.box;
}
