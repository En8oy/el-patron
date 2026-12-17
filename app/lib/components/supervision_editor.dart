import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/supervision.dart';
import '../l10n/texts.dart';
import 'choice_picker.dart';
import 'duration_field.dart';
import 'growing_button.dart';
import 'growing_input.dart';
import 'number_field.dart';
import 'problem_notice.dart';
import 'supervision_text.dart';

/// Edits the parts of a supervised task and how its time is shared out.
///
/// Every change is reported, also one that leaves the supervision with
/// problems: the parent decides whether to save. They are only shown with
/// [showProblems], each beside what it is about.
class SupervisionEditor extends StatefulWidget {
  const SupervisionEditor({
    super.key,
    required this.initial,
    required this.showProblems,
    required this.onChanged,
  });

  final Supervision initial;
  final bool showProblems;
  final ValueChanged<Supervision> onChanged;

  @override
  State<SupervisionEditor> createState() => _SupervisionEditorState();
}

class _SupervisionEditorState extends State<SupervisionEditor> {
  late int? _total = widget.initial.totalSeconds;

  /// Empty means none, so none shows as empty too.
  late int? _rest = widget.initial.restSeconds == 0
      ? null
      : widget.initial.restSeconds;
  late WhenTimeEnds _whenTimeEnds = widget.initial.whenTimeEnds;
  late final _items = [for (final part in widget.initial.parts) _Item(part)];

  Supervision get _supervision => Supervision(
    parts: [for (final item in _items) item.part],
    totalSeconds: _total,
    restSeconds: _rest ?? 0,
    whenTimeEnds: _whenTimeEnds,
  );

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback change) {
    setState(change);
    widget.onChanged(_supervision);
  }

  void _add() {
    final item = _Item(const Part());
    _change(() => _items.add(item));
    item.focus.requestFocus();
  }

  void _duplicate(int index) =>
      _change(() => _items.insert(index + 1, _Item.copyOf(_items[index])));

  void _move(int index, int to) =>
      _change(() => _items.insert(to, _items.removeAt(index)));

  void _remove(_Item item) {
    _change(() => _items.remove(item));
    // Its field still uses it until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => item.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
    final ink = theme.colorScheme.foreground;
    final supervision = _supervision;
    final problems = problemsOf(supervision);
    final times = problems.isEmpty ? timedParts(supervision) : null;

    List<Widget> notices(int? part, [Set<SupervisionProblem>? among]) => [
      if (widget.showProblems)
        for (final found in problems)
          if (found.part == part && (among?.contains(found.problem) ?? true))
            ProblemNotice(found.messageIn(texts)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 24,
      children: [
        _Group(
          children: [
            DurationField(
              label: texts.totalTime,
              value: _total,
              onChanged: (seconds) => _change(() => _total = seconds),
            ),
            Text(texts.totalTimeHint, style: theme.textTheme.muted),
            ...notices(null, {SupervisionProblem.totalTooLong}),
          ],
        ),
        _Group(
          children: [
            DurationField(
              label: texts.restAfterEachPart,
              value: _rest,
              onChanged: (seconds) => _change(() => _rest = seconds),
            ),
            Text(texts.restAfterEachPartHint, style: theme.textTheme.muted),
            ...notices(null, {SupervisionProblem.badRest}),
          ],
        ),
        _Group(
          children: [
            Text(
              texts.parts,
              style: theme.textTheme.small.copyWith(color: ink),
            ),
            ...notices(null, {
              SupervisionProblem.noParts,
              SupervisionProblem.tooManyParts,
            }),
            for (final (i, item) in _items.indexed)
              _PartCard(
                key: ObjectKey(item),
                item: item,
                number: i + 1,
                seconds: times?[i].seconds,
                notices: notices(i),
                onChange: _change,
                onMoveUp: i == 0 ? null : () => _move(i, i - 1),
                onMoveDown: i == _items.length - 1
                    ? null
                    : () => _move(i, i + 1),
                onDuplicate: () => _duplicate(i),
                onRemove: () => _remove(item),
              ),
            GrowingButton(
              label: texts.addPart,
              icon: LucideIcons.plus,
              onPressed: _add,
            ),
            Text(
              texts.inTotal(supervision.summaryIn(texts)),
              style: theme.textTheme.h4.copyWith(color: ink),
            ),
          ],
        ),
        ChoicePicker(
          label: texts.whenPartTimeEnds,
          choices: [
            Choice(WhenTimeEnds.advance, texts.moveOn),
            Choice(WhenTimeEnds.wait, texts.waitForMe),
          ],
          value: _whenTimeEnds,
          onChanged: (choice) => _change(() => _whenTimeEnds = choice),
        ),
      ],
    );
  }
}

/// A part while it is edited.
class _Item {
  _Item(Part part)
    : name = TextEditingController(text: part.name),
      reps = part.reps,
      seconds = part.seconds,
      rest = part.restSeconds,
      hasOwnTime = part.seconds != null || part.restSeconds != null;

  _Item.copyOf(_Item other)
    : name = TextEditingController(text: other.name.text),
      reps = other.reps,
      seconds = other.seconds,
      rest = other.rest,
      hasOwnTime = other.hasOwnTime;

  final TextEditingController name;
  final focus = FocusNode();
  int? reps;
  int? seconds;
  int? rest;

  /// Whether the fields of its own time and rest are open.
  bool hasOwnTime;

  Part get part {
    final name = this.name.text.trim();
    return Part(
      name: name.isEmpty ? null : name,
      reps: reps,
      seconds: seconds,
      restSeconds: rest,
    );
  }

  void dispose() {
    name.dispose();
    focus.dispose();
  }
}

class _PartCard extends StatelessWidget {
  const _PartCard({
    super.key,
    required this.item,
    required this.number,
    required this.seconds,
    required this.notices,
    required this.onChange,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDuplicate,
    required this.onRemove,
  });

  final _Item item;

  /// Its place, from 1.
  final int number;

  /// Its time as worked out, or null while that cannot be known.
  final int? seconds;

  final List<Widget> notices;

  /// Runs a change to the [item] and reports it.
  final ValueChanged<VoidCallback> onChange;

  /// Null for the first part, as is [onMoveDown] for the last one.
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onDuplicate;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
    final ink = theme.colorScheme.cardForeground;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.card,
        borderRadius: theme.radius,
      ),
      child: _Group(
        children: [
          MergeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(
                  texts.partNumber(number),
                  style: theme.textTheme.h4.copyWith(color: ink),
                ),
                if (seconds != null)
                  Text(
                    clockText(seconds!),
                    style: theme.textTheme.h4.copyWith(
                      color: ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          ExcludeSemantics(
            child: Text(
              texts.name,
              style: theme.textTheme.small.copyWith(color: ink),
            ),
          ),
          GrowingInput(
            name: texts.nameOfPart(number),
            controller: item.name,
            focusNode: item.focus,
            onChanged: (_) => onChange(() {}),
          ),
          NumberField(
            label: texts.repetitions,
            spokenLabel: texts.repetitionsOfPart(number),
            value: item.reps,
            onChanged: (reps) => onChange(() => item.reps = reps),
            onCleared: () => onChange(() => item.reps = null),
            reportsZero: true,
          ),
          if (item.hasOwnTime) ...[
            DurationField(
              label: texts.timeOfPart(number),
              value: item.seconds,
              onChanged: (seconds) => onChange(() => item.seconds = seconds),
            ),
            DurationField(
              label: texts.restAfterPart(number),
              value: item.rest,
              onChanged: (rest) => onChange(() => item.rest = rest),
            ),
            Text(texts.ownTimeHint, style: theme.textTheme.muted),
          ] else
            GrowingButton(
              label: texts.timeOfItsOwn,
              spokenLabel: texts.timeOfItsOwnPart(number),
              icon: LucideIcons.timer,
              onPressed: () => onChange(() => item.hasOwnTime = true),
            ),
          ...notices,
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _action(LucideIcons.arrowUp, texts.movePartUp(number), onMoveUp),
              _action(
                LucideIcons.arrowDown,
                texts.movePartDown(number),
                onMoveDown,
              ),
              _action(
                LucideIcons.copy,
                texts.duplicatePart(number),
                onDuplicate,
              ),
              _action(LucideIcons.x, texts.removePart(number), onRemove),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback? onPressed) =>
      ShadIconButton.ghost(
        icon: Icon(
          icon,
          size: 20,
          applyTextScaling: true,
          semanticLabel: label,
        ),
        enabled: onPressed != null,
        onPressed: onPressed,
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: children,
  );
}
