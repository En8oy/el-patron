import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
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
  title: context.texts.playRoutine(name),
  cancel: context.texts.cancel,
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

  /// Gives what to fix in the language of the app.
  String Function(AppTexts t)? _problem;

  void _submit() {
    if (!_ends) {
      Navigator.pop(context, (until: null));
      return;
    }
    final now = widget.now();
    final lastDay = _lastDay;
    if (lastDay == null) {
      setState(() => _problem = (t) => t.chooseLastDay);
    } else if (lastDay.isBefore(DateTime(now.year, now.month, now.day))) {
      setState(() => _problem = (t) => t.dayIsOver);
    } else {
      Navigator.pop(context, (until: lastDay));
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        ChoicePicker(
          label: texts.howLong,
          choices: [
            Choice(false, texts.untilIChangeIt, hint: texts.untilIChangeItHint),
            Choice(true, texts.untilADay, hint: texts.untilADayHint),
          ],
          value: _ends,
          onChanged: (ends) => setState(() {
            _ends = ends;
            _problem = null;
          }),
        ),
        if (_ends)
          DayPicker(
            label: texts.lastDay,
            value: _lastDay,
            today: widget.now(),
            onChanged: (day) => setState(() {
              _lastDay = day;
              _problem = null;
            }),
          ),
        if (_problem case final problem?) ProblemNotice(problem(texts)),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GrowingButton(
              label: texts.cancel,
              onPressed: () => Navigator.pop(context),
            ),
            GrowingButton(
              label: texts.play,
              icon: LucideIcons.play,
              variant: ShadButtonVariant.primary,
              onPressed: _submit,
            ),
          ],
        ),
      ],
    );
  }
}
