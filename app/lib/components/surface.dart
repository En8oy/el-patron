import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme/stepped_border.dart';
import '../theme/style_details.dart';

/// A filled card in the shape of the style.
class Surface extends StatelessWidget {
  const Surface({
    super.key,
    this.color,
    this.filled = true,
    this.padding = EdgeInsets.zero,
    required this.child,
  });

  /// Instead of the color of cards.
  final Color? color;

  /// Without a fill, only the place of the card is left.
  final bool filled;

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: ShapeDecoration(
      color: filled ? color ?? ShadTheme.of(context).colorScheme.card : null,
      shape: StyleScope.of(context).surface,
    ),
    child: child,
  );
}

/// Fills a button or toggle of `shadcn_ui` in the shape of the style.
///
/// They only know round corners, so stepped ones are painted behind them. They
/// are not clipped, which would cut their focus ring.
class ControlFill extends StatelessWidget {
  const ControlFill({
    super.key,
    required this.color,
    this.hasStrip = false,
    required this.builder,
  });

  /// Null for a control without a fill, whose corners are not stepped.
  final Color? color;

  /// Whether it has the darker strip of the style along its bottom.
  final bool hasStrip;

  /// Builds the control. Its backgrounds, also under the pointer, have to be
  /// `clear`, which is transparent when the fill is painted behind, and null
  /// when the control paints its own.
  final Widget Function(BuildContext context, Color? clear) builder;

  @override
  Widget build(BuildContext context) {
    final details = StyleScope.of(context);
    final color = details.surface is SteppedBorder ? this.color : null;
    // Always here, so that the control keeps its state when it is filled.
    return CustomPaint(
      painter: color == null
          ? null
          : _FillPainter(
              shape: details.surface,
              color: color,
              strip: hasStrip ? details.buttonStrip : 0,
            ),
      child: builder(context, color == null ? null : const Color(0x00000000)),
    );
  }
}

class _FillPainter extends CustomPainter {
  const _FillPainter({
    required this.shape,
    required this.color,
    required this.strip,
  });

  final OutlinedBorder shape;
  final Color color;

  /// The height of the strip.
  final double strip;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final fill = shape.getOuterPath(box);
    canvas.drawPath(fill, Paint()..color = color);
    if (strip == 0) return;
    canvas.drawPath(
      Path.combine(
        PathOperation.intersect,
        fill,
        Path()..addRect(
          Rect.fromLTRB(0, size.height - strip, size.width, size.height),
        ),
      ),
      Paint()..color = const Color.fromRGBO(0, 0, 0, .27),
    );
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      shape != old.shape || color != old.color || strip != old.strip;
}
