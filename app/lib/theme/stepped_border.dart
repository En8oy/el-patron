/// The corner of pixel art.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A rectangle with corners cut in two steps, like those drawn pixel by pixel.
class SteppedBorder extends OutlinedBorder {
  const SteppedBorder({super.side, this.step = 4});

  /// The width and height of each of the two steps of a corner. It is smaller
  /// in a box that has no room for them.
  final double step;

  Path _path(Rect rect) {
    final s = math.max(0.0, math.min(step, rect.shortestSide / 4));
    final Rect(:left, :top, :right, :bottom) = rect;
    return Path()..addPolygon([
      Offset(left, top + 2 * s),
      Offset(left + s, top + 2 * s),
      Offset(left + s, top + s),
      Offset(left + 2 * s, top + s),
      Offset(left + 2 * s, top),
      Offset(right - 2 * s, top),
      Offset(right - 2 * s, top + s),
      Offset(right - s, top + s),
      Offset(right - s, top + 2 * s),
      Offset(right, top + 2 * s),
      Offset(right, bottom - 2 * s),
      Offset(right - s, bottom - 2 * s),
      Offset(right - s, bottom - s),
      Offset(right - 2 * s, bottom - s),
      Offset(right - 2 * s, bottom),
      Offset(left + 2 * s, bottom),
      Offset(left + 2 * s, bottom - s),
      Offset(left + s, bottom - s),
      Offset(left + s, bottom - 2 * s),
      Offset(left, bottom - 2 * s),
    ], true);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.strokeInset));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    // Filled between two outlines, so that the steps stay sharp.
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        _path(rect.inflate(side.strokeOutset)),
        getInnerPath(rect),
      ),
      Paint()..color = side.color,
    );
  }

  @override
  SteppedBorder copyWith({BorderSide? side}) =>
      SteppedBorder(side: side ?? this.side, step: step);

  @override
  ShapeBorder scale(double t) =>
      SteppedBorder(side: side.scale(t), step: step * t);

  @override
  bool operator ==(Object other) =>
      other is SteppedBorder && other.side == side && other.step == step;

  @override
  int get hashCode => Object.hash(side, step);
}
