import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme/style_details.dart';
import 'fill_toggle.dart';

/// One option of a [ChoicePicker]. The [hint] says what choosing it means, and
/// the [spot] shows the color that the [label] names.
class Choice<T> {
  const Choice(this.value, this.label, {this.hint, this.spot});

  final T value;
  final String label;
  final String? hint;
  final Color? spot;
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
    final gap = hint == null ? 5.0 : 12.0;
    // Always an icon, so that choosing never changes the width.
    final check = Icon(
      selected ? LucideIcons.circleCheck : LucideIcons.circle,
      size: hint == null ? 16 : 20,
      applyTextScaling: true,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: FillToggle(
        selected: selected,
        oneOfMany: true,
        onChanged: (_) => onChanged(choice.value),
        padding: EdgeInsets.symmetric(
          horizontal: hint == null ? 10 : 14,
          vertical: hint == null ? 8 : 12,
        ),
        gap: gap,
        leading: choice.spot == null
            ? check
            : Row(
                mainAxisSize: MainAxisSize.min,
                spacing: gap,
                children: [
                  check,
                  Container(
                    width: 16,
                    height: 16,
                    // To be seen on the fill of the selected choice too.
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: choice.spot,
                      border: Border.all(
                        width: StyleScope.of(context).outline,
                        color: color,
                      ),
                    ),
                  ),
                ],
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
    );
  }
}
