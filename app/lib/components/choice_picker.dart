import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme/style_details.dart';
import 'surface.dart';

/// One option of a [ChoicePicker]. The [hint] says what choosing it means.
class Choice<T> {
  const Choice(this.value, this.label, {this.hint});

  final T value;
  final String label;
  final String? hint;
}

/// A labelled choice of one among a few options, all in view.
///
/// Options sit side by side while they fit. Options with a hint take a line
/// each. A tap on the selected option is reported too.
class ChoicePicker<T> extends StatelessWidget {
  const ChoicePicker({
    super.key,
    required this.label,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<Choice<T>> choices;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Text(
          label,
          style: theme.textTheme.small.copyWith(
            color: theme.colorScheme.foreground,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final choice in choices) _toggle(context, choice)],
        ),
      ],
    );
  }

  Widget _toggle(BuildContext context, Choice<T> choice) {
    final theme = ShadTheme.of(context);
    final colors = theme.colorScheme;
    final selected = choice.value == value;
    final hint = choice.hint;
    final color = selected ? colors.primaryForeground : colors.foreground;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: ControlFill(
        color: selected ? colors.primary : null,
        builder: (context, clear) => ShadToggle.raw(
          variant: ShadToggleVariant.primary,
          value: selected,
          mutuallyExclusive: true,
          onChanged: (_) => onChanged(choice.value),
          // Zero lets the toggle grow with its text.
          height: 0,
          padding: EdgeInsets.symmetric(
            horizontal: hint == null ? 10 : 14,
            vertical: hint == null ? 8 : 12,
          ),
          selectedBackgroundColor: clear ?? colors.primary,
          selectedHoverBackgroundColor: clear,
          selectedForegroundColor: colors.primaryForeground,
          selectedHoverForegroundColor: clear == null
              ? null
              : colors.primaryForeground,
          decoration: ShadDecoration(
            border: ShadBorder.all(
              width: StyleScope.of(context).outline,
              color: selected ? clear ?? colors.primary : colors.border,
              radius: theme.radius,
            ),
          ),
          gap: hint == null ? 5 : 12,
          // Always an icon, so that choosing never changes the width.
          leading: Icon(
            selected ? LucideIcons.circleCheck : LucideIcons.circle,
            size: hint == null ? 16 : 20,
            applyTextScaling: true,
          ),
          child: hint == null
              ? Flexible(child: Text(choice.label))
              : Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(choice.label, textAlign: TextAlign.start),
                      Text(
                        hint,
                        textAlign: TextAlign.start,
                        style: theme.textTheme.muted.copyWith(
                          color: selected ? color : colors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
