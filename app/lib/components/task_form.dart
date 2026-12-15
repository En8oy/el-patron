import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/id.dart';
import '../domain/schedule.dart';
import '../domain/task.dart';
import 'choice_picker.dart';
import 'edit_form.dart';
import 'growing_button.dart';
import 'growing_input.dart';
import 'note.dart';
import 'number_field.dart';
import 'problem_notice.dart';
import 'schedule_editor.dart';
import 'text_list_field.dart';

enum _GoalKind { none, minutes, repetitions }

/// Creates a task, or edits [initial]. It fills the space it gets and scrolls.
///
/// [onSave] gets only tasks without problems. Leaving with unsaved changes
/// asks first, also with the system's back button.
class TaskForm extends StatefulWidget {
  const TaskForm({
    super.key,
    this.initial,
    this.inLibrary = false,
    required this.onSave,
    this.onCancel,
    this.onDelete,
    this.busy = false,
    this.blockProblem,
    this.header,
  });

  final Task? initial;

  /// Whether [initial] is in the library already, so that routines may use it.
  final bool inLibrary;

  final ValueChanged<Task> onSave;

  /// Closes the form without saving. By default it closes the page.
  final VoidCallback? onCancel;

  /// Shows a button to delete the task.
  final VoidCallback? onDelete;

  /// Whether the task is being saved or deleted. The form cannot be left
  /// until that ends.
  final bool busy;

  /// Why the usual schedule has to stay a time block, after a save that was
  /// refused. Shown while it is none.
  final String? blockProblem;

  /// Sits above the fields and scrolls with them.
  final Widget? header;

  @override
  State<TaskForm> createState() => TaskFormState();
}

class TaskFormState extends State<TaskForm> {
  final _form = GlobalKey<EditFormState>();

  late final String _id = widget.initial?.id ?? newId();
  late final _name = TextEditingController(text: widget.initial?.name);
  late TaskType _type = widget.initial?.type ?? TaskType.other;
  late Closing _closing = widget.initial?.closing ?? defaultClosing(_type);

  /// Whether the closing is the person's choice, which a new type respects.
  late bool _closingChosen;

  late _GoalKind _goalKind = switch (widget.initial?.goal) {
    null => _GoalKind.none,
    Minutes() => _GoalKind.minutes,
    Repetitions() => _GoalKind.repetitions,
  };

  /// Kept while there is no goal, as is [_schedule] while there is none, so
  /// that a change of mind loses nothing.
  late int? _amount = widget.initial?.goal?.value;

  late List<String> _messages = widget.initial?.messages ?? const [];
  late List<String> _steps = widget.initial?.steps ?? const [];
  late bool _hasSchedule = widget.initial?.usualSchedule != null;
  late Schedule _schedule = widget.initial?.usualSchedule ?? defaultSchedule;

  /// What the form opened with, to tell whether anything changed.
  late final (Task, _GoalKind) _opened;

  /// Set by the first attempt to save, so that nothing is wrong before it.
  bool _showProblems = false;

  @override
  void initState() {
    super.initState();
    _closingChosen = _closing != defaultClosing(_type);
    _opened = _content;
  }

  @override
  void didUpdateWidget(TaskForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.blockProblem != null && oldWidget.blockProblem == null) {
      _form.currentState!.showFirstProblem();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Task get _task => Task(
    id: _id,
    name: _name.text.trim(),
    type: _type,
    closing: _closing,
    goal: switch ((_goalKind, _amount)) {
      (_GoalKind.minutes, final amount?) => Minutes(amount),
      (_GoalKind.repetitions, final amount?) => Repetitions(amount),
      _ => null,
    },
    messages: _withoutEmpty(_messages),
    steps: _withoutEmpty(_steps),
    usualSchedule: _hasSchedule ? _schedule : null,
  );

  /// Everything that would be lost by leaving.
  (Task, _GoalKind) get _content => (_task, _goalKind);

  bool get _hasChanges => _content != _opened;

  String? get _nameProblem =>
      _name.text.trim().isEmpty ? 'Give the task a name' : null;

  String? get _goalProblem => _goalKind != _GoalKind.none && _amount == null
      ? 'Set a number greater than zero'
      : null;

  bool get _hasProblems =>
      _nameProblem != null ||
      _goalProblem != null ||
      (_hasSchedule && validate(_schedule).isNotEmpty);

  /// See [EditFormState.confirmLeave].
  Future<bool> confirmLeave() => _form.currentState!.confirmLeave();

  void _save() {
    if (!_hasProblems) return widget.onSave(_task);
    setState(() => _showProblems = true);
    _form.currentState!.showFirstProblem();
  }

  void _changeType(TaskType type) => setState(() {
    _type = type;
    if (!_closingChosen) _closing = defaultClosing(type);
  });

  void _changeClosing(Closing closing) => setState(() {
    _closing = closing;
    _closingChosen = true;
  });

  @override
  Widget build(BuildContext context) => EditForm(
    key: _form,
    header: widget.header,
    hasChanges: _hasChanges,
    lossMessage: 'Your changes to this task will be lost.',
    busy: widget.busy,
    onSave: _save,
    onCancel: widget.onCancel,
    child: _fields(context),
  );

  Widget _fields(BuildContext context) {
    final theme = ShadTheme.of(context);
    final label = theme.textTheme.small.copyWith(
      color: theme.colorScheme.foreground,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NarrowFields(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 24,
            children: [
              _Group(
                children: [
                  ExcludeSemantics(child: Text('Name', style: label)),
                  GrowingInput(
                    name: 'Name',
                    controller: _name,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (_showProblems) ?_notice(_nameProblem),
                ],
              ),
              ChoicePicker(
                label: 'Type',
                choices: const [
                  Choice(TaskType.study, 'Study'),
                  Choice(TaskType.exercise, 'Exercise'),
                  Choice(TaskType.other, 'Other'),
                ],
                value: _type,
                onChanged: _changeType,
              ),
              _Group(
                children: [
                  ChoicePicker(
                    label: 'Goal',
                    choices: const [
                      Choice(_GoalKind.none, 'None'),
                      Choice(_GoalKind.minutes, 'Minutes'),
                      Choice(_GoalKind.repetitions, 'Repetitions'),
                    ],
                    value: _goalKind,
                    onChanged: (kind) => setState(() => _goalKind = kind),
                  ),
                  if (_goalKind != _GoalKind.none)
                    NumberField(
                      label: _goalKind == _GoalKind.minutes
                          ? 'Minutes each time'
                          : 'Repetitions each time',
                      value: _amount,
                      onChanged: (amount) => setState(() => _amount = amount),
                      onCleared: () => setState(() => _amount = null),
                      zeroClears: true,
                    ),
                  if (_showProblems) ?_notice(_goalProblem),
                ],
              ),
              ChoicePicker(
                label: 'When you finish',
                choices: const [
                  Choice(
                    Closing.requiredNote,
                    'Write a note',
                    hint: 'You write what you did. No note, no finish.',
                  ),
                  Choice(
                    Closing.optionalNote,
                    'Note if you want',
                    hint: 'You can write a note, or finish without one.',
                  ),
                  Choice(
                    Closing.quantity,
                    'Confirm how much',
                    hint:
                        'You say how much you did. You can add a note if you '
                        'want.',
                  ),
                ],
                value: _closing,
                onChanged: _changeClosing,
              ),
              TextListField(
                label: 'Messages from the boss',
                hint: 'What he shouts when it is time.',
                itemName: 'message',
                initial: _messages,
                onChanged: (texts) => setState(() => _messages = texts),
              ),
              TextListField(
                label: 'Steps',
                hint: 'The parts of the task, such as each exercise.',
                itemName: 'step',
                initial: _steps,
                onChanged: (texts) => setState(() => _steps = texts),
              ),
              _Group(
                children: [
                  Text('Usual schedule', style: label),
                  Text(
                    'When it happens, unless a routine says otherwise.',
                    style: theme.textTheme.muted,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_hasSchedule) ...[
          ScheduleEditor(
            value: _schedule,
            onChanged: (schedule) => setState(() => _schedule = schedule),
          ),
          const SizedBox(height: 14),
        ],
        if (widget.blockProblem != null &&
            !(_hasSchedule && _schedule.frequency is Block)) ...[
          ProblemNotice(widget.blockProblem!),
          const SizedBox(height: 14),
        ] else if (!_hasSchedule &&
            widget.inLibrary &&
            widget.initial?.usualSchedule != null) ...[
          const Note('Routines that already use the schedule keep it.'),
          const SizedBox(height: 14),
        ],
        GrowingButton(
          label: _hasSchedule
              ? 'Remove the usual schedule'
              : 'Add a usual schedule',
          icon: _hasSchedule ? LucideIcons.x : LucideIcons.plus,
          onPressed: () => setState(() => _hasSchedule = !_hasSchedule),
        ),
        if (widget.onDelete != null) ...[
          const SizedBox(height: 24),
          GrowingButton(
            label: 'Delete task',
            icon: LucideIcons.trash2,
            color: theme.colorScheme.destructive,
            onPressed: widget.onDelete!,
          ),
        ],
      ],
    );
  }
}

Widget? _notice(String? problem) =>
    problem == null ? null : ProblemNotice(problem);

List<String> _withoutEmpty(List<String> texts) => [
  for (final text in texts)
    if (text.trim() case final trimmed when trimmed.isNotEmpty) trimmed,
];

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: children,
  );
}
