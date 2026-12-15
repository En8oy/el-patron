import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/schedule.dart';
import '../l10n/texts.dart';
import 'frequency_picker.dart';
import 'growing_button.dart';
import 'number_field.dart';
import 'problem_notice.dart';
import 'schedule_text.dart';
import 'weekday_picker.dart';

/// What to tell the person about each problem, and how to fix it.
extension ScheduleProblemMessage on ScheduleProblem {
  String messageIn(AppTexts t) => switch (this) {
    ScheduleProblem.noDays => t.chooseDays,
    ScheduleProblem.noTimes => t.addTimes,
    ScheduleProblem.noWindow => t.setBothTimes,
    ScheduleProblem.windowBackwards => t.endBeforeStart,
    ScheduleProblem.tooOften => t.alertsTooClose,
  };
}

/// What the editor shows while it has no value.
const defaultSchedule = Schedule(
  weekdays: {1, 2, 3, 4, 5},
  frequency: Every(defaultMinutes, window: defaultWindow),
);

const _defaultInsideBlock = Schedule(
  weekdays: {},
  frequency: Every(defaultMinutes),
);

/// From this width on, the summary sits beside the fields, not below them.
const summaryBesideWidth = 800.0;
const _summaryWidth = 240.0;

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
      (widget.block == null ? defaultSchedule : _defaultInsideBlock);

  /// What the block lends. Null also when it is no block any more.
  Window? get _blockWindow => switch (widget.block?.frequency) {
    Block(:final window) => window,
    _ => null,
  };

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
    final untouched = next.windowOrNull == _blockWindow;
    _change(frequency: inherited && untouched ? next.withWindow(null) : next);
  }

  @override
  Widget build(BuildContext context) {
    final schedule = _schedule;
    final resolved = schedule.within(widget.block);
    // The resolved schedule also shows problems the block's hours cause.
    final problem = validate(resolved).firstOrNull;
    final summary = problem == null
        ? _Preview(timesFor(resolved.frequency))
        : ProblemNotice(problem.messageIn(context.texts));

    return LayoutBuilder(
      builder: (context, constraints) {
        final beside = constraints.maxWidth >= summaryBesideWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 20,
          children: [
            // Always a row, so that the fields keep their state on a resize.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 24,
              children: [
                Expanded(child: _fields(context, schedule, resolved)),
                if (beside) SizedBox(width: _summaryWidth, child: summary),
              ],
            ),
            if (!beside) summary,
          ],
        );
      },
    );
  }

  Widget _fields(BuildContext context, Schedule schedule, Schedule resolved) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
    final block = widget.block;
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
            if (block != null) ?_blockHours(texts),
          ],
        ),
        _Section(
          children: [
            Text(
              texts.days,
              style: theme.textTheme.small.copyWith(
                color: theme.colorScheme.foreground,
              ),
            ),
            WeekdayPicker(
              value: resolved.weekdays,
              onChanged: (days) => _change(weekdays: days),
            ),
            if (block != null) _blockDays(block, texts),
          ],
        ),
        _Section(
          children: [
            NumberField(
              label: texts.reminderMinutes,
              value: schedule.reminderMinutes,
              onChanged: _changeReminder,
              onCleared: () => _changeReminder(null),
            ),
            _Note(texts.reminderHint),
          ],
        ),
      ],
    );
  }

  Widget? _blockHours(AppTexts texts) {
    final hours = _blockWindow;
    if (hours == null || _schedule.frequency is ExactTimes) return null;
    if (_schedule.frequency.windowOrNull == null) {
      return _Note(texts.sameHoursAsBlock('${hours.from}', '${hours.to}'));
    }
    return GrowingButton(
      label: texts.useBlockHours,
      onPressed: () => _change(frequency: _schedule.frequency.withWindow(null)),
    );
  }

  Widget _blockDays(Schedule block, AppTexts texts) {
    if (_schedule.weekdays.isEmpty) {
      final days = [
        for (var day = 1; day <= 7; day++)
          if (block.weekdays.contains(day)) shortWeekdayName(day, texts),
      ];
      return _Note(texts.sameDaysAsBlock(days.join(', ')));
    }
    return GrowingButton(
      label: texts.useBlockDays,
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: colors.card, borderRadius: theme.radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Text(
            context.texts.alertsPerDay(times.length),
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
