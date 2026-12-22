import 'package:flutter/widgets.dart';

import '../domain/task.dart';
import '../l10n/texts.dart';
import 'choice_picker.dart';

/// The choice of how a task alerts. A tap on the selected one is reported too.
class AlertPicker extends StatelessWidget {
  const AlertPicker({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final AlertStyle value;
  final ValueChanged<AlertStyle> onChanged;

  @override
  Widget build(BuildContext context) => ChoicePicker(
    label: label,
    choices: [
      Choice(AlertStyle.fullScreen, context.texts.coverTheScreen),
      Choice(AlertStyle.notification, context.texts.alertAsNotification),
    ],
    value: value,
    onChanged: onChanged,
  );
}
