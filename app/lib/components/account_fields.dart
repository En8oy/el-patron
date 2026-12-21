import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import 'growing_input.dart';

/// The email of an account.
class EmailField extends StatelessWidget {
  const EmailField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.autofocus = false,
    this.action = TextInputAction.next,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final TextInputAction action;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) => _Labelled(
    label: context.texts.email,
    child: GrowingInput(
      name: context.texts.email,
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboard: TextInputType.emailAddress,
      action: action,
      isProse: false,
      autofillHints: const [AutofillHints.username, AutofillHints.email],
      formatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
      onSubmitted: onSubmitted,
    ),
  );
}

/// A password, hidden until the person asks to see it.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.label,
    this.isNew = false,
    required this.controller,
    required this.focusNode,
    this.autofocus = false,
    required this.onSubmitted,
  });

  final String label;

  /// Whether the person chooses it now. Then it says what it has to be like.
  final bool isNew;

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final VoidCallback onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return _Labelled(
      label: widget.label,
      hint: widget.isNew ? texts.passwordLength : null,
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: GrowingInput(
              name: widget.label,
              controller: widget.controller,
              focusNode: widget.focusNode,
              autofocus: widget.autofocus,
              // On Android this one would show it, also when it is hidden.
              keyboard: _hidden
                  ? TextInputType.text
                  : TextInputType.visiblePassword,
              isProse: false,
              hidden: _hidden,
              autofillHints: [
                widget.isNew
                    ? AutofillHints.newPassword
                    : AutofillHints.password,
              ],
              // A pasted one often brings the end of its line.
              formatters: [FilteringTextInputFormatter.deny(RegExp(r'[\r\n]'))],
              onSubmitted: widget.onSubmitted,
            ),
          ),
          ShadIconButton.ghost(
            icon: Icon(
              _hidden ? LucideIcons.eye : LucideIcons.eyeOff,
              size: 20,
              applyTextScaling: true,
              semanticLabel: _hidden ? texts.showPassword : texts.hidePassword,
            ),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ],
      ),
    );
  }
}

/// The code of an email. It only takes the digits of what is typed or pasted.
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.autofocus = false,
    this.action = TextInputAction.done,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final TextInputAction action;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) => _Labelled(
    label: context.texts.code,
    child: GrowingInput(
      name: context.texts.code,
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboard: TextInputType.number,
      action: action,
      isProse: false,
      autofillHints: const [AutofillHints.oneTimeCode],
      formatters: [
        FilteringTextInputFormatter.digitsOnly,
        // Longer than any code, also when more is pasted.
        LengthLimitingTextInputFormatter(10),
      ],
      onSubmitted: onSubmitted,
    ),
  );
}

class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, this.hint, required this.child});

  /// Screen readers get it from the [child].
  final String label;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: theme.textTheme.small.copyWith(
              color: theme.colorScheme.foreground,
            ),
          ),
        ),
        child,
        if (hint != null) Text(hint!, style: theme.textTheme.muted),
      ],
    );
  }
}
