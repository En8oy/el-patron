import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/confirm_dialog.dart';
import '../components/screen_band.dart';
import '../components/task_form.dart';
import '../data/task_repository.dart';
import '../domain/task.dart';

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
          maxWidth: taskFormWidth(MediaQuery.widthOf(context)),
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

class TaskEditorState extends State<TaskEditor> {
  final _form = GlobalKey<TaskFormState>();

  bool _busy = false;

  /// Whether a save or a deletion is under way. The editor closes by itself
  /// when it ends well, and must stay open until then.
  bool get isBusy => _busy;

  /// See [TaskFormState.confirmLeave].
  Future<bool> confirmLeave() async =>
      await _form.currentState?.confirmLeave() ?? true;

  Future<void> _run(String failure, Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Exception {
      if (!mounted) return;
      ShadToaster.of(context).show(
        ShadToast.destructive(
          // Away from the Save button.
          alignment: Alignment.topCenter,
          title: Text(failure),
          description: const Text('Nothing is lost. Try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _close([Task? saved]) {
    if (!mounted) return;
    final onClose = widget.onClose;
    if (onClose != null) return onClose();
    // Only this page, whatever is on top of it.
    final page = ModalRoute.of(context)!;
    if (page.isCurrent) {
      Navigator.pop(context, saved);
    } else if (page.isActive) {
      Navigator.removeRoute(context, page, saved);
    }
  }

  Future<void> _save(Task task) => _run('The task was not saved', () async {
    await widget.tasks.save(task);
    _close(task);
  });

  Future<void> _delete(Task task) => _run('The task was not deleted', () async {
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
    header: widget.header,
    busy: _busy,
    onSave: _save,
    onCancel: widget.onClose,
    onDelete: widget.inLibrary ? () => _delete(widget.task!) : null,
  );
}
