import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// An outline button as wide as its label, which wraps at large text sizes
/// instead of being cut off.
class GrowingButton extends StatelessWidget {
  const GrowingButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: ShadButton.outline(
        // Zero drops the fixed height of the theme.
        height: 0,
        leading: icon == null
            ? null
            : Icon(icon, size: 16, applyTextScaling: true),
        onPressed: onPressed,
        child: Flexible(child: Text(label)),
      ),
    ),
  );
}
