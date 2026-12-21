import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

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

  /// Null turns the button off.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final button = ConstrainedBox(
      constraints: BoxConstraints(minHeight: large ? 54 : 44),
      child: ShadButton.raw(
        variant: variant,
        size: large ? ShadButtonSize.lg : null,
        // Zero drops the fixed height of the theme.
        height: 0,
        foregroundColor: color,
        hoverForegroundColor: color,
        decoration: color == null
            ? null
            : ShadDecoration(
                border: ShadBorder.all(
                  width: 2,
                  color: color,
                  radius: ShadTheme.of(context).radius,
                ),
              ),
        leading: icon == null
            ? null
            : Icon(icon, size: 16, applyTextScaling: true),
        onPressed: onPressed,
        child: Flexible(child: Text(label, semanticsLabel: spokenLabel)),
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
