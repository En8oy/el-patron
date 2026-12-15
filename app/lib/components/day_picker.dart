import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import 'playing_text.dart';
import 'weekday_picker.dart';

const _daySize = 44.0;
const _padding = 4.0;
const _weeks = 6;

/// The calendar is as wide as a narrow window already, so its text has no room
/// to grow more.
const _maxTextScale = 1.3;

/// A button that shows a day, and opens a calendar to choose another one from
/// [today] on.
class DayPicker extends StatefulWidget {
  const DayPicker({
    super.key,
    required this.label,
    required this.value,
    required this.today,
    required this.onChanged,
  });

  final String label;
  final DateTime? value;
  final DateTime today;
  final ValueChanged<DateTime> onChanged;

  @override
  State<DayPicker> createState() => _DayPickerState();
}

class _DayPickerState extends State<DayPicker> {
  late var _month = _monthOf(widget.value ?? widget.today);

  static DateTime _monthOf(DateTime day) => DateTime(day.year, day.month);

  void _turn(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final ink = theme.colorScheme.foreground;
    final texts = context.texts;
    final today = DateTime(
      widget.today.year,
      widget.today.month,
      widget.today.day,
    );
    final value = widget.value;
    final shown = value == null
        ? texts.chooseADay
        : dayText(value, now: today, t: texts).capitalized;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: Text(
            widget.label,
            style: theme.textTheme.small.copyWith(color: ink),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: _maxTextScale,
            child: ShadDatePicker(
              selected: value,
              onChanged: (day) {
                if (day != null) widget.onChanged(day);
              },
              closeOnSelection: true,
              allowDeselection: false,
              selectableDayPredicate: (day) => !day.isBefore(today),
              showOutsideDays: false,
              // Its own header has small buttons without a name.
              header: _header(theme, texts, canGoBack: _month.isAfter(today)),
              initialMonth: _month,
              hideNavigation: true,
              calendarHeaderHeight: 0,
              calendarHeaderPadding: EdgeInsets.zero,
              formatMonthYear: (_) => '',
              formatWeekday: (day) => weekdayLetters(day.weekday, texts),
              dayButtonSize: _daySize,
              // The default one cannot be seen in dark mode.
              todayButtonVariant: ShadButtonVariant.outline,
              monthConstraints: const BoxConstraints(maxWidth: 7 * _daySize),
              gridMainAxisSpacing: 0,
              popoverPadding: const EdgeInsets.all(_padding),
              anchor: ShadGlobalAnchor(_calendarTop(context)),
              leading: Icon(
                LucideIcons.calendar,
                size: MediaQuery.textScalerOf(context).scale(16),
              ),
              width: double.infinity,
              // Zero lets the button grow with its text.
              height: 0,
              buttonPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              buttonChild: Expanded(
                child: Text(
                  shown,
                  textAlign: TextAlign.start,
                  textScaler: MediaQuery.textScalerOf(context),
                  semanticsLabel: '${widget.label}, $shown',
                  style: value == null
                      ? theme.textTheme.muted.copyWith(fontSize: 17)
                      : theme.textTheme.large.copyWith(color: ink),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Centers the calendar in the window. Below or above the button, a low
  /// window would cut off its last weeks.
  Offset _calendarTop(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    const dayNames = 18 * _maxTextScale + 8;
    const height = _daySize * (_weeks + 1) + dayNames + 2 * _padding + 4;
    return Offset(size.width / 2, math.max(0, (size.height - height) / 2));
  }

  Widget _header(
    ShadThemeData theme,
    AppTexts texts, {
    required bool canGoBack,
  }) => SizedBox(
    width: 7 * _daySize,
    child: Row(
      children: [
        _turnButton(
          LucideIcons.chevronLeft,
          texts.previousMonth,
          enabled: canGoBack,
          onPressed: () => _turn(-1),
        ),
        Expanded(
          child: Text(
            DateFormat.yMMMM(texts.localeName).format(_month).capitalized,
            style: theme.textTheme.small.copyWith(
              color: theme.colorScheme.popoverForeground,
            ),
          ),
        ),
        _turnButton(
          LucideIcons.chevronRight,
          texts.nextMonth,
          onPressed: () => _turn(1),
        ),
      ],
    ),
  );

  Widget _turnButton(
    IconData icon,
    String label, {
    bool enabled = true,
    required VoidCallback onPressed,
  }) => ShadIconButton.ghost(
    enabled: enabled,
    icon: Icon(icon, size: 20, semanticLabel: label),
    onPressed: onPressed,
  );
}
