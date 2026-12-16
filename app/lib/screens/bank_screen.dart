import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/column_wrap.dart';
import '../components/edit_form.dart';
import '../components/growing_button.dart';
import '../components/growing_input.dart';
import '../components/heading.dart';
import '../components/schedule_text.dart';
import '../components/screen_band.dart';
import '../components/task_row.dart';
import '../data/task_repository.dart';
import '../domain/names.dart';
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
    BankSubject.food => t.subjectFood,
    BankSubject.home => t.subjectHome,
    BankSubject.personalCare => t.subjectPersonalCare,
    BankSubject.calm => t.subjectCalm,
    BankSubject.artAndMusic => t.subjectArtAndMusic,
    BankSubject.money => t.subjectMoney,
    BankSubject.people => t.subjectPeople,
    BankSubject.petsAndPlants => t.subjectPetsAndPlants,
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

/// The tasks of the bank by subject, with a search by task or subject and a
/// choice of one subject.
class BankList extends StatefulWidget {
  const BankList({super.key, required this.onPicked});

  final ValueChanged<Task> onPicked;

  @override
  State<BankList> createState() => _BankListState();
}

class _BankListState extends State<BankList> {
  final _search = TextEditingController();

  // Null stands for every subject.
  final _subject = ShadSelectController<BankSubject?>(initialValue: {null});

  @override
  void dispose() {
    _search.dispose();
    _subject.dispose();
    super.dispose();
  }

  void _showAll() => setState(() {
    _search.clear();
    _subject.value = {null};
  });

  /// The tasks to show, without the subjects that have none.
  Map<BankSubject, List<Task>> _found(BuildContext context) {
    final chosen = _subject.value.single;
    final found = <BankSubject, List<Task>>{};
    for (final MapEntry(key: subject, value: tasks) in taskBank(
      context.language,
    ).entries) {
      if (chosen != null && subject != chosen) continue;
      final title = subject.titleIn(context.texts);
      final matches = [
        for (final task in tasks)
          if (matchesSearch(_search.text, [task.name, title])) task,
      ];
      if (matches.isNotEmpty) found[subject] = matches;
    }
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final found = _found(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 24,
      children: [
        _inset(_filters(context)),
        if (found.isEmpty)
          _inset(_nothingFound(context))
        else
          ColumnWrap(
            children: [
              for (final MapEntry(key: subject, value: tasks) in found.entries)
                Column(
                  key: ValueKey(subject),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _inset(
                      Heading(subject.titleIn(context.texts), small: true),
                      vertical: 5,
                    ),
                    for (final task in tasks)
                      TaskRow(
                        key: ValueKey(task.id),
                        name: task.name,
                        detail: taskDetail(task, context.texts),
                        icon: LucideIcons.plus,
                        onPressed: () => widget.onPicked(task),
                      ),
                  ],
                ),
            ],
          ),
      ],
    );
  }

  /// Lines [child] up with the names of the rows.
  Widget _inset(Widget child, {double vertical = 0}) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: TaskRow.overhang,
      vertical: vertical,
    ),
    child: child,
  );

  Widget _filters(BuildContext context) {
    final texts = context.texts;
    final theme = ShadTheme.of(context);
    final label = theme.textTheme.small.copyWith(
      color: theme.colorScheme.foreground,
    );
    String name(BankSubject? subject) =>
        subject?.titleIn(texts) ?? texts.allCategories;
    return NarrowFields(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          ExcludeSemantics(child: Text(texts.search, style: label)),
          GrowingInput(
            name: texts.search,
            controller: _search,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 4),
          Text(texts.category, style: label),
          ShadSelect<BankSubject?>(
            controller: _subject,
            // Fits above or below the field, also in a low window. The list
            // scrolls.
            maxHeight: math.min(
              kDefaultSelectMaxHeight,
              MediaQuery.heightOf(context) / 2 - 50,
            ),
            options: [
              for (final subject in [null, ...BankSubject.values])
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    selected: _subject.value.contains(subject),
                    child: ShadOption(
                      value: subject,
                      child: Text(name(subject)),
                    ),
                  ),
                ),
            ],
            selectedOptionBuilder: (context, subject) => Semantics(
              button: true,
              child: Text(
                name(subject),
                semanticsLabel: texts.categoryChosen(name(subject)),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }

  Widget _nothingFound(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(
          context.texts.noTaskMatches,
          style: ShadTheme.of(context).textTheme.p,
        ),
      ),
      GrowingButton(label: context.texts.showEveryTask, onPressed: _showAll),
    ],
  );
}
