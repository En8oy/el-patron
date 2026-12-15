import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/screen_band.dart';
import '../components/task_row.dart';
import '../data/task_repository.dart';
import '../domain/schedule.dart';
import '../domain/task.dart';
import '../domain/task_bank.dart';
import 'task_screen.dart';

extension on BankSubject {
  String get title => switch (this) {
    BankSubject.exercise => 'Exercise',
    BankSubject.languages => 'Languages',
    BankSubject.study => 'Study',
    BankSubject.work => 'Work',
    BankSubject.healthyHabits => 'Healthy habits',
  };
}

/// The ready-made tasks. Choosing one opens a copy of it, and saving the copy
/// closes the bank too, with the saved task as its result.
class BankScreen extends StatelessWidget {
  const BankScreen({super.key, required this.tasks});

  final TaskRepository tasks;

  Future<void> _open(BuildContext context, Task task) async {
    final saved = await Navigator.push(
      context,
      MaterialPageRoute<Task>(
        builder: (_) => TaskScreen(tasks: tasks, task: copyFromBank(task)),
      ),
    );
    if (saved != null && context.mounted) Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenBand(
            title: 'Task bank',
            subtitle: 'Pick a ready-made task and change what you like.',
            onBack: () => Navigator.pop(context),
          ),
          SafeArea(
            top: false,
            child: PageColumn(
              maxWidth: maxContentWidth + 2 * TaskRow.overhang,
              padding: const EdgeInsets.symmetric(
                horizontal: 24 - TaskRow.overhang,
                vertical: 24,
              ),
              child: _subjects(context),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _subjects(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 24.0;
      final columns = MediaQuery.widthOf(context) >= wideWindow ? 2 : 1;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final MapEntry(key: subject, value: tasks) in taskBank.entries)
            SizedBox(
              width: (constraints.maxWidth - gap * (columns - 1)) / columns,
              child: _subject(context, subject, tasks),
            ),
        ],
      );
    },
  );

  Widget _subject(BuildContext context, BankSubject subject, List<Task> tasks) {
    final theme = ShadTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TaskRow.overhang,
            vertical: 5,
          ),
          child: Semantics(
            header: true,
            child: Text(
              subject.title,
              style: theme.textTheme.h3.copyWith(
                color: theme.colorScheme.foreground,
              ),
            ),
          ),
        ),
        for (final task in tasks)
          TaskRow(
            name: task.name,
            detail: [
              ?task.goal?.text,
              ?task.usualSchedule?.frequency.text,
            ].join(', '),
            icon: LucideIcons.plus,
            onPressed: () => _open(context, task),
          ),
      ],
    );
  }
}

extension on Frequency {
  String get text => switch (this) {
    ExactTimes(:final times) => 'at ${times.join(' and ')}',
    Every(:final minutes) => 'every $minutes minutes',
    TimesPerDay(:final count) => '$count times a day',
    Block(:final window) => '${window.from} to ${window.to}',
  };
}
