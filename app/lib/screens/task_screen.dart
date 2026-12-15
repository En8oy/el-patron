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
import '../domain/task.dart';
import '../l10n/texts.dart';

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
          title: inLibrary ? task!.name : 'New task',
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
  });

  final TaskRepository tasks;
  final Task? task;
  final bool inLibrary;
  final Widget header;

  /// Called after saving, deleting or cancelling. By default it closes the
  /// page, with the saved task as its result.
  final VoidCallback? onClose;

  @override
  State<TaskEditor> createState() => TaskEditorState();
}

class TaskEditorState extends State<TaskEditor> with SingleWrite {
  final _form = GlobalKey<TaskFormState>();

  /// See [TaskForm.blockProblem].
  String? _blockProblem;

  /// See [EditFormState.confirmLeave].
  Future<bool> confirmLeave() async =>
      await _form.currentState?.confirmLeave() ?? true;

  void _close([Task? saved]) {
    if (!mounted) return;
    final onClose = widget.onClose;
    onClose == null ? closePage(saved) : onClose();
  }

  Future<void> _save(Task task) => write('The task was not saved', () async {
    setState(() => _blockProblem = null);
    try {
      await widget.tasks.save(task);
    } on BlockInUse catch (refusal) {
      if (!mounted) return;
      setState(
        () => _blockProblem = blockInUseText(
          refusal.taskName,
          refusal.routines,
          context.texts,
        ),
      );
      return;
    }
    _close(task);
  });

  Future<void> _delete(Task task) =>
      write('The task was not deleted', () async {
        final routines = await widget.tasks.routinesUsing(task.id);
        if (!mounted) return;
        final confirmed = await confirm(
          context,
          title: 'Delete ${task.name}?',
          message: switch (routines) {
            0 => 'It will be gone from your library.',
            1 =>
              '${task.name} is used in 1 routine. It will be taken out of it '
                  'too.',
            _ =>
              '${task.name} is used in $routines routines. It will be taken '
                  'out of them too.',
          },
          action: 'Delete',
          cancel: 'Keep it',
        );
        if (!confirmed) return;
        await widget.tasks.delete(task.id);
        _close();
      });

  @override
  Widget build(BuildContext context) => TaskForm(
    key: _form,
    initial: widget.task,
    inLibrary: widget.inLibrary,
    header: widget.header,
    busy: isBusy,
    blockProblem: _blockProblem,
    onSave: _save,
    onCancel: widget.onClose,
    onDelete: widget.inLibrary ? () => _delete(widget.task!) : null,
  );
}
