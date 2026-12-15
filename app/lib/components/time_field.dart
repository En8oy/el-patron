import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/schedule.dart';

/// A labelled time of day in 24-hour form.
///
/// The parent owns [value]. This only holds the text being typed, and goes
/// back to [value] when the person leaves a part empty.
class TimeField extends StatefulWidget {
  const TimeField({
    super.key,
    required this.label,
    this.value,
    required this.onChanged,
  });

  final String label;
  final ClockTime? value;
  final ValueChanged<ClockTime> onChanged;

  @override
  State<TimeField> createState() => _TimeFieldState();
}

class _TimeFieldState extends State<TimeField> {
  final _hourFocus = FocusNode(canRequestFocus: false, skipTraversal: true);
  late ShadTimePickerController _typed = _controllerFor(widget.value);

  ShadTimePickerController _controllerFor(ClockTime? time) =>
      ShadTimePickerController(
        hour: time?.hour,
        minute: time?.minute,
        second: 0,
      )..addListener(_onTyped);

  /// The typed time, or null while a part is missing or impossible.
  ClockTime? get _typedTime {
    final hour = _typed.hour;
    final minute = _typed.minute;
    if (hour == null || hour > 23 || minute == null || minute > 59) return null;
    return ClockTime(hour, minute);
  }

  void _onTyped() {
    final time = _typedTime;
    if (time != null && time != widget.value) widget.onChanged(time);
    _leaveFullHour();
  }

  /// Moves on to the minutes once the hour has its two digits.
  void _leaveFullHour() {
    if (!_hourFocus.hasFocus) return;
    final hour = FocusManager.instance.primaryFocus!;
    final text = hour.context?.findAncestorStateOfType<EditableTextState>();
    if (text?.textEditingValue.text.length == 2) hour.nextFocus();
  }

  /// The picker reads its controller only once, so a new text needs a new
  /// controller. It is also the key of the pickers.
  void _showValue() {
    _typed.dispose();
    _typed = _controllerFor(widget.value);
  }

  @override
  void didUpdateWidget(TimeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_typedTime != widget.value) _showValue();
  }

  @override
  void dispose() {
    _typed.dispose();
    _hourFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final ink = theme.colorScheme.foreground;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (!focused && widget.value != null) setState(_showValue);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(widget.label, style: theme.textTheme.small.copyWith(color: ink)),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              Focus(
                focusNode: _hourFocus,
                child: _part('hour', showHours: true),
              ),
              ExcludeSemantics(
                child: Text(
                  ':',
                  style: theme.textTheme.large.copyWith(color: ink),
                ),
              ),
              _part('minute', showHours: false),
            ],
          ),
        ],
      ),
    );
  }

  /// One picker per part: a single picker cannot name its two fields for a
  /// screen reader.
  Widget _part(String name, {required bool showHours}) {
    return MergeSemantics(
      child: Semantics(
        label: '${widget.label}, $name',
        child: ShadTimePicker(
          key: ValueKey((_typed, name)),
          controller: _typed,
          showHours: showHours,
          showMinutes: !showHours,
          showSeconds: false,
          hourLabel: const SizedBox.shrink(),
          minuteLabel: const SizedBox.shrink(),
          gap: 0,
          // Two digits at the current text size, plus padding and borders.
          fieldWidth: MediaQuery.textScalerOf(context).scale(24) + 32,
        ),
      ),
    );
  }
}
