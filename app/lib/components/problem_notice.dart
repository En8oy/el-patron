import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Says what to fix, next to where it has to be fixed. Screen readers announce
/// it when it appears.
class ProblemNotice extends StatelessWidget {
  const ProblemNotice(this.message, {super.key});

  final String message;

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
          border: Border.all(color: color, width: 2),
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
              child: Text(
                message,
                style: theme.textTheme.small.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
