import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/growing_button.dart';
import '../components/problem_notice.dart';
import '../components/screen_band.dart';
import '../components/task_row.dart';
import '../data/routine_repository.dart';
import '../data/task_repository.dart';
import '../domain/routine.dart';
import '../domain/task.dart';
import 'bank_screen.dart';
import 'task_screen.dart';

const _listWidth = 360.0;

/// The task open beside the list, or null for a new one. The key gives each
/// opening a form of its own, which survives a change of layout.
typedef _Open = ({Task? task, GlobalKey<TaskEditorState> editor});

/// Every task of the person, to create, edit and delete them.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.tasks, required this.routines});

  final TaskRepository tasks;
  final RoutineRepository routines;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late final _tasks = widget.tasks.watchAll();
  late final _routines = widget.routines.watchAll();

  /// Only wide windows open a task here. Phones open it in a [TaskScreen].
  _Open? _open;

  /// Opens the form of [task], or of a new one.
  Future<void> _edit(Task? task) async {
    if (MediaQuery.widthOf(context) < wideWindow) {
      await Navigator.push(
        context,
        MaterialPageRoute<Task>(
          builder: (_) => TaskScreen(
            tasks: widget.tasks,
            task: task,
            inLibrary: task != null,
          ),
        ),
      );
      return;
    }
    final editor = _open?.editor.currentState;
    if (editor != null) {
      if (_open!.task?.id == task?.id) return;
      if (!await editor.confirmLeave() || !mounted) return;
    }
    setState(() => _open = (task: task, editor: GlobalKey()));
  }

  void _openBank() {
    if (_open?.editor.currentState?.isBusy ?? false) return;
    Navigator.push(
      context,
      MaterialPageRoute<Task>(builder: (_) => BankScreen(tasks: widget.tasks)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: StreamBuilder(
      stream: _tasks,
      builder: (context, tasks) => StreamBuilder(
        stream: _routines,
        builder: (context, routines) {
          if (tasks.hasError || routines.hasError) {
            const notice = ProblemNotice(
              'Your library could not be opened. Close the app and open it '
              'again.',
            );
            // An open form stays, with what was typed in it.
            return _open == null
                ? _page(notice)
                : _besideEditor(
                    context,
                    const SingleChildScrollView(
                      primary: false,
                      padding: EdgeInsets.all(24),
                      child: notice,
                    ),
                  );
          }
          if (!tasks.hasData || !routines.hasData) {
            return _page(
              Text(
                'Opening your library',
                style: ShadTheme.of(context).textTheme.p,
              ),
            );
          }
          return _library(context, tasks.data!, routines.data!);
        },
      ),
    ),
  );

  /// The band with a single thing under it.
  Widget _page(Widget child) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ScreenBand(title: 'Library'),
        SafeArea(
          top: false,
          child: PageColumn(padding: const EdgeInsets.all(24), child: child),
        ),
      ],
    ),
  );

  Widget _library(
    BuildContext context,
    List<Task> tasks,
    List<Routine> routines,
  ) {
    final wide = MediaQuery.widthOf(context) >= wideWindow;
    final open = _open;
    if (tasks.isEmpty && open == null) {
      return _page(_EmptyLibrary(onCreate: _edit, onOpenBank: _openBank));
    }

    final list = ListView.builder(
      primary: false,
      key: const PageStorageKey('library'),
      padding: EdgeInsets.zero,
      itemCount: tasks.length + 2,
      itemBuilder: (context, i) {
        if (i == 0) return wide ? const SizedBox(height: 14) : _band();
        if (i > tasks.length) {
          return const SafeArea(top: false, child: SizedBox(height: 14));
        }
        final task = tasks[i - 1];
        return Padding(
          padding: EdgeInsets.fromLTRB(
            24 - TaskRow.overhang,
            i == 1 && !wide ? 14 : 0,
            24 - TaskRow.overhang,
            5,
          ),
          child: TaskRow(
            key: ValueKey(task.id),
            name: task.name,
            detail: _detail(task, routines),
            selected: wide && open?.task?.id == task.id,
            onPressed: () => _edit(task),
          ),
        );
      },
    );
    return wide || open != null ? _besideEditor(context, list) : list;
  }

  Widget _band() => ScreenBand(
    title: 'Library',
    actions: [
      (label: 'New task', icon: LucideIcons.plus, onPressed: () => _edit(null)),
      (label: 'Task bank', icon: LucideIcons.libraryBig, onPressed: _openBank),
    ],
  );

  /// The [list] with the open form beside it. When a window with an open form
  /// becomes narrow, the form takes all of it.
  Widget _besideEditor(BuildContext context, Widget list) {
    final wide = MediaQuery.widthOf(context) >= wideWindow;
    final open = _open;
    if (open != null && !wide) {
      return SafeArea(top: false, bottom: false, child: _editor(open, wide));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _band(),
        Expanded(
          child: SafeArea(
            top: false,
            bottom: false,
            child: PageColumn(
              // The list and the form bring their own side padding.
              maxWidth: maxContentWidth + 48,
              padding: EdgeInsets.zero,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: _listWidth, child: list),
                  Expanded(
                    child: open == null
                        ? const _NothingOpen()
                        : _editor(open, wide),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _editor(_Open open, bool wide) {
    final title = open.task?.name ?? 'New task';
    return TaskEditor(
      key: open.editor,
      tasks: widget.tasks,
      task: open.task,
      inLibrary: open.task != null,
      onClose: () => setState(() => _open = null),
      header: wide ? _PaneTitle(title) : ScreenBand(title: title),
    );
  }
}

String _detail(Task task, List<Routine> routines) {
  final count = routines
      .where((r) => r.entries.any((e) => e.task.id == task.id))
      .length;
  final usage = switch (count) {
    0 => 'not in a routine yet',
    1 => 'in 1 routine',
    _ => 'in $count routines',
  };
  final detail = [?task.goal?.text, usage].join(', ');
  return detail[0].toUpperCase() + detail.substring(1);
}

class _PaneTitle extends StatelessWidget {
  const _PaneTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return PageColumn(
      maxWidth: 640,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: theme.textTheme.h2.copyWith(
            color: theme.colorScheme.foreground,
          ),
        ),
      ),
    );
  }
}

class _NothingOpen extends StatelessWidget {
  const _NothingOpen();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      'Pick a task to change it.',
      style: ShadTheme.of(context).textTheme.muted,
    ),
  );
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onCreate, required this.onOpenBank});

  final ValueChanged<Task?> onCreate;
  final VoidCallback onOpenBank;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'The boss has nothing to shout about',
            style: theme.textTheme.h2,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Give him a task: something you want to do, like going to the gym '
          'or studying English. Create your own, or take one from the bank.',
          style: theme.textTheme.p,
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            GrowingButton(
              label: 'Create a task',
              icon: LucideIcons.plus,
              variant: ShadButtonVariant.primary,
              large: true,
              onPressed: () => onCreate(null),
            ),
            GrowingButton(
              label: 'Open the task bank',
              icon: LucideIcons.libraryBig,
              large: true,
              onPressed: onOpenBank,
            ),
          ],
        ),
      ],
    );
  }
}
