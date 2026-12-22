import 'package:flutter/widgets.dart';

/// Two buttons in a line, or below each other before a label breaks.
class SideBySide extends StatelessWidget {
  const SideBySide(this.start, this.end, {super.key});

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        constraints.maxWidth < MediaQuery.textScalerOf(context).scale(260)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [start, end],
          )
        : Row(
            spacing: 8,
            children: [
              Expanded(child: start),
              Expanded(child: end),
            ],
          ),
  );
}
