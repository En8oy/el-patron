import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/column_wrap.dart';
import '../components/heading.dart';
import '../components/schedule_text.dart';
import '../components/screen_band.dart';
import '../components/task_row.dart';
import '../data/task_repository.dart';
import '../domain/task.dart';
import '../domain/task_bank.dart';
import '../l10n/texts.dart';
import 'task_screen.dart';

extension on BankSubject {
  String titleIn(AppTexts t) => switch (this) {
    BankSubject.exercise => t.typeExercise,
    BankSubject.languages => t.subjectLanguages,
    BankSubject.study => t.typeStudy,
    BankSubject.work => t.subjectWork,
    BankSubject.healthyHabits => t.subjectHealthyHabits,
  };
}

/// The ready-made tasks. Choosing one opens a copy of it, and saving the copy
/// closes the bank too, with the saved task as its result.
class BankScreen extends StatelessWidget {
  const BankScreen({super.key, required this.tasks});

  final TaskRepository tasks;

  Future<void> _open(BuildContext context, Task task) async {
    // Made once: the page builds again when the language changes, and the
    // copy must stay as it was.
    final copy = copyFromBank(task);
    final saved = await Navigator.push(
      context,
      MaterialPageRoute<Task>(
        builder: (_) => TaskScreen(tasks: tasks, task: copy),
      ),
    );
    if (saved != null && context.mounted) Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: BandPage(
      title: context.texts.taskBank,
      subtitle: context.texts.bankHint,
      onBack: () => Navigator.pop(context),
      overhang: TaskRow.overhang,
      child: BankList(onPicked: (task) => _open(context, task)),
    ),
  );
}

/// Every task of the bank, by subject.
class BankList extends StatelessWidget {
  const BankList({super.key, required this.onPicked});

  final ValueChanged<Task> onPicked;

  @override
  Widget build(BuildContext context) => ColumnWrap(
    children: [
      for (final MapEntry(key: subject, value: tasks) in taskBank(
        context.language,
      ).entries)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TaskRow.overhang,
                vertical: 5,
              ),
              child: Heading(subject.titleIn(context.texts), small: true),
            ),
            for (final task in tasks)
              TaskRow(
                name: task.name,
                detail: taskDetail(task, context.texts),
                icon: LucideIcons.plus,
                onPressed: () => onPicked(task),
              ),
          ],
        ),
    ],
  );
}
