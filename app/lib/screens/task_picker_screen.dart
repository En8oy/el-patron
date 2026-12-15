import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/column_wrap.dart';
import '../components/heading.dart';
import '../components/problem_notice.dart';
import '../components/schedule_text.dart';
import '../components/screen_band.dart';
import '../components/task_row.dart';
import '../data/task_repository.dart';
import '../domain/task.dart';
import '../domain/task_bank.dart';
import '../l10n/texts.dart';
import 'bank_screen.dart';
import 'task_screen.dart';

/// The tasks that can go in a routine: the library first, then the bank. It
/// closes with the chosen task, which is always in the library by then.
class TaskPickerScreen extends StatefulWidget {
  const TaskPickerScreen({super.key, required this.tasks});

  final TaskRepository tasks;

  @override
  State<TaskPickerScreen> createState() => _TaskPickerScreenState();
}

class _TaskPickerScreenState extends State<TaskPickerScreen> {
  late final _library = widget.tasks.watchAll();

  /// Opens the form of a new task, which starts as [task] if given.
  Future<void> _create([Task? task]) async {
    final saved = await Navigator.push(
      context,
      MaterialPageRoute<Task>(
        builder: (_) => TaskScreen(tasks: widget.tasks, task: task),
      ),
    );
    if (saved != null && mounted) Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: BandPage(
      title: 'Add a task',
      onBack: () => Navigator.pop(context),
      actions: [
        (label: 'New task', icon: LucideIcons.plus, onPressed: _create),
      ],
      overhang: TaskRow.overhang,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Inset(child: Heading('Your library')),
          const SizedBox(height: 8),
          StreamBuilder(
            stream: _library,
            builder: (context, snapshot) => _tasks(context, snapshot),
          ),
          const SizedBox(height: 24),
          const _Inset(child: Heading('Task bank')),
          const SizedBox(height: 8),
          BankList(onPicked: (task) => _create(copyFromBank(task))),
        ],
      ),
    ),
  );

  Widget _tasks(BuildContext context, AsyncSnapshot<List<Task>> snapshot) {
    final tasks = snapshot.data;
    if (snapshot.hasError) {
      return const _Inset(
        child: ProblemNotice('Your library could not be opened.'),
      );
    }
    if (tasks == null || tasks.isEmpty) {
      return _Inset(
        child: Text(
          tasks == null
              ? 'Opening your library'
              : 'Your library is empty. Take a task from the bank, or create '
                    'a new one.',
          style: ShadTheme.of(context).textTheme.p,
        ),
      );
    }
    return ColumnWrap(
      runGap: 5,
      children: [
        for (final task in tasks)
          TaskRow(
            key: ValueKey(task.id),
            name: task.name,
            detail: taskDetail(task, context.texts),
            icon: LucideIcons.plus,
            onPressed: () => Navigator.pop(context, task),
          ),
      ],
    );
  }
}

/// Lines its child up with the names of the rows.
class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: TaskRow.overhang),
    child: child,
  );
}
