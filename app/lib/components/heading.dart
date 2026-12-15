import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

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
      child: Text(
        text,
        style: style.copyWith(color: color ?? theme.colorScheme.foreground),
        // Already large: growing more would break its words.
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.7),
      ),
    );
  }
}
