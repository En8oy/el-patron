import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme/style_details.dart';

/// Says what to fix, next to where it has to be fixed. Screen readers announce
/// it when it appears.
class ProblemNotice extends StatelessWidget {
  const ProblemNotice(this.message, {super.key, this.actions = const []});

  final String message;

  /// Buttons below the [message], to fix it.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final color = theme.colorScheme.destructive;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(
            color: color,
            width: StyleScope.of(context).outline,
          ),
          borderRadius: theme.radius,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Icon(
              LucideIcons.triangleAlert,
              size: 20,
              applyTextScaling: true,
              color: color,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Text(
                    message,
                    style: theme.textTheme.small.copyWith(color: color),
                  ),
                  if (actions.isNotEmpty)
                    Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
