import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/id.dart';
import '../domain/schedule.dart';
import '../domain/supervision.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import 'alert_picker.dart';
import 'choice_picker.dart';
import 'edit_form.dart';
import 'growing_button.dart';
import 'growing_input.dart';
import 'note.dart';
import 'number_field.dart';
import 'problem_notice.dart';
import 'schedule_editor.dart';
import 'supervision_editor.dart';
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
    this.onStart,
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

  /// Shows a button to start [initial] while it is supervised and has no
  /// unsaved changes.
  final VoidCallback? onStart;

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

  /// Null while the person has not chosen, and then it follows the type.
  late AlertStyle? _alert = widget.initial?.alert;

  late _GoalKind _goalKind = _kindOf(widget.initial?.goal);

  /// Kept while there is no goal, as is [_schedule] while there is none, so
  /// that a change of mind loses nothing.
  late int? _amount = widget.initial?.goal?.value;

  late List<String> _messages = widget.initial?.messages ?? const [];
  late List<String> _steps = widget.initial?.steps ?? const [];

  late bool _supervised = widget.initial?.supervision != null;

  /// Null until the task is supervised for the first time. Kept while it is
  /// simple, as the goal and the steps are while it is supervised.
  late Supervision? _supervision = widget.initial?.supervision;

  late bool _hasSchedule = widget.initial?.usualSchedule != null;
  late Schedule _schedule = widget.initial?.usualSchedule ?? defaultSchedule;

  /// What the form opened with, to tell whether anything changed.
  late (Task, _GoalKind) _opened;

  /// Move when a download changes these lists, which their fields only read
  /// when they begin.
  int _messagesShown = 0;
  int _stepsShown = 0;
  int _supervisionShown = 0;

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
    final next = widget.initial;
    if (next != null &&
        oldWidget.initial != null &&
        next != oldWidget.initial) {
      _follow(next);
    }
  }

  /// The task as the form opened it, or as the last download left it, in the
  /// shape that [onSave] gets. What differs from it is what the person changed.
  Task get opened => _opened.$1;

  /// Shows what [next] changed in the fields that the person did not touch.
  /// What was typed stays.
  void _follow(Task next) {
    final shaped = _shaped(next);
    final current = _task;
    final before = opened;
    bool follows(Object? Function(Task task) field) =>
        _same(field(current), field(before)) &&
        !_same(field(shaped), field(before));

    if (follows((t) => t.name)) _name.text = next.name;
    if (follows((t) => t.type)) _type = next.type;
    if (follows((t) => t.closing)) {
      _closing = next.closing;
      _closingChosen = _closing != defaultClosing(_type);
    }
    if (follows((t) => t.alert)) _alert = next.alert;
    if (follows((t) => t.goal)) {
      _goalKind = _kindOf(next.goal);
      _amount = next.goal?.value;
    }
    if (follows((t) => t.messages)) {
      _messages = next.messages;
      _messagesShown++;
    }
    if (follows((t) => t.steps)) {
      _steps = next.steps;
      _stepsShown++;
    }
    if (follows((t) => t.usualSchedule)) {
      _hasSchedule = next.usualSchedule != null;
      if (next.usualSchedule case final schedule?) _schedule = schedule;
    }
    if (follows((t) => t.supervision)) {
      _supervised = next.supervision != null;
      if (next.supervision case final supervision?) {
        _supervision = supervision;
        _supervisionShown++;
      }
    }
    _opened = (
      shaped,
      shaped.supervision != null ? _GoalKind.none : _kindOf(shaped.goal),
    );
  }

  /// [task] as the fields of this form would make it.
  static Task _shaped(Task task) {
    final supervised = task.supervision != null;
    return Task(
      id: task.id,
      name: task.name.trim(),
      type: task.type,
      closing: task.closing,
      goal: supervised ? null : task.goal,
      messages: _withoutEmpty(task.messages),
      steps: supervised ? const [] : _withoutEmpty(task.steps),
      usualSchedule: task.usualSchedule,
      supervision: task.supervision,
      alert: task.alert,
    );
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
      _ when _supervised => null,
      (_GoalKind.minutes, final amount?) => Minutes(amount),
      (_GoalKind.repetitions, final amount?) => Repetitions(amount),
      _ => null,
    },
    messages: _withoutEmpty(_messages),
    steps: _supervised ? const [] : _withoutEmpty(_steps),
    usualSchedule: _hasSchedule ? _schedule : null,
    supervision: _supervised ? _supervision : null,
    alert: _alert,
  );

  /// Everything that would be lost by leaving.
  (Task, _GoalKind) get _content =>
      (_task, _supervised ? _GoalKind.none : _goalKind);

  bool get _hasChanges => _content != _opened;

  bool get _lacksName => _name.text.trim().isEmpty;

  bool get _lacksAmount =>
      !_supervised && _goalKind != _GoalKind.none && _amount == null;

  bool get _hasProblems =>
      _lacksName ||
      _lacksAmount ||
      (_supervised && problemsOf(_supervision!).isNotEmpty) ||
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

  /// The first time, each step becomes a part.
  void _changeSupervised(bool supervised) => setState(() {
    _supervised = supervised;
    if (!supervised || _supervision != null) return;
    final steps = _withoutEmpty(_steps);
    _supervision = Supervision(
      parts: [
        for (final step in steps) Part(name: step),
        if (steps.isEmpty) const Part(),
      ],
    );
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
    lossMessage: context.texts.taskChangesLost,
    busy: widget.busy,
    onSave: _save,
    onCancel: widget.onCancel,
    child: _fields(context),
  );

  Widget _fields(BuildContext context) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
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
                  // In this group, so that the fields below keep their place,
                  // and with it the focus, when it goes.
                  if (widget.onStart != null &&
                      widget.initial?.supervision != null &&
                      !_hasChanges)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: GrowingButton(
                        label: texts.start,
                        spokenLabel: texts.startTask(widget.initial!.name),
                        icon: LucideIcons.play,
                        onPressed: widget.onStart!,
                      ),
                    ),
                  ExcludeSemantics(child: Text(texts.name, style: label)),
                  GrowingInput(
                    name: texts.name,
                    controller: _name,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (_showProblems && _lacksName)
                    ProblemNotice(texts.giveTaskAName),
                ],
              ),
              ChoicePicker(
                label: texts.taskType,
                choices: [
                  Choice(TaskType.study, texts.typeStudy),
                  Choice(TaskType.exercise, texts.typeExercise),
                  Choice(TaskType.other, texts.typeOther),
                ],
                value: _type,
                onChanged: _changeType,
              ),
              ChoicePicker(
                label: texts.howYouDoIt,
                choices: [
                  Choice(false, texts.simpleTask, hint: texts.simpleTaskHint),
                  Choice(
                    true,
                    texts.supervisedTask,
                    hint: texts.supervisedTaskHint,
                  ),
                ],
                value: _supervised,
                onChanged: _changeSupervised,
              ),
              if (_supervised)
                SupervisionEditor(
                  key: ValueKey(('supervision', _supervisionShown)),
                  initial: _supervision!,
                  showProblems: _showProblems,
                  onChanged: (supervision) =>
                      setState(() => _supervision = supervision),
                )
              else
                _Group(
                  children: [
                    ChoicePicker(
                      label: texts.goal,
                      choices: [
                        Choice(_GoalKind.none, texts.goalNone),
                        Choice(_GoalKind.minutes, texts.goalInMinutes),
                        Choice(_GoalKind.repetitions, texts.goalInRepetitions),
                      ],
                      value: _goalKind,
                      onChanged: (kind) => setState(() => _goalKind = kind),
                    ),
                    if (_goalKind != _GoalKind.none)
                      NumberField(
                        label: _goalKind == _GoalKind.minutes
                            ? texts.minutesEachTime
                            : texts.repetitionsEachTime,
                        value: _amount,
                        onChanged: (amount) => setState(() => _amount = amount),
                        onCleared: () => setState(() => _amount = null),
                        zeroClears: true,
                      ),
                    if (_showProblems && _lacksAmount)
                      ProblemNotice(texts.setAmount),
                  ],
                ),
              ChoicePicker(
                label: texts.whenYouFinish,
                choices: [
                  Choice(
                    Closing.requiredNote,
                    texts.requiredNote,
                    hint: texts.requiredNoteHint,
                  ),
                  Choice(
                    Closing.optionalNote,
                    texts.optionalNote,
                    hint: texts.optionalNoteHint,
                  ),
                  Choice(
                    Closing.quantity,
                    texts.confirmQuantity,
                    hint: texts.confirmQuantityHint,
                  ),
                ],
                value: _closing,
                onChanged: _changeClosing,
              ),
              AlertPicker(
                label: texts.howItAlerts,
                value: _alert ?? defaultAlertStyle(_type),
                onChanged: (alert) => setState(() => _alert = alert),
              ),
              // Keys, so that this one does not become the other when they go.
              TextListField(
                key: ValueKey(('messages', _messagesShown)),
                label: texts.bossMessages,
                hint: texts.bossMessagesHint,
                itemLabel: texts.messageNumber,
                removeLabel: texts.removeMessage,
                addLabel: texts.addMessage,
                initial: _messages,
                onChanged: (messages) => setState(() => _messages = messages),
              ),
              if (!_supervised)
                TextListField(
                  key: ValueKey(('steps', _stepsShown)),
                  label: texts.steps,
                  hint: texts.stepsHint,
                  itemLabel: texts.stepNumber,
                  removeLabel: texts.removeStep,
                  addLabel: texts.addStep,
                  initial: _steps,
                  onChanged: (steps) => setState(() => _steps = steps),
                ),
              _Group(
                children: [
                  Text(texts.usualSchedule, style: label),
                  Text(texts.usualScheduleHint, style: theme.textTheme.muted),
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
          Note(texts.routinesKeepSchedule),
          const SizedBox(height: 14),
        ],
        GrowingButton(
          label: _hasSchedule
              ? texts.removeUsualSchedule
              : texts.addUsualSchedule,
          icon: _hasSchedule ? LucideIcons.x : LucideIcons.plus,
          onPressed: () => setState(() => _hasSchedule = !_hasSchedule),
        ),
        if (widget.onDelete != null) ...[
          const SizedBox(height: 24),
          GrowingButton(
            label: texts.deleteTask,
            icon: LucideIcons.trash2,
            color: theme.colorScheme.destructive,
            onPressed: widget.onDelete!,
          ),
        ],
      ],
    );
  }
}

_GoalKind _kindOf(Goal? goal) => switch (goal) {
  null => _GoalKind.none,
  Minutes() => _GoalKind.minutes,
  Repetitions() => _GoalKind.repetitions,
};

/// Whether two values of a field of a task are the same, lists by content.
bool _same(Object? a, Object? b) => const DeepCollectionEquality().equals(a, b);

/// For each field of [typed], what the person changed since [opened], and
/// otherwise what [latest] has: a download since the form opened is kept.
Task mergeTyped(Task typed, {required Task opened, required Task latest}) {
  T pick<T>(T Function(Task task) field) =>
      _same(field(typed), field(opened)) ? field(latest) : field(typed);
  return Task(
    id: typed.id,
    name: pick((t) => t.name),
    type: pick((t) => t.type),
    closing: pick((t) => t.closing),
    goal: pick((t) => t.goal),
    messages: pick((t) => t.messages),
    steps: pick((t) => t.steps),
    usualSchedule: pick((t) => t.usualSchedule),
    supervision: pick((t) => t.supervision),
    alert: pick((t) => t.alert),
  );
}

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
