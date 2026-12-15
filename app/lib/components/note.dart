import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Says something good to know about what the person just chose, when nothing
/// is wrong. Screen readers announce it when it appears.
class Note extends StatelessWidget {
  const Note(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final color = theme.colorScheme.cardForeground;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.card,
          borderRadius: theme.radius,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Icon(
              LucideIcons.info,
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
