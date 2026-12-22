import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/column_wrap.dart';
import '../components/empty_state.dart';
import '../components/entry_problem.dart';
import '../components/growing_button.dart';
import '../components/name_dialog.dart';
import '../components/playing_builder.dart';
import '../components/playing_text.dart';
import '../components/problem_notice.dart';
import '../components/schedule_text.dart';
import '../components/screen_band.dart';
import '../components/single_write.dart';
import '../components/surface.dart';
import '../components/task_row.dart';
import '../data/routine_repository.dart';
import '../data/task_repository.dart';
import '../domain/routine.dart';
import '../domain/schedule.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import 'entry_screen.dart';
import 'play_actions.dart';
import 'routine_alerts_screen.dart';
import 'task_picker_screen.dart';

/// The week of one routine: its entries, grouped under their block.
class RoutineScreen extends StatefulWidget {
  const RoutineScreen({
    super.key,
    required this.tasks,
    required this.routines,
    required this.routineId,
    required this.now,
  });

  final TaskRepository tasks;
  final RoutineRepository routines;
  final String routineId;
  final DateTime Function() now;

  @override
  State<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends State<RoutineScreen>
    with SingleWrite, PlayActions {
  @override
  RoutineRepository get routines => widget.routines;

  @override
  DateTime Function() get now => widget.now;

  late final _routine = widget.routines.watch(widget.routineId);

  Future<void> _add() async {
    final task = await Navigator.push(
      context,
      MaterialPageRoute<Task>(
        builder: (_) => TaskPickerScreen(tasks: widget.tasks),
      ),
    );
    if (task != null && mounted) _openEntry(EntryToOpen.adding(task.id));
  }

  void _openEntry(EntryToOpen entry) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => EntryScreen(
        tasks: widget.tasks,
        routines: widget.routines,
        routineId: widget.routineId,
        entry: entry,
      ),
    ),
  );

  void _openAlerts() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => RoutineAlertsScreen(
        tasks: widget.tasks,
        routines: widget.routines,
        routineId: widget.routineId,
      ),
    ),
  );

  Future<void> _rename(String current) =>
      write(context.texts.routineNotRenamed, () async {
        final name = await askName(
          context,
          title: context.texts.renameRoutine,
          initial: current,
          action: context.texts.rename,
        );
        if (name == null) return;
        await widget.routines.update(
          widget.routineId,
          (latest) => latest.copyWith(name: name),
        );
      });

  @override
  Widget build(BuildContext context) => PopScope(
    // A write that fails has to be able to say so.
    canPop: !isBusy,
    child: Scaffold(
      backgroundColor: ShadTheme.of(context).colorScheme.background,
      body: PlayingBuilder(
        routines: widget.routines,
        now: widget.now,
        builder: (context, playing) => StreamBuilder(
          stream: _routine,
          builder: (context, snapshot) {
            final texts = context.texts;
            final routine = snapshot.data;
            if (snapshot.hasError) {
              return _page(ProblemNotice(texts.routineNotOpened));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return _message(texts.openingRoutine);
            }
            if (routine == null) {
              return _message(texts.routineDeleted);
            }
            final current = playing.data?.playing;
            final plays = current?.routine.id == routine.id;
            final content = routine.entries.isEmpty
                ? EmptyState(
                    title: texts.routineEmpty,
                    message: texts.routineEmptyHint,
                    action: texts.addTask,
                    onAction: _add,
                  )
                : _week(context, routine);
            final overhang = routine.entries.isEmpty ? 0.0 : TaskRow.overhang;
            return _page(
              playing.hasError
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 24,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: overhang),
                          child: ProblemNotice(texts.playingNotRead),
                        ),
                        content,
                      ],
                    )
                  : content,
              title: routine.name,
              status: plays ? texts.playing : null,
              subtitle: plays
                  ? current!.duration(playing.data!.now, texts)
                  : null,
              actions: [
                // Left out until it is known which one it is.
                if (plays)
                  (
                    label: texts.pause,
                    icon: LucideIcons.pause,
                    onPressed: pause,
                  )
                else if (playing.hasData)
                  (
                    label: texts.play,
                    icon: LucideIcons.play,
                    onPressed: () => play(routine),
                  ),
                (
                  label: texts.rename,
                  icon: LucideIcons.pencil,
                  onPressed: () => _rename(routine.name),
                ),
                if (routine.entries.isNotEmpty)
                  (
                    label: texts.alerts,
                    icon: LucideIcons.bell,
                    onPressed: _openAlerts,
                  ),
              ],
              overhang: overhang,
            );
          },
        ),
      ),
    ),
  );

  Widget _page(
    Widget child, {
    String? title,
    String? status,
    String? subtitle,
    List<BandAction> actions = const [],
    double overhang = 0,
  }) => BandPage(
    title: title ?? context.texts.routine,
    status: status,
    subtitle: subtitle,
    // Unlike pop, it obeys the PopScope.
    onBack: () => Navigator.maybePop(context),
    actions: actions,
    overhang: overhang,
    child: child,
  );

  Widget _message(String text) =>
      _page(Text(text, style: ShadTheme.of(context).textTheme.p));

  Widget _week(BuildContext context, Routine routine) {
    final top = _byTime(
      routine,
      routine.entries.where((e) => routine.blockOf(e) == null),
    );
    bool isCard(RoutineEntry entry) =>
        entry.isBlock || routine.entriesIn(entry).isNotEmpty;
    Widget item(RoutineEntry entry) => isCard(entry)
        ? _blockCard(context, routine, entry)
        : _row(routine, entry);
    final single = top.whereNot(isCard);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 24,
      children: [
        if (MediaQuery.widthOf(context) >= wideWindow)
          ColumnWrap(
            children: [
              for (final entry in top.where(isCard)) item(entry),
              if (single.isNotEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 5,
                  children: [for (final entry in single) item(entry)],
                ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [for (final entry in top) item(entry)],
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TaskRow.overhang),
          child: GrowingButton(
            label: context.texts.addTask,
            icon: LucideIcons.plus,
            large: true,
            fills: true,
            onPressed: _add,
          ),
        ),
      ],
    );
  }

  Widget _blockCard(BuildContext context, Routine routine, RoutineEntry block) {
    final theme = ShadTheme.of(context);
    final inside = _byTime(routine, routine.entriesIn(block));
    return Surface(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(routine, block, isBlock: true),
          for (final entry in inside) _row(routine, entry),
          if (inside.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TaskRow.overhang,
                0,
                TaskRow.overhang,
                8,
              ),
              child: Text(
                context.texts.blockEmpty,
                style: theme.textTheme.muted,
              ),
            ),
        ],
      ),
    );
  }

  /// An entry, with what is wrong with it under its name.
  Widget _row(Routine routine, RoutineEntry entry, {bool isBlock = false}) {
    final texts = context.texts;
    final warning = routine.warningFor(entry, texts);
    return Column(
      key: ValueKey(entry.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TaskRow(
          name: entry.task.name,
          detail: routine.scheduleOf(entry)?.textIn(texts) ?? texts.noSchedule,
          time: isBlock ? null : '${_startOf(routine, entry) ?? ''}',
          isBlock: isBlock,
          onPressed: () => _openEntry(EntryToOpen.existing(entry.id)),
        ),
        if (warning != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TaskRow.overhang,
              0,
              TaskRow.overhang,
              8,
            ),
            child: ProblemNotice(
              warning,
              actions: [
                if (routine.needsWhen(entry))
                  GrowingButton(
                    label: texts.chooseWhen,
                    spokenLabel: '${texts.chooseWhen}, ${entry.task.name}',
                    icon: LucideIcons.calendarClock,
                    onPressed: () => _openEntry(EntryToOpen.existing(entry.id)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The first alert of a day with [entry], or null when it never alerts.
ClockTime? _startOf(Routine routine, RoutineEntry entry) =>
    routine.canAlert(entry)
    ? timesFor(routine.scheduleOf(entry)!.frequency).first
    : null;

/// The [entries] by their first alert. Those that never alert go last.
List<RoutineEntry> _byTime(Routine routine, Iterable<RoutineEntry> entries) {
  int start(RoutineEntry entry) =>
      _startOf(routine, entry)?.minutes ?? Duration.minutesPerDay;
  final sorted = entries.toList();
  // Not List.sort, which is not stable.
  mergeSort(sorted, compare: (a, b) => start(a).compareTo(start(b)));
  return sorted;
}
