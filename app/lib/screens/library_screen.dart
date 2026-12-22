import 'dart:math' as math;

import 'package:collection/collection.dart';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/empty_state.dart';
import '../components/growing_button.dart';
import '../components/heading.dart';
import '../components/problem_notice.dart';
import '../components/screen_band.dart';
import '../components/section_notices.dart';
import '../components/task_row.dart';
import '../data/routine_repository.dart';
import '../data/task_repository.dart';
import '../domain/routine.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import 'bank_screen.dart';
import 'task_screen.dart';

const _listWidth = 360.0;

/// The least that the form beside the list needs, which the list makes room for.
const _formWidth = 340.0;

/// The task open beside the list, or null for a new one. The key gives each
/// opening a form of its own, which survives a change of layout.
typedef _Open = ({Task? task, GlobalKey<TaskEditorState> editor});

/// Every task of the person, to create, edit and delete them.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.tasks, required this.routines});

  final TaskRepository tasks;
  final RoutineRepository routines;

  @override
  State<LibraryScreen> createState() => LibraryScreenState();
}

class LibraryScreenState extends State<LibraryScreen> {
  late final _tasks = widget.tasks.watchAll();
  late final _routines = widget.routines.watchAll();

  /// Only wide windows open a task here. Phones open it in a [TaskScreen].
  _Open? _open;

  /// The tasks as last read, which the open form follows.
  List<Task> _listed = const [];

  /// The open task as it was last listed, which a form keeps when the task is
  /// deleted elsewhere. Then what was not touched does not go back to older
  /// values.
  Task? _lastListed;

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

  /// Whether a task is open here, and not in a page of its own.
  bool get hasOpenForm => _open != null;

  /// Closes the open form, asking about its changes. Returns false while it has
  /// to stay. An old copy left open could undo a change made from a routine.
  Future<bool> closeForm() async {
    final editor = _open?.editor.currentState;
    if (editor == null) return true;
    if (!await editor.confirmLeave() || !mounted) return false;
    setState(() => _open = null);
    return true;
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
            final notice = ProblemNotice(context.texts.libraryNotOpened);
            // An open form stays, with what was typed in it.
            return _open == null
                ? _page(notice)
                : _besideEditor(
                    context,
                    SingleChildScrollView(
                      primary: false,
                      padding: const EdgeInsets.all(24),
                      child: notice,
                    ),
                  );
          }
          if (!tasks.hasData || !routines.hasData) {
            return _page(
              Text(
                context.texts.openingLibrary,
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
  Widget _page(Widget child) =>
      BandPage(title: context.texts.library, child: child);

  Widget _library(
    BuildContext context,
    List<Task> tasks,
    List<Routine> routines,
  ) {
    _listed = tasks;
    final wide = MediaQuery.widthOf(context) >= wideWindow;
    final open = _open;
    if (tasks.isEmpty && open == null) {
      return _page(
        EmptyState(
          title: context.texts.bossHasNothing,
          message: context.texts.bossHasNothingHint,
          action: context.texts.createTask,
          onAction: () => _edit(null),
          more: GrowingButton(
            label: context.texts.openTaskBank,
            icon: LucideIcons.libraryBig,
            large: true,
            onPressed: _openBank,
          ),
        ),
      );
    }

    final bandAbove = wide && _hasRoomAbove(context);
    final list = ListView.builder(
      primary: false,
      key: const PageStorageKey('library'),
      padding: EdgeInsets.zero,
      itemCount: tasks.length + 2,
      itemBuilder: (context, i) {
        if (i == 0) {
          final notices = SectionNotices.of(context);
          final top = bandAbove ? const SizedBox(height: 14) : _band();
          if (notices.isEmpty) return top;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              top,
              Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  bandAbove ? 10 : 24,
                  24,
                  bandAbove ? 24 : 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: notices,
                ),
              ),
            ],
          );
        }
        if (i > tasks.length) {
          return const SafeArea(top: false, child: SizedBox(height: 14));
        }
        final task = tasks[i - 1];
        return Padding(
          padding: EdgeInsets.fromLTRB(
            24 - TaskRow.overhang,
            i == 1 && !bandAbove ? 14 : 0,
            24 - TaskRow.overhang,
            5,
          ),
          child: TaskRow(
            key: ValueKey(task.id),
            name: task.name,
            detail: _detail(task, routines, context.texts),
            selected: wide && open?.task?.id == task.id,
            onPressed: () => _edit(task),
          ),
        );
      },
    );
    return wide || open != null ? _besideEditor(context, list) : list;
  }

  Widget _band() => ScreenBand(
    title: context.texts.library,
    actions: [
      (
        label: context.texts.newTask,
        icon: LucideIcons.plus,
        onPressed: () => _edit(null),
      ),
      (
        label: context.texts.taskBank,
        icon: LucideIcons.libraryBig,
        onPressed: _openBank,
      ),
    ],
  );

  /// Whether the band can stay above the list. In a low window, or with large
  /// text, it would leave too little of the list, so it scrolls with it.
  bool _hasRoomAbove(BuildContext context) =>
      MediaQuery.heightOf(context) >=
      MediaQuery.textScalerOf(context).scale(480);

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
        if (_hasRoomAbove(context)) _band(),
        Expanded(
          child: SafeArea(
            top: false,
            bottom: false,
            child: PageColumn(
              // The list and the form bring their own side padding.
              maxWidth: maxContentWidth + 48,
              padding: EdgeInsets.zero,
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: math.min(
                        _listWidth,
                        constraints.maxWidth - _formWidth,
                      ),
                      child: list,
                    ),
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
        ),
      ],
    );
  }

  Widget _editor(_Open open, bool wide) {
    final title = open.task?.name ?? context.texts.newTask;
    final opened = open.task;
    if (opened != null) {
      final listed = _listed.firstWhereOrNull((t) => t.id == opened.id);
      if (listed != null || _lastListed?.id != opened.id) _lastListed = listed;
    }
    return TaskEditor(
      key: open.editor,
      tasks: widget.tasks,
      // As stored now; one that was deleted stays as it was last listed.
      task: opened == null ? null : _lastListed ?? opened,
      watches: false,
      inLibrary: open.task != null,
      onClose: () => setState(() => _open = null),
      header: wide ? _PaneTitle(title) : ScreenBand(title: title),
    );
  }
}

String _detail(Task task, List<Routine> routines, AppTexts texts) {
  final count = routines
      .where((r) => r.entries.any((e) => e.task.id == task.id))
      .length;
  return [?task.aimIn(texts), texts.inRoutines(count)].join(', ').capitalized;
}

class _PaneTitle extends StatelessWidget {
  const _PaneTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => PageColumn(
    maxWidth: 640,
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
    child: Heading(title),
  );
}

class _NothingOpen extends StatelessWidget {
  const _NothingOpen();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      context.texts.pickTask,
      style: ShadTheme.of(context).textTheme.muted,
    ),
  );
}
