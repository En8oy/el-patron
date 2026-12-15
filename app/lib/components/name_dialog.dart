import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import 'confirm_dialog.dart';
import 'growing_button.dart';
import 'growing_input.dart';
import 'problem_notice.dart';

/// Asks for a name, which cannot be empty. Null means the person gave up.
Future<String?> askName(
  BuildContext context, {
  required String title,
  String initial = '',
  required String action,
}) => showAppDialog<String>(
  context,
  title: title,
  cancel: context.texts.cancel,
  builder: (_) => _NameFields(initial: initial, action: action),
);

class _NameFields extends StatefulWidget {
  const _NameFields({required this.initial, required this.action});

  final String initial;
  final String action;

  @override
  State<_NameFields> createState() => _NameFieldsState();
}

class _NameFieldsState extends State<_NameFields> {
  late final _name = TextEditingController(text: widget.initial);
  final _focus = FocusNode();
  bool _showProblem = false;

  String get _trimmed => _name.text.trim();

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    if (_trimmed.isNotEmpty) return Navigator.pop(context, _trimmed);
    setState(() => _showProblem = true);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: Text(
            texts.name,
            style: theme.textTheme.small.copyWith(
              color: theme.colorScheme.foreground,
            ),
          ),
        ),
        GrowingInput(
          name: texts.name,
          controller: _name,
          focusNode: _focus,
          autofocus: true,
          onSubmitted: _submit,
          onChanged: (_) => setState(() {}),
        ),
        if (_showProblem && _trimmed.isEmpty) ProblemNotice(texts.giveItAName),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GrowingButton(
              label: texts.cancel,
              onPressed: () => Navigator.pop(context),
            ),
            GrowingButton(
              label: widget.action,
              variant: ShadButtonVariant.primary,
              onPressed: _submit,
            ),
          ],
        ),
      ],
    );
  }
}
