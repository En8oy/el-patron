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
import '../data/refusals.dart';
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

/// What was deleted, maybe on another device, while the screen was open.
enum _Gone { routine, task, entry }

/// The entry was taken out while it was being saved.
class _EntryGone implements Exception {
  const _EntryGone();
}

class _EntryScreenState extends State<EntryScreen> with SingleWrite {
  final _form = GlobalKey<EditFormState>();
  late final _routine = widget.routines.watch(widget.routineId);
  late final _library = widget.tasks.watchAll();

  /// A new one once the entry is saved again as new.
  late String _id = widget.entry.entryId ?? newId();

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

  Future<void> _save(
    _Stored stored,
    Routine routine,
    RoutineEntry draft, {
    _Gone? gone,
  }) {
    if (!routine.canAlert(draft) ||
        routine.fitProblemOf(draft, context.texts) != null) {
      _form.currentState!.showFirstProblem();
      return Future.value();
    }
    return write(context.texts.scheduleNotSaved, () async {
      var target = stored;
      var entry = draft;
      switch (gone) {
        case _Gone.routine:
          throw const RoutineGone();
        case _Gone.task:
          throw const TaskGone();
        case _Gone.entry:
          if (!await _askAddAgain(stored)) return;
          (target, entry) = _asNew(stored, draft);
        case null:
      }
      var scope = _Scope.thisRoutine;
      if (_needsScope(target, entry)) {
        final chosen = await _askScope(routine, entry);
        if (chosen == null) return;
        scope = chosen;
      }
      try {
        await _store(target, entry, scope);
      } on _EntryGone {
        if (!await _isLive(entry.task)) throw const TaskGone();
        if (!mounted || !await _askAddAgain(target)) return;
        (target, entry) = _asNew(target, entry);
        await _store(target, entry, scope);
      }
      closePage();
    });
  }

  /// Writes [draft] where [scope] says, over the entry as it is stored now:
  /// its place and its hours stay as a download left them unless the person
  /// changed them. Throws [_EntryGone] when the entry that [stored] has is no
  /// longer in the routine.
  Future<void> _store(_Stored stored, RoutineEntry draft, _Scope scope) async {
    final everywhere = scope == _Scope.everywhere;
    await widget.routines.update(
      widget.routineId,
      (latest) {
        final entries = latest.entries;
        final now = entries.firstWhereOrNull((e) => e.id == draft.id);
        if (stored.entry != null && now == null) throw const _EntryGone();
        final hoursChanged = _edited != null || _backToUsual || now == null;
        var entry = RoutineEntry(
          id: draft.id,
          task: draft.task,
          blockEntryId: _moved != null || now == null
              ? draft.blockEntryId
              : now.blockEntryId,
          ownSchedule: everywhere
              ? null
              : hoursChanged
              ? draft.ownSchedule
              : now.ownSchedule,
        );
        entry = _outOfMissingBlock(entry, latest, stored.routine);
        return latest.copyWith(
          entries: [
            for (final other in entries) other.id == entry.id ? entry : other,
            if (now == null) entry,
          ],
        );
      },
      // After the entry is in its place, which counts for the check that
      // blocks with tasks inside stay blocks.
      afterwards: everywhere
          ? () => widget.tasks.saveUsualSchedule(
              draft.task.id,
              draft.ownSchedule!,
            )
          : null,
    );
    _id = draft.id;
  }

  /// [entry] out of its block when [latest] no longer has it, with the days
  /// and hours it borrowed from it as it was in [before], as when a block is
  /// removed.
  static RoutineEntry _outOfMissingBlock(
    RoutineEntry entry,
    Routine latest,
    Routine before,
  ) {
    final blockId = entry.blockEntryId;
    if (blockId == null || latest.entries.any((e) => e.id == blockId)) {
      return entry;
    }
    final block = before.entries.firstWhereOrNull((e) => e.id == blockId);
    final schedule = entry.baseSchedule;
    final resolved = schedule?.within(block?.baseSchedule);
    return RoutineEntry(
      id: entry.id,
      task: entry.task,
      ownSchedule: resolved != schedule ? resolved : entry.ownSchedule,
    );
  }

  /// The same [draft] as an entry still to add, with an id of its own, which
  /// the screen takes once it is saved.
  (_Stored, RoutineEntry) _asNew(_Stored stored, RoutineEntry draft) => (
    (routine: stored.routine, task: stored.task, entry: null),
    RoutineEntry(
      id: newId(),
      task: draft.task,
      blockEntryId: draft.blockEntryId,
      ownSchedule: draft.ownSchedule,
    ),
  );

  Future<bool> _isLive(Task task) async =>
      (await widget.tasks.watchAll().first).any((t) => t.id == task.id);

  Future<bool> _askAddAgain(_Stored stored) {
    final texts = context.texts;
    return askSaveAsNew(
      context,
      title: texts.takenOutElsewhere,
      message: texts.entryTakenOutElsewhere(
        stored.task.name,
        stored.routine.name,
      ),
    );
  }

  Future<_Scope?> _askScope(Routine routine, RoutineEntry draft) async {
    final texts = context.texts;
    final name = draft.task.name;
    final String? onlyHere;
    if (validate(draft.baseSchedule!).isNotEmpty) {
      // A usual schedule needs days and hours of its own.
      onlyHere = texts.scheduleNeedsBlock(routine.blockOf(draft)!.task.name);
    } else if (!draft.isBlock) {
      final needing = await widget.routines.routinesNeedingBlock(
        draft.task.id,
        draft: routine,
      );
      onlyHere = needing.isEmpty
          ? null
          : [
              blockInUseText(name, needing, texts),
              texts.scheduleOnlyHere,
            ].join(' ');
    } else {
      onlyHere = null;
    }
    if (!mounted) return null;
    final cancel = texts.keepEditing;
    return showAppDialog<_Scope>(
      context,
      title: texts.whereItApplies,
      message: onlyHere ?? texts.whereItAppliesHint(name),
      cancel: cancel,
      builder: (context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          GrowingButton(
            label: texts.onlyInThisRoutine,
            variant: ShadButtonVariant.primary,
            onPressed: () => Navigator.pop(context, _Scope.thisRoutine),
          ),
          if (onlyHere == null)
            GrowingButton(
              label: texts.everywhereInherited,
              onPressed: () => Navigator.pop(context, _Scope.everywhere),
            ),
          GrowingButton(label: cancel, onPressed: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  Future<void> _remove(_Stored stored) => write(
    context.texts.taskNotTakenOut,
    () async {
      final texts = context.texts;
      final hasTasksInside = stored.routine.entriesIn(stored.entry!).isNotEmpty;
      final confirmed = await confirm(
        context,
        title: texts.takeOutQuestion(stored.task.name),
        message: [
          texts.takingOut(stored.routine.name),
          if (hasTasksInside) texts.takingOutBlock,
        ].join(' '),
        action: texts.takeOut,
        cancel: texts.keepIt,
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
          final texts = context.texts;
          final waiting = ConnectionState.waiting;
          if (routine.hasError || library.hasError) {
            // An open entry stays, with what was changed in it.
            if (_last case final last?) {
              return _editor(context, last, notice: texts.taskNotRead);
            }
            return _page(ProblemNotice(texts.taskNotOpened));
          }
          if (routine.connectionState == waiting ||
              library.connectionState == waiting) {
            return _message(texts.openingTask);
          }
          final closing = isBusy || !ModalRoute.of(context)!.isActive;
          final stored = _find(routine.data, library.data!);
          // An open form stays, with what was changed in it.
          final shown = stored ?? _last;
          if (shown == null) {
            return _message(
              routine.data == null ? texts.routineDeleted : texts.taskGone,
            );
          }
          _last = shown;
          if (stored != null || closing) return _editor(context, shown);
          final gone = routine.data == null
              ? _Gone.routine
              : library.data!.any((t) => t.id == shown.task.id)
              ? _Gone.entry
              : _Gone.task;
          return _editor(
            context,
            shown,
            gone: gone,
            notice: switch (gone) {
              _Gone.routine => texts.routineDeleted,
              _Gone.task => texts.taskGone,
              _Gone.entry => texts.entryTakenOutElsewhere(
                shown.task.name,
                shown.routine.name,
              ),
            },
          );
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
    title: context.texts.schedule,
    onBack: () => Navigator.pop(context),
    child: child,
  );

  Widget _message(String text) =>
      _page(Text(text, style: ShadTheme.of(context).textTheme.p));

  Widget _editor(
    BuildContext context,
    _Stored stored, {
    String? notice,
    _Gone? gone,
  }) {
    final texts = context.texts;
    final draft = _draft(stored);
    final entries = stored.routine.entries;
    // The routine as it would be after saving here.
    final routine = stored.routine.copyWith(
      entries: [
        for (final other in entries) other.id == _id ? draft : other,
        if (stored.entry == null) draft,
      ],
    );
    final problem = routine.fitProblemOf(draft, texts);
    final block = routine.blockOf(draft);

    return SafeArea(
      // The band and the form leave room for the rest.
      top: false,
      bottom: false,
      child: EditForm(
        key: _form,
        header: ScreenBand(
          title: texts.taskInRoutine(stored.task.name, stored.routine.name),
          maxWidth: editFormWidth(MediaQuery.widthOf(context)),
        ),
        notice: notice,
        hasChanges: stored.entry == null
            ? !draft.inherits || draft.blockEntryId != null
            : draft != stored.entry,
        lossMessage: texts.scheduleChangesLost,
        busy: isBusy,
        onSave: () => _save(stored, routine, draft, gone: gone),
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
            if (stored.entry != null && gone == null)
              GrowingButton(
                label: texts.takeOutOfRoutine,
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
    final texts = context.texts;
    final (title, detail) = switch (draft) {
      _ when draft.baseSchedule == null => (
        texts.noUsualSchedule.capitalized,
        texts.sayWhen(draft.task.name),
      ),
      _ when draft.inherits => (
        texts.theUsualSchedule,
        texts.theUsualScheduleHint,
      ),
      _ when _needsScope(stored, draft) => (
        texts.newSchedule,
        texts.newScheduleHint,
      ),
      _ => (texts.onlyInThisRoutine, texts.onlyInThisRoutineHint),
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
            label: texts.backToUsualSchedule,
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
    final texts = context.texts;
    if (block == null && draft.isBlock) {
      return Text(texts.isABlock, style: theme.textTheme.muted);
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
          label: texts.placeInRoutine,
          choices: [
            Choice(null, texts.notInABlock),
            for (final other in blocks)
              Choice(
                other.id,
                [
                  other.task.name,
                  if (other.isBlock)
                    other.baseSchedule!.frequency.textIn(texts),
                ].join(', '),
              ),
          ],
          value: block?.id,
          onChanged: (id) => _move(draft, block?.baseSchedule, id),
        ),
        if (block != null && routine.alertsOutsideBlock(draft))
          Note(texts.alertsOutsideBlock(block.task.name)),
        if (block != null &&
            block.isBlock &&
            borrowing != null &&
            borrowing != schedule)
          GrowingButton(
            label: texts.useDaysAndHoursOf(block.task.name),
            icon: LucideIcons.calendarClock,
            onPressed: () => setState(() => _edited = borrowing),
          ),
      ],
    );
  }
}
