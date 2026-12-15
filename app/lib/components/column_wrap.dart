import 'package:flutter/widgets.dart';

import 'screen_band.dart';

const _gap = 24.0;

/// Lays out [children] in two columns on wide windows, and in one on others.
class ColumnWrap extends StatelessWidget {
  const ColumnWrap({super.key, this.runGap = _gap, required this.children});

  /// The space between one child and the next below it.
  final double runGap;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = MediaQuery.widthOf(context) >= wideWindow ? 2 : 1;
      return Wrap(
        spacing: _gap,
        runSpacing: runGap,
        children: [
          for (final child in children)
            SizedBox(
              width: (constraints.maxWidth - _gap * (columns - 1)) / columns,
              child: child,
            ),
        ],
      );
    },
  );
}
