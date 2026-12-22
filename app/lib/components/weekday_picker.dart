import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import '../theme/style_details.dart';
import 'schedule_text.dart';
import 'surface.dart';

/// Two letters for a day, 1 (Monday) to 7 (Sunday), where there is no room for
/// more.
String weekdayLetters(int weekday, AppTexts t) => switch (weekday) {
  DateTime.monday => t.mondayShort,
  DateTime.tuesday => t.tuesdayShort,
  DateTime.wednesday => t.wednesdayShort,
  DateTime.thursday => t.thursdayShort,
  DateTime.friday => t.fridayShort,
  DateTime.saturday => t.saturdayShort,
  _ => t.sundayShort,
};

const _gap = 5.0;
const _minWidth = 44.0;
const _minHeight = 46.0;
const _checkSize = 12.0;

/// The days of the week, 1 (Monday) to 7 (Sunday), as toggles.
class WeekdayPicker extends StatelessWidget {
  const WeekdayPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final Set<int> value;
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minWidth = math.max(
          _minWidth,
          MediaQuery.textScalerOf(context).scale(28),
        );
        final fitsOneRow = constraints.maxWidth >= 7 * minWidth + 6 * _gap;
        final columns = fitsOneRow ? 7 : 4;
        final width = (constraints.maxWidth - (columns - 1) * _gap) / columns;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (var day = 1; day <= 7; day++)
              SizedBox(width: width, child: _toggle(context, day)),
          ],
        );
      },
    );
  }

  Widget _toggle(BuildContext context, int day) {
    final theme = ShadTheme.of(context);
    final colors = theme.colorScheme;
    final texts = context.texts;
    final selected = value.contains(day);
    // Every day leaves room for the check, so a tap never changes its height.
    final label = theme.textTheme.small;
    final content = MediaQuery.textScalerOf(context)
        .scale(label.fontSize! * label.height! + _checkSize);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: math.max(_minHeight, content + 6)),
      child: ControlFill(
        color: selected ? colors.primary : null,
        builder: (context, clear) => ShadToggle(
          value: selected,
          onChanged: (on) =>
              onChanged(on ? {...value, day} : value.difference({day})),
          // Zero lets the toggle grow with its text.
          height: 0,
          padding: EdgeInsets.zero,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                weekdayLetters(day, texts),
                semanticsLabel: weekdayName(day, texts).capitalized,
              ),
              if (selected)
                const Icon(
                  LucideIcons.check,
                  size: _checkSize,
                  applyTextScaling: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
