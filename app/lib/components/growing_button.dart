import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme/style_details.dart';
import 'surface.dart';

/// A button as wide as its label, which wraps at large text sizes instead of
/// being cut off. It is an outline button unless [variant] says otherwise.
class GrowingButton extends StatelessWidget {
  const GrowingButton({
    super.key,
    required this.label,
    this.spokenLabel,
    this.icon,
    this.variant = ShadButtonVariant.outline,
    this.color,
    this.large = false,
    this.fills = false,
    this.autofocus = false,
    required this.onPressed,
  });

  final String label;

  /// What screen readers say instead, when the [label] alone does not tell this
  /// button from others.
  final String? spokenLabel;
  final IconData? icon;
  final ShadButtonVariant variant;

  /// The color of the label and the outline, instead of the theme's.
  final Color? color;

  /// The height of a primary call to action.
  final bool large;

  /// Takes the whole width instead of the label's.
  final bool fills;

  /// Whether it has the focus of the keyboard when it appears.
  final bool autofocus;

  /// Null turns the button off.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final details = StyleScope.of(context);
    final colors = theme.colorScheme;
    final primary = colors.primary;
    final fill = switch (variant) {
      ShadButtonVariant.primary => primary,
      ShadButtonVariant.destructive => colors.destructive,
      _ => null,
    };
    final strip = fill == null ? 0.0 : details.buttonStrip;
    final sizes = theme.buttonSizesTheme;
    final padding = (large ? sizes.lg : sizes.regular)?.padding;
    final button = ConstrainedBox(
      constraints: BoxConstraints(minHeight: large ? 54 : 44),
      child: ControlFill(
        color: fill,
        hasStrip: true,
        builder: (context, clear) => ShadButton.raw(
          variant: variant,
          size: large ? ShadButtonSize.lg : null,
          // Zero drops the fixed height of the theme.
          height: 0,
          // A label that wraps would reach the strip. Above too, so that it
          // stays centered.
          padding: strip == 0
              ? null
              : padding?.add(EdgeInsets.symmetric(vertical: strip + 2)),
          backgroundColor: clear,
          hoverBackgroundColor: clear,
          foregroundColor: color,
          hoverForegroundColor: color,
          shadows:
              variant == ShadButtonVariant.primary &&
                  details.glowsIn(theme.brightness)
              ? [
                  BoxShadow(
                    color: primary.withValues(alpha: .4),
                    blurRadius: 20,
                  ),
                ]
              : null,
          decoration: color == null
              ? null
              : ShadDecoration(
                  border: ShadBorder.all(
                    width: details.outline,
                    color: color,
                    radius: theme.radius,
                  ),
                ),
          leading: icon == null
              ? null
              : Icon(icon, size: 16, applyTextScaling: true),
          autofocus: autofocus,
          onPressed: onPressed,
          child: Flexible(child: Text(label, semanticsLabel: spokenLabel)),
        ),
      ),
    );
    if (fills) return button;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: button,
    );
  }
}
