import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme/style_details.dart';
import 'surface.dart';

/// A toggle that is an outline, and is filled like a primary button when it is
/// selected. It grows with its [child].
class FillToggle extends StatelessWidget {
  const FillToggle({
    super.key,
    required this.selected,
    this.oneOfMany = false,
    required this.onChanged,
    required this.padding,
    this.gap,
    this.leading,
    required this.child,
  });

  final bool selected;

  /// Whether selecting it leaves the others out, which screen readers tell.
  final bool oneOfMany;

  final ValueChanged<bool> onChanged;
  final EdgeInsets padding;

  /// Between the [leading] and the [child].
  final double? gap;

  final Widget? leading;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final colors = theme.colorScheme;
    return ControlFill(
      color: selected ? colors.primary : null,
      builder: (context, clear) {
        final fill = clear ?? colors.primary;
        return ShadToggle.raw(
          variant: ShadToggleVariant.primary,
          value: selected,
          mutuallyExclusive: oneOfMany,
          onChanged: onChanged,
          // Zero lets the toggle grow with its text.
          height: 0,
          padding: padding,
          selectedBackgroundColor: fill,
          selectedForegroundColor: colors.primaryForeground,
          // The same under the pointer: the package would put the color of
          // cards behind a text that only reads on the fill.
          selectedHoverBackgroundColor: fill,
          selectedHoverForegroundColor: colors.primaryForeground,
          decoration: ShadDecoration(
            border: ShadBorder.all(
              width: StyleScope.of(context).outline,
              color: selected ? fill : colors.border,
              radius: theme.radius,
            ),
          ),
          gap: gap,
          leading: leading,
          child: child,
        );
      },
    );
  }
}
