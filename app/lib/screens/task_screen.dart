import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/confirm_dialog.dart';
import '../components/edit_form.dart';
import '../components/entry_problem.dart';
import '../components/screen_band.dart';
import '../components/single_write.dart';
import '../components/task_form.dart';
import '../data/refusals.dart';
import '../data/task_repository.dart';
import '../domain/id.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import 'supervision_screen.dart';

/// A page that creates or edits a task. It closes with the saved task, or with
/// null when nothing was saved.
class TaskScreen extends StatelessWidget {
  const TaskScreen({
    super.key,
    required this.tasks,
    this.task,
    this.inLibrary = false,
  });

  final TaskRepository tasks;

  /// What the form opens with.
  final Task? task;

  /// Whether [task] is in the library already, not a copy about to be added.
  final bool inLibrary;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: SafeArea(
      // The band and the form leave room for the rest.
      top: false,
      bottom: false,
      child: TaskEditor(
        tasks: tasks,
        task: task,
        inLibrary: inLibrary,
        header: ScreenBand(
          title: inLibrary ? task!.name : context.texts.newTask,
          maxWidth: editFormWidth(MediaQuery.widthOf(context)),
        ),
      ),
    ),
  );
}

/// The form of a task, with saving and deleting. It is the body of
/// [TaskScreen], and a pane of the library on wide windows.
class TaskEditor extends StatefulWidget {
  const TaskEditor({
    super.key,
    required this.tasks,
    this.task,
    this.inLibrary = false,
    required this.header,
    this.onClose,
    this.watches = true,
  });

  final TaskRepository tasks;

  /// What the form opens with. Without [watches], the parent gives the task as
  /// it is stored each time it changes.
  final Task? task;
  final bool inLibrary;
  final Widget header;

  /// Whether the editor reads the stored task itself, to follow downloads.
  final bool watches;

  /// Called after saving, deleting or cancelling. By default it closes the
  /// page, with the saved task as its result.
  final VoidCallback? onClose;

  @override
  State<TaskEditor> createState() => TaskEditorState();
}

class TaskEditorState extends State<TaskEditor> with SingleWrite {
  final _form = GlobalKey<TaskFormState>();

  /// Why the last save was refused. Its text is made in [build], so that it
  /// follows the language.
  BlockInUse? _refusal;

  /// See [EditFormState.confirmLeave].
  Future<bool> confirmLeave() async =>
      await _form.currentState?.confirmLeave() ?? true;

  void _close([Task? saved]) {
    if (!mounted) return;
    final onClose = widget.onClose;
    onClose == null ? closePage(saved) : onClose();
  }

  Future<void> _save(Task task) => write(context.texts.taskNotSaved, () async {
    setState(() => _refusal = null);
    final opened = _form.currentState!.opened;
    Task saved;
    try {
      // What the person did not change stays as a download left it.
      saved = await widget.tasks.update(
        task.id,
        (latest) => latest == null
            ? task
            : mergeTyped(task, opened: opened, latest: latest),
      );
    } on BlockInUse catch (refusal) {
      if (!mounted) return;
      setState(() => _refusal = refusal);
      return;
    } on TaskGone {
      if (!mounted) return;
      final texts = context.texts;
      final asNew = await askSaveAsNew(
        context,
        title: texts.deletedElsewhere,
        message: texts.taskDeletedElsewhere(widget.task?.name ?? task.name),
      );
      // Without it, the form stays with what was typed.
      if (!asNew) return;
      saved = task.copyWith(id: newId());
      await widget.tasks.save(saved);
    }
    _close(saved);
  });

  Future<void> _delete(Task task) =>
      write(context.texts.taskNotDeleted, () async {
        final routines = await widget.tasks.routinesUsing(task.id);
        if (!mounted) return;
        final texts = context.texts;
        final confirmed = await confirm(
          context,
          title: texts.deleteQuestion(task.name),
          message: texts.deletingTask(task.name, routines),
          action: texts.delete,
          cancel: texts.keepIt,
        );
        if (!confirmed) return;
        await widget.tasks.delete(task.id);
        _close();
      });

  void _start() {
    if (!isBusy) openSupervision(context, _last!);
  }

  /// The task as stored now, while it is in the library.
  late final Stream<Task?>? _stored =
      widget.watches && widget.inLibrary && widget.task != null
      ? widget.tasks.watchAll().map(
          (tasks) => tasks.firstWhereOrNull((t) => t.id == widget.task!.id),
        )
      : null;

  /// The last that was read. A deleted task keeps it.
  late Task? _last = widget.task;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _stored,
    builder: (context, stored) {
      if (stored.data case final task?) _last = task;
      if (!widget.watches && widget.task != null) _last = widget.task;
      return _taskForm(context);
    },
  );

  Widget _taskForm(BuildContext context) => TaskForm(
    key: _form,
    initial: _last,
    inLibrary: widget.inLibrary,
    header: widget.header,
    busy: isBusy,
    blockProblem: switch (_refusal) {
      null => null,
      BlockInUse(:final taskName, :final routines) => blockInUseText(
        taskName,
        routines,
        context.texts,
      ),
    },
    onSave: _save,
    onCancel: widget.onClose,
    onDelete: widget.inLibrary ? () => _delete(_last!) : null,
    onStart: widget.inLibrary ? _start : null,
  );
}
