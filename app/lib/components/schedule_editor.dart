import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/schedule.dart';
import 'frequency_picker.dart';
import 'growing_button.dart';
import 'number_field.dart';
import 'weekday_picker.dart';

/// What to tell the person about each problem, and how to fix it.
extension ScheduleProblemMessage on ScheduleProblem {
  String get message => switch (this) {
    ScheduleProblem.noDays => 'Choose at least one day',
    ScheduleProblem.noTimes => 'Add at least one time',
    ScheduleProblem.noWindow => 'Set both the start and the end time',
    ScheduleProblem.windowBackwards =>
      'The end must be later than the start, on the same day',
    ScheduleProblem.tooOften =>
      'Alerts must be at least 5 minutes apart. Spread them out or set fewer',
  };
}

const _defaultSchedule = Schedule(
  weekdays: {1, 2, 3, 4, 5},
  frequency: Every(defaultMinutes, window: defaultWindow),
);

const _defaultInsideBlock = Schedule(
  weekdays: {},
  frequency: Every(defaultMinutes),
);

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// The only place where a schedule is edited.
///
/// Every change is reported, also one that leaves the schedule invalid: the
/// parent decides whether to save. Inside a [block], days and hours left to it
/// are shown as the block's and stay empty in the reported schedule.
class ScheduleEditor extends StatefulWidget {
  const ScheduleEditor({
    super.key,
    this.value,
    this.block,
    required this.onChanged,
  });

  final Schedule? value;
  final Schedule? block;
  final ValueChanged<Schedule> onChanged;

  @override
  State<ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<ScheduleEditor> {
  /// Whether the hours were the block's when the person began to edit them.
  bool _beganInherited = false;

  Schedule get _schedule =>
      widget.value ??
      (widget.block == null ? _defaultSchedule : _defaultInsideBlock);

  bool get _inheritsHours => _schedule.frequency.windowOrNull == null;

  /// Reports the schedule with only the given parts changed.
  void _change({Set<int>? weekdays, Frequency? frequency}) => widget.onChanged(
    Schedule(
      weekdays: weekdays ?? _schedule.weekdays,
      frequency: frequency ?? _schedule.frequency,
      reminderMinutes: _schedule.reminderMinutes,
    ),
  );

  void _changeReminder(int? minutes) => widget.onChanged(
    Schedule(
      weekdays: _schedule.weekdays,
      frequency: _schedule.frequency,
      reminderMinutes: minutes,
    ),
  );

  /// The picker shows the block's hours, so hours it returns untouched, or
  /// puts back after being erased, are still the block's.
  void _changeFrequency(Frequency next) {
    final inherited = _inheritsHours || _beganInherited;
    final blockHours = widget.block?.frequency.windowOrNull;
    final untouched = next.windowOrNull == blockHours;
    _change(frequency: inherited && untouched ? next.withWindow(null) : next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final schedule = _schedule;
    final block = widget.block;
    final resolved = schedule.within(block);
    // The resolved schedule also shows problems the block's hours cause.
    final problem = validate(resolved).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 20,
      children: [
        _Section(
          children: [
            Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (focused) =>
                  _beganInherited = focused && _inheritsHours,
              child: FrequencyPicker(
                value: resolved.frequency,
                insideBlock: block != null,
                onChanged: _changeFrequency,
              ),
            ),
            if (block != null) ?_blockHours(block),
          ],
        ),
        _Section(
          children: [
            Text(
              'Days',
              style: theme.textTheme.small.copyWith(
                color: theme.colorScheme.foreground,
              ),
            ),
            WeekdayPicker(
              value: resolved.weekdays,
              onChanged: (days) => _change(weekdays: days),
            ),
            if (block != null) _blockDays(block),
          ],
        ),
        _Section(
          children: [
            NumberField(
              label: 'Reminder, minutes before',
              value: schedule.reminderMinutes,
              onChanged: _changeReminder,
              onCleared: () => _changeReminder(null),
            ),
            const _Note('Leave it empty for no reminder'),
          ],
        ),
        if (problem == null)
          _Preview(timesFor(resolved.frequency))
        else
          _Problem(problem.message),
      ],
    );
  }

  Widget? _blockHours(Schedule block) {
    final hours = block.frequency.windowOrNull;
    if (hours == null || _schedule.frequency is ExactTimes) return null;
    if (_schedule.frequency.windowOrNull == null) {
      return _Note('Same hours as the block, ${hours.from} to ${hours.to}');
    }
    return GrowingButton(
      label: "Use the block's hours",
      onPressed: () => _change(frequency: _schedule.frequency.withWindow(null)),
    );
  }

  Widget _blockDays(Schedule block) {
    if (_schedule.weekdays.isEmpty) {
      final days = [
        for (var day = 1; day <= 7; day++)
          if (block.weekdays.contains(day)) _dayNames[day - 1],
      ];
      return _Note('Same days as the block: ${days.join(', ')}');
    }
    return GrowingButton(
      label: "Use the block's days",
      onPressed: () => _change(weekdays: const {}),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: children,
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: ShadTheme.of(context).textTheme.muted);
}

class _Preview extends StatelessWidget {
  const _Preview(this.times);

  final List<ClockTime> times;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final colors = theme.colorScheme;
    final alerts = times.length == 1 ? 'alert' : 'alerts';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: colors.card, borderRadius: theme.radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Text(
            '${times.length} $alerts a day',
            style: theme.textTheme.h4.copyWith(color: colors.cardForeground),
          ),
          Text(
            times.join(', '),
            style: theme.textTheme.list.copyWith(
              color: colors.mutedForeground,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final color = theme.colorScheme.destructive;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 2),
          borderRadius: theme.radius,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Icon(
              LucideIcons.triangleAlert,
              size: 20,
              applyTextScaling: true,
              color: color,
            ),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.small.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
