import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/schedule.dart';
import '../l10n/texts.dart';

/// A labelled time of day in 24-hour form.
///
/// Every complete time is reported as it is typed. When the hour or the minute
/// becomes empty, the number it had when it gained the focus is reported
/// again, and shows once the person leaves that part.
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
  /// What the parent has. It is ahead of [TimeField.value] between a report
  /// and the next frame.
  late ClockTime? _held = widget.value;

  // The typed parts, which are no time yet while one is missing.
  late int? _hour = _held?.hour;
  late int? _minute = _held?.minute;

  /// Changes when the parts must show another value than the typed one.
  int _generation = 0;

  @override
  void didUpdateWidget(TimeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _held) return;
    _held = widget.value;
    _hour = _held?.hour;
    _minute = _held?.minute;
    _generation++;
  }

  void _report() {
    final hour = _hour ?? _held?.hour;
    final minute = _minute ?? _held?.minute;
    if (hour == null || minute == null) return;
    final time = ClockTime(hour, minute);
    if (time == _held) return;
    _held = time;
    widget.onChanged(time);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final ink = theme.colorScheme.foreground;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Text(widget.label, style: theme.textTheme.small.copyWith(color: ink)),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            _TimePart(
              key: ValueKey(('hour', _generation)),
              label: context.texts.hourOf(widget.label),
              isHour: true,
              held: () => _held?.hour,
              onTyped: (hour) {
                _hour = hour;
                _report();
              },
            ),
            ExcludeSemantics(
              child: Text(
                ':',
                style: theme.textTheme.large.copyWith(color: ink),
              ),
            ),
            _TimePart(
              key: ValueKey(('minute', _generation)),
              label: context.texts.minuteOf(widget.label),
              isHour: false,
              held: () => _held?.minute,
              onTyped: (minute) {
                _minute = minute;
                _report();
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// The hour or the minute. Each has its own picker, because a single picker
/// cannot name its two fields for a screen reader.
class _TimePart extends StatefulWidget {
  const _TimePart({
    super.key,
    required this.label,
    required this.isHour,
    required this.held,
    required this.onTyped,
  });

  final String label;
  final bool isHour;

  /// The parent's number for this part right now, if it has a time.
  final ValueGetter<int?> held;

  /// Gets the typed number, or the remembered one while the text is empty.
  final ValueChanged<int?> onTyped;

  @override
  State<_TimePart> createState() => _TimePartState();
}

class _TimePartState extends State<_TimePart> {
  /// The text while this part has the focus. The picker keeps it to itself and
  /// does not tell when it becomes empty.
  TextEditingController? _text;
  String _lastText = '';

  int? _remembered;

  /// Changes to make the picker show the parent's number again.
  int _generation = 0;

  void _onFocusChange(bool focused) {
    _text?.removeListener(_onTextChange);
    _text = null;
    if (focused) {
      _remembered = widget.held();
      _text = FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>()
          ?.widget
          .controller;
      _lastText = _text?.text ?? '';
      _text?.addListener(_onTextChange);
    } else if (widget.held() != null) {
      setState(() => _generation++);
    }
  }

  void _onTextChange() {
    final text = _text!.text;
    if (text == _lastText) return;
    _lastText = text;
    widget.onTyped(int.tryParse(text) ?? _remembered);
    if (text.length < 2) return;
    // A first time has nothing to remember until it is complete.
    _remembered ??= widget.held();
    if (widget.isHour) FocusManager.instance.primaryFocus?.nextFocus();
  }

  @override
  void dispose() {
    _text?.removeListener(_onTextChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final number = widget.held();
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onFocusChange,
      child: MergeSemantics(
        child: Semantics(
          label: widget.label,
          child: ShadTimePicker(
            key: ValueKey(_generation),
            initialValue: number == null
                ? null
                : ShadTimeOfDay(
                    hour: widget.isHour ? number : 0,
                    minute: widget.isHour ? 0 : number,
                    second: 0,
                  ),
            showHours: widget.isHour,
            showMinutes: !widget.isHour,
            showSeconds: false,
            hourLabel: const SizedBox.shrink(),
            minuteLabel: const SizedBox.shrink(),
            gap: 0,
            // Two digits at the current text size, plus padding and borders.
            fieldWidth: MediaQuery.textScalerOf(context).scale(24) + 32,
          ),
        ),
      ),
    );
  }
}
