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
    required this.onChanged,
  });

  final String name;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      label: name,
      child: ShadInput(
        controller: controller,
        focusNode: focusNode,
        maxLines: null,
        // Not multiline: Enter finishes instead of adding a line.
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        inputFormatters: [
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
