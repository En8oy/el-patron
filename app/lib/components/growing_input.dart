import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// A text field for one line of text, which wraps instead of hiding a part.
/// Screen readers announce it as [name].
class GrowingInput extends StatelessWidget {
  const GrowingInput({
    super.key,
    required this.name,
    required this.controller,
    this.focusNode,
    this.autofocus = false,
    this.onSubmitted,
    this.onChanged,
    this.keyboard = TextInputType.text,
    this.action = TextInputAction.done,
    this.isProse = true,
    this.hidden = false,
    this.autofillHints = const [],
    this.formatters,
  });

  final String name;
  final TextEditingController controller;
  final FocusNode? focusNode;

  /// Whether the field takes the focus when it appears.
  final bool autofocus;

  /// Called on Enter, or on the [action] of a phone's keyboard, which leave the
  /// field.
  final VoidCallback? onSubmitted;

  final ValueChanged<String>? onChanged;

  final TextInputType keyboard;
  final TextInputAction action;

  /// Whether the keyboard may correct, suggest and learn what is typed, and
  /// begins with a capital.
  final bool isProse;

  /// Shows a dot for each letter. Only then what does not fit is out of sight.
  final bool hidden;

  /// What the password managers can fill in.
  final List<String> autofillHints;

  /// Instead of the one that turns pasted lines into one line.
  final List<TextInputFormatter>? formatters;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      label: name,
      child: ShadInput(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        maxLines: hidden ? 1 : null,
        // Not multiline: Enter finishes instead of adding a line.
        keyboardType: keyboard,
        textInputAction: action,
        textCapitalization: isProse
            ? TextCapitalization.sentences
            : TextCapitalization.none,
        autocorrect: isProse,
        enableSuggestions: isProse,
        enableIMEPersonalizedLearning: isProse,
        obscureText: hidden,
        autofillHints: autofillHints,
        inputFormatters:
            formatters ??
            [
              // Pasted lines become one line, with their words still apart.
              FilteringTextInputFormatter.deny(
                RegExp(r'\r\n?|\n'),
                replacementString: ' ',
              ),
            ],
        onChanged: onChanged,
      ),
    ),
  );
}
