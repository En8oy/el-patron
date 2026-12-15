import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/choice_picker.dart';
import '../components/confirm_dialog.dart';
import '../components/edit_form.dart';
import '../components/entry_problem.dart';
import '../components/frequency_picker.dart';
import '../components/growing_button.dart';
import '../components/note.dart';
import '../components/problem_notice.dart';
import '../components/schedule_editor.dart';
import '../components/schedule_text.dart';
import '../components/screen_band.dart';
import '../components/single_write.dart';
import '../data/routine_repository.dart';
import '../data/task_repository.dart';
import '../domain/id.dart';
import '../domain/routine.dart';
import '../domain/schedule.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';

/// What the editor shows for a task without any schedule. It has to be filled
/// in before saving.
const _noSchedule = Schedule(weekdays: {}, frequency: ExactTimes([]));

/// Where a changed schedule applies.
enum _Scope { thisRoutine, everywhere }

/// The entry an [EntryScreen] edits, or the task it adds.
class EntryToOpen {
  const EntryToOpen.existing(String this.entryId) : taskId = null;
  const EntryToOpen.adding(String this.taskId) : entryId = null;

  final String? entryId;
  final String? taskId;
}

/// When a task happens in a routine, and which block it sits in. Nothing is
/// stored until the person saves.
class EntryScreen extends StatefulWidget {
  const EntryScreen({
    super.key,
    required this.tasks,
    required this.routines,
    required this.routineId,
    required this.entry,
  });

  final TaskRepository tasks;
  final RoutineRepository routines;
  final String routineId;
  final EntryToOpen entry;

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

/// What is stored now, which can change while the screen is open.
typedef _Stored = ({Routine routine, Task task, RoutineEntry? entry});

class _EntryScreenState extends State<EntryScreen> with SingleWrite {
  final _form = GlobalKey<EditFormState>();
  late final _routine = widget.routines.watch(widget.routineId);
  late final _library = widget.tasks.watchAll();
  late final _id = widget.entry.entryId ?? newId();

  // Only what the person changed, on top of what is stored.

  /// The new schedule, or null while it is as stored.
  Schedule? _edited;

  /// Whether the stored schedule of its own is dropped.
  bool _backToUsual = false;

  /// The new block, if any. Null while it is as stored.
  ({String? id})? _moved;

  /// The last that was read. Shown while the page closes, when the entry may be
  /// gone already, and after a read error.
  _Stored? _last;

  /// The entry with the person's changes. Any schedule that is not the usual
  /// one counts as its own here, until saving asks where it applies.
  RoutineEntry _draft(_Stored stored) {
    final own = _backToUsual ? null : stored.entry?.ownSchedule;
    final unchanged =
        _edited == null || own == null && _edited == stored.task.usualSchedule;
    final blockId = _moved == null ? stored.entry?.blockEntryId : _moved!.id;
    final exists = stored.routine.entries.any((e) => e.id == blockId);
    return RoutineEntry(
      id: _id,
      task: stored.task,
      blockEntryId: exists ? blockId : null,
      ownSchedule: unchanged ? own : _edited,
    );
  }

  /// Whether saving must ask where the schedule of [draft] applies: it is new,
  /// not an update of one this entry already had.
  bool _needsScope(_Stored stored, RoutineEntry draft) =>
      !draft.inherits && (_backToUsual || stored.entry?.ownSchedule == null);

  void _move(RoutineEntry draft, Schedule? oldBlock, String? blockId) =>
      setState(() {
        if (blockId == null) {
          // As when the block is removed: what it borrowed stays.
          final schedule = draft.baseSchedule;
          final resolved = schedule?.within(oldBlock);
          if (resolved != schedule) _edited = resolved;
        }
        _moved = (id: blockId);
      });

  Future<void> _save(_Stored stored, Routine routine, RoutineEntry draft) {
    if (!routine.canAlert(draft) ||
        routine.fitProblemOf(draft, context.texts) != null) {
      _form.currentState!.showFirstProblem();
      return Future.value();
    }
    return write('The schedule was not saved', () async {
      var scope = _Scope.thisRoutine;
      if (_needsScope(stored, draft)) {
        final chosen = await _askScope(routine, draft);
        if (chosen == null) return;
        scope = chosen;
      }
      final everywhere = scope == _Scope.everywhere;
      final entry = RoutineEntry(
        id: _id,
        task: draft.task,
        blockEntryId: draft.blockEntryId,
        ownSchedule: everywhere ? null : draft.ownSchedule,
      );
      await widget.routines.update(
        widget.routineId,
        (latest) => latest.copyWith(
          entries: [
            for (final other in latest.entries) other.id == _id ? entry : other,
            if (stored.entry == null) entry,
          ],
        ),
        // After the entry is in its place, which counts for the check that
        // blocks with tasks inside stay blocks.
        afterwards: everywhere
            ? () => widget.tasks.saveUsualSchedule(
                draft.task.id,
                draft.ownSchedule!,
              )
            : null,
      );
      closePage();
    });
  }

  Future<_Scope?> _askScope(Routine routine, RoutineEntry draft) async {
    final texts = context.texts;
    final name = draft.task.name;
    final String? onlyHere;
    if (validate(draft.baseSchedule!).isNotEmpty) {
      // A usual schedule needs days and hours of its own.
      onlyHere =
          'The schedule takes its days or hours from '
          '${routine.blockOf(draft)!.task.name}, so it only works in this '
          'routine.';
    } else if (!draft.isBlock) {
      final needing = await widget.routines.routinesNeedingBlock(
        draft.task.id,
        draft: routine,
      );
      onlyHere = needing.isEmpty
          ? null
          : '${blockInUseText(name, needing, texts)} This one can only apply '
                'in this routine.';
    } else {
      onlyHere = null;
    }
    if (!mounted) return null;
    const cancel = 'Keep editing';
    return showAppDialog<_Scope>(
      context,
      title: 'Where does it apply?',
      message:
          onlyHere ??
          'The schedule can change only here, or be the new usual schedule of '
              '$name in every routine that inherits it.',
      cancel: cancel,
      builder: (context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          GrowingButton(
            label: 'Only in this routine',
            variant: ShadButtonVariant.primary,
            onPressed: () => Navigator.pop(context, _Scope.thisRoutine),
          ),
          if (onlyHere == null)
            GrowingButton(
              label: 'Everywhere it is inherited',
              onPressed: () => Navigator.pop(context, _Scope.everywhere),
            ),
          GrowingButton(label: cancel, onPressed: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  Future<void> _remove(_Stored stored) => write(
    'The task was not taken out',
    () async {
      final hasTasksInside = stored.routine.entriesIn(stored.entry!).isNotEmpty;
      final confirmed = await confirm(
        context,
        title: 'Take ${stored.task.name} out?',
        message: [
          'It leaves ${stored.routine.name}, but stays in your library.',
          if (hasTasksInside)
            'The tasks inside stay and keep their days and hours.',
        ].join(' '),
        action: 'Take out',
        cancel: 'Keep it',
      );
      if (!confirmed) return;
      await widget.routines.removeEntry(_id);
      closePage();
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: StreamBuilder(
      stream: _routine,
      builder: (context, routine) => StreamBuilder(
        stream: _library,
        builder: (context, library) {
          final waiting = ConnectionState.waiting;
          if (routine.hasError || library.hasError) {
            // An open entry stays, with what was changed in it.
            if (_last case final last?) {
              return _editor(
                context,
                last,
                notice:
                    'This task could not be read. Your changes are still here.',
              );
            }
            return _page(
              const ProblemNotice(
                'This task could not be opened. Close the app and open it '
                'again.',
              ),
            );
          }
          if (routine.connectionState == waiting ||
              library.connectionState == waiting) {
            return _message('Opening the task');
          }
          final closing = isBusy || !ModalRoute.of(context)!.isActive;
          final stored = _find(routine.data, library.data!);
          final shown = closing ? stored ?? _last : stored;
          if (shown == null) {
            return _message(
              routine.data == null
                  ? 'This routine was deleted.'
                  : 'This task is gone. It was deleted, or taken out of the '
                        'routine.',
            );
          }
          _last = shown;
          return _editor(context, shown);
        },
      ),
    ),
  );

  /// Null when the routine, the entry or the task is gone.
  _Stored? _find(Routine? routine, List<Task> library) {
    if (routine == null) return null;
    final entry = routine.entries.firstWhereOrNull(
      (e) => e.id == widget.entry.entryId,
    );
    final task =
        entry?.task ??
        library.firstWhereOrNull((t) => t.id == widget.entry.taskId);
    if (task == null) return null;
    return (routine: routine, task: task, entry: entry);
  }

  Widget _page(Widget child) => BandPage(
    title: 'Schedule',
    onBack: () => Navigator.pop(context),
    child: child,
  );

  Widget _message(String text) =>
      _page(Text(text, style: ShadTheme.of(context).textTheme.p));

  Widget _editor(BuildContext context, _Stored stored, {String? notice}) {
    final draft = _draft(stored);
    final entries = stored.routine.entries;
    // The routine as it would be after saving here.
    final routine = stored.routine.copyWith(
      entries: [
        for (final other in entries) other.id == _id ? draft : other,
        if (stored.entry == null) draft,
      ],
    );
    final problem = routine.fitProblemOf(draft, context.texts);
    final block = routine.blockOf(draft);

    return SafeArea(
      // The band and the form leave room for the rest.
      top: false,
      bottom: false,
      child: EditForm(
        key: _form,
        header: ScreenBand(
          title: '${stored.task.name} in ${stored.routine.name}',
          maxWidth: editFormWidth(MediaQuery.widthOf(context)),
        ),
        notice: notice,
        hasChanges: stored.entry == null
            ? !draft.inherits || draft.blockEntryId != null
            : draft != stored.entry,
        lossMessage: 'Your changes to this schedule will be lost.',
        busy: isBusy,
        onSave: () => _save(stored, routine, draft),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 24,
          children: [
            NarrowFields(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 24,
                children: [
                  _source(context, stored, draft),
                  ?_place(context, routine, draft, block),
                  if (problem != null) ProblemNotice(problem),
                ],
              ),
            ),
            ScheduleEditor(
              value: draft.baseSchedule ?? _noSchedule,
              block: block?.baseSchedule,
              onChanged: (schedule) => setState(() => _edited = schedule),
            ),
            if (stored.entry != null)
              GrowingButton(
                label: 'Take out of the routine',
                icon: LucideIcons.trash2,
                color: ShadTheme.of(context).colorScheme.destructive,
                onPressed: () => _remove(stored),
              ),
          ],
        ),
      ),
    );
  }

  /// Where the schedule comes from, and the way back to the usual one.
  Widget _source(BuildContext context, _Stored stored, RoutineEntry draft) {
    final theme = ShadTheme.of(context);
    final (title, detail) = switch (draft) {
      _ when draft.baseSchedule == null => (
        'No usual schedule',
        'Say when ${draft.task.name} happens in this routine.',
      ),
      _ when draft.inherits => (
        'The usual schedule',
        'It follows the changes you make to it in other places.',
      ),
      _ when _needsScope(stored, draft) => (
        'A new schedule',
        'Where it applies is asked when you save.',
      ),
      _ => (
        'Only in this routine',
        'It does not follow the usual schedule of the task.',
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: theme.textTheme.h4.copyWith(
                color: theme.colorScheme.foreground,
              ),
            ),
            Text(detail, style: theme.textTheme.muted),
          ],
        ),
        if (!draft.inherits && draft.task.usualSchedule != null)
          GrowingButton(
            label: 'Go back to the usual schedule',
            icon: LucideIcons.undo2,
            onPressed: () => setState(() {
              _edited = null;
              _backToUsual = true;
            }),
          ),
      ],
    );
  }

  /// The choice of a block, or null when the entry cannot go in any.
  Widget? _place(
    BuildContext context,
    Routine routine,
    RoutineEntry draft,
    RoutineEntry? block,
  ) {
    final theme = ShadTheme.of(context);
    if (block == null && draft.isBlock) {
      return Text(
        'A time block. Other tasks of the routine can go inside it.',
        style: theme.textTheme.muted,
      );
    }
    final blocks = [
      for (final other in routine.entries)
        if (other.id == block?.id ||
            other.id != draft.id &&
                other.isBlock &&
                other.blockEntryId == null &&
                !draft.isBlock)
          other,
    ];
    if (blocks.isEmpty || routine.entriesIn(draft).isNotEmpty) return null;

    final schedule = draft.baseSchedule;
    final borrowing = schedule == null || schedule.frequency is ExactTimes
        ? null
        : Schedule(
            weekdays: const {},
            frequency: schedule.frequency.withWindow(null),
            reminderMinutes: schedule.reminderMinutes,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ChoicePicker<String?>(
          label: 'Place in the routine',
          choices: [
            const Choice(null, 'Not in a block'),
            for (final other in blocks)
              Choice(
                other.id,
                [
                  other.task.name,
                  if (other.isBlock)
                    other.baseSchedule!.frequency.textIn(context.texts),
                ].join(', '),
              ),
          ],
          value: block?.id,
          onChanged: (id) => _move(draft, block?.baseSchedule, id),
        ),
        if (block != null && routine.alertsOutsideBlock(draft))
          Note("Some alerts fall outside ${block.task.name}'s days or hours."),
        if (block != null &&
            block.isBlock &&
            borrowing != null &&
            borrowing != schedule)
          GrowingButton(
            label: "Use ${block.task.name}'s days and hours",
            icon: LucideIcons.calendarClock,
            onPressed: () => setState(() => _edited = borrowing),
          ),
      ],
    );
  }
}
