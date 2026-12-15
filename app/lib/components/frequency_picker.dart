import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/schedule.dart';
import 'time_field.dart';

enum FrequencyType {
  exactTimes('Exact times'),
  every('Every'),
  timesPerDay('Times a day'),
  block('Time block');

  const FrequencyType(this.label);

  final String label;

  static FrequencyType of(Frequency frequency) => switch (frequency) {
    ExactTimes() => exactTimes,
    Every() => every,
    TimesPerDay() => timesPerDay,
    Block() => block,
  };
}

extension FrequencyWindow on Frequency {
  Window? get windowOrNull => switch (this) {
    ExactTimes() => null,
    Every(:final window) => window,
    TimesPerDay(:final window) => window,
    Block(:final window) => window,
  };

  /// The same frequency with another window. Exact times have none, and a
  /// block cannot go without.
  Frequency withWindow(Window? window) => switch (this) {
    Every(:final minutes) => Every(minutes, window: window),
    TimesPerDay(:final count) => TimesPerDay(count, window: window),
    Block() when window != null => Block(window),
    ExactTimes() || Block() => this,
  };
}

const defaultWindow = Window(ClockTime(9, 0), ClockTime(17, 0));
const defaultMinutes = 60;
const _defaultCount = 3;

/// How often alerts happen: the type, its number, and its times or window.
///
/// [insideBlock] leaves out the block type, and lets a frequency go without a
/// window because the block provides it.
class FrequencyPicker extends StatefulWidget {
  const FrequencyPicker({
    super.key,
    required this.value,
    this.insideBlock = false,
    required this.onChanged,
  });

  final Frequency value;
  final bool insideBlock;
  final ValueChanged<Frequency> onChanged;

  @override
  State<FrequencyPicker> createState() => _FrequencyPickerState();
}

class _FrequencyPickerState extends State<FrequencyPicker> {
  late final _select = ShadSelectController<FrequencyType>(
    initialValue: {FrequencyType.of(widget.value)},
  );

  // One end of a window whose other end is still missing.
  ClockTime? _from;
  ClockTime? _to;

  @override
  void didUpdateWidget(FrequencyPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final type = FrequencyType.of(widget.value);
    if (!_select.value.contains(type)) _select.value = {type};
    if (widget.value.windowOrNull != null) _from = _to = null;
  }

  @override
  void dispose() {
    _select.dispose();
    super.dispose();
  }

  void _changeType(FrequencyType? type) {
    if (type == null || type == FrequencyType.of(widget.value)) return;
    final value = widget.value;
    final window = value is ExactTimes && !widget.insideBlock
        ? defaultWindow
        : value.windowOrNull;
    widget.onChanged(switch (type) {
      FrequencyType.exactTimes => ExactTimes([(window ?? defaultWindow).from]),
      FrequencyType.every => Every(defaultMinutes, window: window),
      FrequencyType.timesPerDay => TimesPerDay(_defaultCount, window: window),
      FrequencyType.block => Block(window ?? defaultWindow),
    });
  }

  void _changeWindow({ClockTime? from, ClockTime? to}) {
    final window = widget.value.windowOrNull;
    final start = from ?? window?.from ?? _from;
    final end = to ?? window?.to ?? _to;
    if (start != null && end != null) {
      widget.onChanged(widget.value.withWindow(Window(start, end)));
    } else {
      setState(() {
        _from = start;
        _to = end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final window = value.windowOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 20,
      children: [
        _typeSelect(context),
        ...switch (value) {
          ExactTimes(:final times) => [
            _ExactTimesList(times, widget.onChanged),
          ],
          Every(:final minutes) => [
            NumberField(
              label: 'Minutes between alerts',
              value: minutes,
              onChanged: (n) => widget.onChanged(Every(n, window: window)),
            ),
          ],
          TimesPerDay(:final count) => [
            NumberField(
              label: 'Alerts a day',
              value: count,
              onChanged: (n) =>
                  widget.onChanged(TimesPerDay(n, window: window)),
            ),
          ],
          Block() => const <Widget>[],
        },
        if (value is! ExactTimes)
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [
              TimeField(
                label: 'From',
                value: window?.from ?? _from,
                onChanged: (time) => _changeWindow(from: time),
              ),
              TimeField(
                label: 'To',
                value: window?.to ?? _to,
                onChanged: (time) => _changeWindow(to: time),
              ),
            ],
          ),
      ],
    );
  }

  Widget _typeSelect(BuildContext context) {
    const label = 'How often';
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
        ShadSelect<FrequencyType>(
          controller: _select,
          options: [
            for (final type in FrequencyType.values)
              if (type != FrequencyType.block || !widget.insideBlock)
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    selected: type == FrequencyType.of(widget.value),
                    child: ShadOption(value: type, child: Text(type.label)),
                  ),
                ),
          ],
          selectedOptionBuilder: (context, type) => Semantics(
            button: true,
            child: Text(type.label, semanticsLabel: '$label: ${type.label}'),
          ),
          onChanged: _changeType,
        ),
      ],
    );
  }
}

class _ExactTimesList extends StatelessWidget {
  const _ExactTimesList(this.times, this.onChanged);

  final List<ClockTime> times;
  final ValueChanged<Frequency> onChanged;

  /// An hour after the latest time, or the next hour that is still free.
  ClockTime get _nextTime {
    if (times.isEmpty) return defaultWindow.from;
    final latest = timesFor(ExactTimes(times)).last;
    for (var hours = 1; hours < 24; hours++) {
      final next = ClockTime.fromMinutes(
        (latest.minutes + hours * 60) % Duration.minutesPerDay,
      );
      if (!times.contains(next)) return next;
    }
    return latest;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        for (final (i, time) in times.indexed)
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 8,
            children: [
              TimeField(
                label: 'Time ${i + 1}',
                value: time,
                onChanged: (next) =>
                    onChanged(ExactTimes([...times]..[i] = next)),
              ),
              ShadIconButton.ghost(
                icon: Icon(
                  LucideIcons.x,
                  size: 20,
                  applyTextScaling: true,
                  semanticLabel: 'Remove time ${i + 1}',
                ),
                onPressed: () => onChanged(ExactTimes([...times]..removeAt(i))),
              ),
            ],
          ),
        GrowingButton(
          label: 'Add a time',
          icon: LucideIcons.plus,
          onPressed: () => onChanged(ExactTimes([...times, _nextTime])),
        ),
      ],
    );
  }
}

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

/// A labelled whole number greater than zero.
///
/// Any other text is not reported, and [value] comes back when the person
/// leaves the field. With [onCleared], an empty field means no number.
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.onCleared,
  });

  final String label;
  final int? value;
  final ValueChanged<int> onChanged;
  final VoidCallback? onCleared;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _text = TextEditingController(text: _valueText);

  String get _valueText => widget.value?.toString() ?? '';

  @override
  void didUpdateWidget(NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value &&
        widget.value != int.tryParse(_text.text)) {
      _text.text = _valueText;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _onTyped(String text) {
    final number = int.tryParse(text);
    if (text.isEmpty && widget.value != null) {
      widget.onCleared?.call();
    } else if (number != null && number > 0 && number != widget.value) {
      widget.onChanged(number);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text(
            widget.label,
            style: theme.textTheme.small.copyWith(
              color: theme.colorScheme.foreground,
            ),
          ),
          SizedBox(
            // Four digits at the current text size, plus padding and borders.
            width: MediaQuery.textScalerOf(context).scale(64) + 32,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (focused) {
                if (!focused) _text.text = _valueText;
              },
              child: ShadInput(
                controller: _text,
                style: theme.textTheme.large,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                onChanged: _onTyped,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
