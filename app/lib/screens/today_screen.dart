import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/empty_state.dart';
import '../components/entry_problem.dart';
import '../components/growing_button.dart';
import '../components/heading.dart';
import '../components/plan_row.dart';
import '../components/playing_builder.dart';
import '../components/playing_text.dart';
import '../components/problem_notice.dart';
import '../components/schedule_text.dart';
import '../components/screen_band.dart';
import '../components/task_row.dart' show GoalText;
import '../data/routine_repository.dart';
import '../data/settings_repository.dart';
import '../data/task_repository.dart';
import '../domain/day.dart';
import '../domain/playing.dart';
import '../domain/routine.dart';
import '../domain/schedule.dart';
import '../l10n/texts.dart';
import 'routine_screen.dart';
import 'settings_screen.dart';

/// The plan of today: what the routine that plays asks for, and what is next.
class TodayScreen extends StatelessWidget {
  const TodayScreen({
    super.key,
    required this.tasks,
    required this.routines,
    required this.settings,
    required this.now,
    required this.onChooseRoutine,
  });

  final TaskRepository tasks;
  final RoutineRepository routines;
  final SettingsRepository settings;
  final DateTime Function() now;

  /// Goes to where routines are played.
  final VoidCallback onChooseRoutine;

  void _openRoutine(BuildContext context, Routine routine) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => RoutineScreen(
        tasks: tasks,
        routines: routines,
        routineId: routine.id,
        now: now,
      ),
    ),
  );

  BandAction _settingsAction(BuildContext context) => (
    label: context.texts.settings,
    icon: LucideIcons.settings,
    onPressed: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(settings: settings),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: PlayingBuilder(
      routines: routines,
      now: now,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return BandPage(
            title: context.texts.today,
            actions: [_settingsAction(context)],
            child: const ProblemNotice(
              'Your tasks could not be opened. Close the app and open it '
              'again.',
            ),
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return BandPage(
            title: context.texts.today,
            actions: [_settingsAction(context)],
            child: Text(
              'Opening your day',
              style: ShadTheme.of(context).textTheme.p,
            ),
          );
        }
        final playing = data.playing;
        return playing == null
            ? _nothingPlays(context, data.now)
            : _day(context, playing, data.now);
      },
    ),
  );

  Widget _nothingPlays(BuildContext context, DateTime now) => BandPage(
    title: context.texts.today,
    status: context.texts.noRoutinePlays,
    subtitle: dayText(now, now: now, t: context.texts).capitalized,
    actions: [_settingsAction(context)],
    child: EmptyState(
      title: 'The boss is quiet',
      message:
          'He does not like it. Play a routine, and its tasks of the day show '
          'up here.',
      action: 'Choose a routine',
      actionIcon: LucideIcons.play,
      onAction: onChooseRoutine,
    ),
  );

  Widget _day(BuildContext context, Playing playing, DateTime now) {
    final texts = context.texts;
    final routine = playing.routine;
    final wide = MediaQuery.widthOf(context) >= wideWindow;
    final text = ShadTheme.of(context).textTheme.p;

    final day = dayOf(routine, now);
    final all = [
      for (final task in day) ...[task, ...task.inside],
    ];
    final nextAt = all.map((t) => t.nextAlert(now)).nonNulls.minOrNull;
    final next = [
      if (nextAt != null)
        for (final task in all)
          if (task.nextAlert(now) == nextAt) task,
    ];
    // A block only says that its tasks begin.
    final first =
        next.firstWhereOrNull((t) => t.blockEnd == null) ?? next.firstOrNull;

    final plan = [
      if (day.isEmpty)
        Text(
          '${routine.name} has no alerts on ${weekdayName(now.weekday, texts)}s.',
          style: text,
        ),
      for (final task in day) _task(routine, task, next, now, texts),
    ];
    final silent = routine.entries.where((e) => !routine.canAlert(e)).length;
    final problem = silent == 0
        ? null
        : ProblemNotice(
            silent == 1
                ? '1 task will not alert. Open the routine to fix its schedule.'
                : '$silent tasks will not alert. Open the routine to fix '
                      'their schedules.',
          );
    final open = GrowingButton(
      label: 'Open ${routine.name}',
      icon: LucideIcons.calendarDays,
      onPressed: () => _openRoutine(context, routine),
    );

    return BandPage(
      title: switch (first) {
        _ when day.isEmpty => texts.nothingToday,
        null => texts.nothingLeftToday,
        final first => texts.taskAtTime(first.entry.task.name, _clock(nextAt!)),
      },
      status: playing.status(now, texts),
      subtitle: [
        ?playing.afterwards(texts),
        dayText(now, now: now, t: texts).capitalized,
      ].join('\n'),
      actions: [
        (
          label: texts.switchRoutine,
          icon: LucideIcons.arrowLeftRight,
          onPressed: onChooseRoutine,
        ),
        _settingsAction(context),
      ],
      overhang: PlanBlock.overhang,
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 24,
              children: [
                Expanded(flex: 3, child: _Column(children: plan)),
                Expanded(
                  flex: 2,
                  child: _Column(
                    spacing: 12,
                    children: [
                      Heading(routine.name, small: true),
                      Text(playing.duration(now, texts), style: text),
                      ?problem,
                      open,
                    ],
                  ),
                ),
              ],
            )
          : _Column(
              children: [
                if (problem != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [problem, open],
                    ),
                  ),
                ...plan,
                if (day.isEmpty && problem == null)
                  Padding(padding: const EdgeInsets.only(top: 12), child: open),
              ],
            ),
    );
  }

  Widget _task(
    Routine routine,
    DayTask task,
    List<DayTask> next,
    DateTime now,
    AppTexts texts,
  ) {
    final entry = task.entry;
    final schedule = routine.scheduleOf(entry)!;
    final state = switch (task) {
      _ when next.contains(task) => PlanState.next,
      _ when task.isOver(now) => PlanState.passed,
      _ => PlanState.later,
    };
    if (task.blockEnd != null) {
      return PlanBlock(
        key: ValueKey(entry.id),
        name: entry.task.name,
        hours: schedule.frequency.textIn(texts),
        state: state,
        children: [
          for (final inside in task.inside)
            _task(routine, inside, next, now, texts),
        ],
      );
    }
    return PlanRow(
      key: ValueKey(entry.id),
      time: _clock(task.alertToShow(now)),
      name: entry.task.name,
      detail: [
        ?entry.task.goal?.textIn(texts),
        if (task.alerts.length > 1) schedule.frequency.textIn(texts),
      ].join(', ').capitalized,
      state: state,
    );
  }
}

String _clock(DateTime moment) => '${ClockTime(moment.hour, moment.minute)}';

/// A column whose rows, but not its blocks, line up with the band's text.
class _Column extends StatelessWidget {
  const _Column({this.spacing = 8, required this.children});

  final double spacing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: spacing,
    children: [
      for (final child in children)
        child is PlanBlock
            ? child
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PlanBlock.overhang,
                ),
                child: child,
              ),
    ],
  );
}
