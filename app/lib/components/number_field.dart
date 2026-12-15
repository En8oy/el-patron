import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// A labelled whole number greater than zero.
///
/// Every valid number is reported as it is typed. When the text becomes empty
/// or invalid, the number the field had when it gained the focus is reported
/// again, and shows once the person leaves the field. With [onCleared], an
/// empty field means no number instead, and with [zeroClears] so does a zero.
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.onCleared,
    this.zeroClears = false,
  });

  final String label;
  final int? value;
  final ValueChanged<int> onChanged;
  final VoidCallback? onCleared;
  final bool zeroClears;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _text = TextEditingController(text: _heldText);

  /// What the parent has. It is ahead of [NumberField.value] between a report
  /// and the next frame.
  late int? _held = widget.value;

  /// What the parent had when the field gained the focus.
  late int? _remembered = widget.value;

  String get _heldText => _held?.toString() ?? '';

  @override
  void didUpdateWidget(NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _held) return;
    _held = _remembered = widget.value;
    if (_held != int.tryParse(_text.text)) _text.text = _heldText;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _onTyped(String text) {
    final number = int.tryParse(text);
    if (number != null && number > 0) {
      _report(number);
    } else if (widget.onCleared != null &&
        (text.isEmpty || widget.zeroClears)) {
      _report(null);
    } else if (_held != null) {
      _report(_remembered);
    }
  }

  void _report(int? number) {
    if (number == _held) return;
    _held = number;
    if (number == null) {
      widget.onCleared?.call();
    } else {
      widget.onChanged(number);
    }
  }

  void _onFocusChange(bool focused) {
    if (focused) {
      _remembered = _held;
    } else {
      _text.text = _heldText;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text(
            widget.label,
            style: theme.textTheme.small.copyWith(
              color: theme.colorScheme.foreground,
            ),
          ),
          SizedBox(
            // Four digits at the current text size, plus padding and borders.
            width: MediaQuery.textScalerOf(context).scale(64) + 32,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: _onFocusChange,
              child: ShadInput(
                controller: _text,
                style: theme.textTheme.large,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                onChanged: _onTyped,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
