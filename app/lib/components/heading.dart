import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme/style_details.dart';
import 'text_growth.dart';

/// The title of a part of a page. A [small] one is a level below.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.small = false, this.color});

  final String text;
  final bool small;

  /// Instead of the theme's.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final style = small ? theme.textTheme.h3 : theme.textTheme.h2;
    return Semantics(
      header: true,
      child: LayoutBuilder(
        builder: (context, constraints) => Text(
          text,
          style: style.copyWith(color: color ?? theme.colorScheme.foreground),
          textScaler: MediaQuery.textScalerOf(context).clamp(
            maxScaleFactor: growthIn(
              constraints.maxWidth,
              longest: StyleScope.of(context).longestHeading * style.fontSize!,
            ),
          ),
        ),
      ),
    );
  }
}
