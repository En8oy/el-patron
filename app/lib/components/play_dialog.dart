import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'choice_picker.dart';
import 'confirm_dialog.dart';
import 'day_picker.dart';
import 'growing_button.dart';
import 'problem_notice.dart';

/// How long a routine plays: through the day of [until], or without an end.
typedef PlayChoice = ({DateTime? until});

/// Asks how long to play the routine called [name]. Null means the person gave
/// up.
Future<PlayChoice?> askHowLong(
  BuildContext context, {
  required String name,
  required DateTime Function() now,
}) => showAppDialog<PlayChoice>(
  context,
  title: 'Play $name',
  cancel: 'Cancel',
  builder: (_) => _PlayFields(now: now),
);

class _PlayFields extends StatefulWidget {
  const _PlayFields({required this.now});

  final DateTime Function() now;

  @override
  State<_PlayFields> createState() => _PlayFieldsState();
}

class _PlayFieldsState extends State<_PlayFields> {
  bool _ends = false;
  DateTime? _lastDay;
  String? _problem;

  void _submit() {
    if (!_ends) {
      Navigator.pop(context, (until: null));
      return;
    }
    final now = widget.now();
    final lastDay = _lastDay;
    if (lastDay == null) {
      setState(() => _problem = 'Choose the last day');
    } else if (lastDay.isBefore(DateTime(now.year, now.month, now.day))) {
      setState(() => _problem = 'That day is over. Choose another');
    } else {
      Navigator.pop(context, (until: lastDay));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 16,
    children: [
      ChoicePicker(
        label: 'How long?',
        choices: const [
          Choice(
            false,
            'Until I change it',
            hint: 'Pause it or play another one at any time.',
          ),
          Choice(
            true,
            'Until a day I choose',
            hint: 'After it, what played before returns.',
          ),
        ],
        value: _ends,
        onChanged: (ends) => setState(() {
          _ends = ends;
          _problem = null;
        }),
      ),
      if (_ends)
        DayPicker(
          label: 'Last day',
          value: _lastDay,
          today: widget.now(),
          onChanged: (day) => setState(() {
            _lastDay = day;
            _problem = null;
          }),
        ),
      if (_problem case final problem?) ProblemNotice(problem),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          GrowingButton(
            label: 'Cancel',
            onPressed: () => Navigator.pop(context),
          ),
          GrowingButton(
            label: 'Play',
            icon: LucideIcons.play,
            variant: ShadButtonVariant.primary,
            onPressed: _submit,
          ),
        ],
      ),
    ],
  );
}
