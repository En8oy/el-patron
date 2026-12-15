import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/task.dart';

extension GoalText on Goal {
  String get text => switch (this) {
    Minutes(value: 1) => '1 minute',
    Minutes(:final value) => '$value minutes',
    Repetitions(value: 1) => '1 repetition',
    Repetitions(:final value) => '$value repetitions',
  };
}

/// A task in a list. The whole row is a button.
///
/// It reaches 10 further than its name on each side, so the list around it
/// needs a side padding of 14 for the names to line up at 24.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.name,
    required this.detail,
    this.icon = LucideIcons.chevronRight,
    this.selected = false,
    required this.onPressed,
  });

  static const overhang = 10.0;

  final String name;
  final String detail;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final colors = theme.colorScheme;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: ShadButton.ghost(
            // Zero lets the row grow with its text.
            height: 0,
            padding: const EdgeInsets.symmetric(
              horizontal: overhang,
              vertical: 8,
            ),
            gap: 12,
            backgroundColor: selected ? colors.card : null,
            onPressed: onPressed,
            trailing: Icon(
              selected ? LucideIcons.check : icon,
              size: 20,
              applyTextScaling: true,
              color: colors.primary,
            ),
            child: Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    textAlign: TextAlign.start,
                    style: theme.textTheme.large.copyWith(
                      color: colors.foreground,
                    ),
                  ),
                  Text(
                    detail,
                    textAlign: TextAlign.start,
                    style: theme.textTheme.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
