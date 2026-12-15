import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/schedule.dart';
import '../l10n/texts.dart';
import 'growing_button.dart';
import 'number_field.dart';
import 'time_field.dart';

enum FrequencyType {
  exactTimes,
  every,
  timesPerDay,
  block;

  static FrequencyType of(Frequency frequency) => switch (frequency) {
    ExactTimes() => exactTimes,
    Every() => every,
    TimesPerDay() => timesPerDay,
    Block() => block,
  };

  String labelIn(AppTexts t) => switch (this) {
    exactTimes => t.frequencyExactTimes,
    every => t.frequencyEvery,
    timesPerDay => t.frequencyTimesADay,
    block => t.frequencyBlock,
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
    final texts = context.texts;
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
              label: texts.minutesBetweenAlerts,
              value: minutes,
              onChanged: (n) => widget.onChanged(Every(n, window: window)),
            ),
          ],
          TimesPerDay(:final count) => [
            NumberField(
              label: texts.alertsADayLabel,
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
                label: texts.windowStart,
                value: window?.from ?? _from,
                onChanged: (time) => _changeWindow(from: time),
              ),
              TimeField(
                label: texts.windowEnd,
                value: window?.to ?? _to,
                onChanged: (time) => _changeWindow(to: time),
              ),
            ],
          ),
      ],
    );
  }

  Widget _typeSelect(BuildContext context) {
    final texts = context.texts;
    final theme = ShadTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Text(
          texts.howOften,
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
                    child: ShadOption(
                      value: type,
                      child: Text(type.labelIn(texts)),
                    ),
                  ),
                ),
          ],
          selectedOptionBuilder: (context, type) => Semantics(
            button: true,
            child: Text(
              type.labelIn(texts),
              semanticsLabel: texts.howOftenChosen(type.labelIn(texts)),
            ),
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
    final texts = context.texts;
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
                label: texts.timeNumber(i + 1),
                value: time,
                onChanged: (next) =>
                    onChanged(ExactTimes([...times]..[i] = next)),
              ),
              ShadIconButton.ghost(
                icon: Icon(
                  LucideIcons.x,
                  size: 20,
                  applyTextScaling: true,
                  semanticLabel: texts.removeTime(i + 1),
                ),
                onPressed: () => onChanged(ExactTimes([...times]..removeAt(i))),
              ),
            ],
          ),
        GrowingButton(
          label: texts.addTime,
          icon: LucideIcons.plus,
          onPressed: () => onChanged(ExactTimes([...times, _nextTime])),
        ),
      ],
    );
  }
}
