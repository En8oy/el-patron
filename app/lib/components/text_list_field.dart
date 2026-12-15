import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'growing_button.dart';
import 'growing_input.dart';

/// A list of short texts, one field each, to add to and remove from.
class TextListField extends StatefulWidget {
  const TextListField({
    super.key,
    required this.label,
    required this.hint,
    required this.itemLabel,
    required this.removeLabel,
    required this.addLabel,
    required this.initial,
    required this.onChanged,
  });

  final String label;
  final String hint;

  /// What screen readers call the text with this number, such as "Message 1".
  final String Function(int number) itemLabel;

  /// What they call the button that removes it.
  final String Function(int number) removeLabel;

  /// The button that adds a text.
  final String addLabel;

  final List<String> initial;

  /// Gets every text as typed, also the empty ones.
  final ValueChanged<List<String>> onChanged;

  @override
  State<TextListField> createState() => _TextListFieldState();
}

class _TextListFieldState extends State<TextListField> {
  late final _items = [for (final text in widget.initial) _Item(text)];

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  void _report() =>
      widget.onChanged([for (final item in _items) item.text.text]);

  void _add() {
    final item = _Item('');
    setState(() => _items.add(item));
    _report();
    item.focus.requestFocus();
  }

  void _remove(_Item item) {
    setState(() => _items.remove(item));
    _report();
    // Its field still uses it until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => item.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Text(
          widget.label,
          style: theme.textTheme.small.copyWith(
            color: theme.colorScheme.foreground,
          ),
        ),
        Text(widget.hint, style: theme.textTheme.muted),
        for (final (i, item) in _items.indexed)
          Row(
            key: ObjectKey(item),
            spacing: 8,
            children: [
              Expanded(
                child: GrowingInput(
                  name: widget.itemLabel(i + 1),
                  controller: item.text,
                  focusNode: item.focus,
                  onChanged: (_) => _report(),
                ),
              ),
              ShadIconButton.ghost(
                icon: Icon(
                  LucideIcons.x,
                  size: 20,
                  applyTextScaling: true,
                  semanticLabel: widget.removeLabel(i + 1),
                ),
                onPressed: () => _remove(item),
              ),
            ],
          ),
        GrowingButton(
          label: widget.addLabel,
          icon: LucideIcons.plus,
          onPressed: _add,
        ),
      ],
    );
  }
}

class _Item {
  _Item(String text) : text = TextEditingController(text: text);

  final TextEditingController text;
  final focus = FocusNode();

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}
