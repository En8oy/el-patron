import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';

/// A labelled duration in minutes and seconds, as a number of seconds.
///
/// Every change is reported as it is typed, also a zero: the parent decides
/// what it accepts. With both numbers empty there is no duration; with one of
/// them, the other counts as zero.
class DurationField extends StatefulWidget {
  const DurationField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  State<DurationField> createState() => _DurationFieldState();
}

class _DurationFieldState extends State<DurationField> {
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();

  /// What the parent has. It is ahead of [DurationField.value] between a report
  /// and the next frame.
  late int? _held = widget.value;

  @override
  void initState() {
    super.initState();
    _showHeld();
  }

  @override
  void didUpdateWidget(DurationField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _held) return;
    _held = widget.value;
    _showHeld();
  }

  @override
  void dispose() {
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _showHeld() {
    final held = _held;
    _minutes.text = held == null ? '' : '${held ~/ 60}';
    _seconds.text = held == null ? '' : '${held % 60}';
  }

  void _onTyped(String _) {
    final minutes = int.tryParse(_minutes.text);
    final seconds = int.tryParse(_seconds.text);
    final typed = minutes == null && seconds == null
        ? null
        : (minutes ?? 0) * 60 + (seconds ?? 0);
    if (typed == _held) return;
    _held = typed;
    widget.onChanged(typed);
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Text(
          widget.label,
          style: ShadTheme.of(context).textTheme.small
              .copyWith(color: ShadTheme.of(context).colorScheme.foreground),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            _number(
              _minutes,
              name: texts.minutesOf(widget.label),
              unit: texts.minutesUnit,
              digits: 3,
            ),
            _number(
              _seconds,
              name: texts.secondsOf(widget.label),
              unit: texts.secondsUnit,
              digits: 2,
            ),
          ],
        ),
      ],
    );
  }

  Widget _number(
    TextEditingController text, {
    required String name,
    required String unit,
    required int digits,
  }) {
    final theme = ShadTheme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        SizedBox(
          // The digits at the current text size, plus padding and borders.
          width: MediaQuery.textScalerOf(context).scale(digits * 16) + 32,
          child: MergeSemantics(
            child: Semantics(
              label: name,
              child: ShadInput(
                controller: text,
                style: theme.textTheme.large,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(digits),
                ],
                onChanged: _onTyped,
              ),
            ),
          ),
        ),
        ExcludeSemantics(
          child: Text(
            unit,
            style: theme.textTheme.p.copyWith(
              color: theme.colorScheme.foreground,
            ),
          ),
        ),
      ],
    );
  }
}
