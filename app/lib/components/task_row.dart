import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../domain/task.dart';
import '../l10n/texts.dart';
import '../theme.dart';
import 'surface.dart';
import 'supervision_text.dart';

extension GoalText on Goal {
  String textIn(AppTexts t) => switch (this) {
    Minutes(:final value) => t.goalMinutes(value),
    Repetitions(:final value) => t.goalRepetitions(value),
  };
}

extension AimText on Task {
  /// What it asks for each time: its parts and time when it is supervised, its
  /// goal otherwise, or null without one.
  String? aimIn(AppTexts t) => supervision?.summaryIn(t) ?? goal?.textIn(t);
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
    this.time,
    this.isBlock = false,
    this.icon = LucideIcons.chevronRight,
    this.selected = false,
    required this.onPressed,
  });

  static const overhang = 10.0;

  final String name;
  final String detail;

  /// When it starts, in a column before the name. Empty keeps the column. It
  /// is left out when there is little room, so the [detail] has to say it too.
  final String? time;

  /// Shows the name as the title of a block card.
  final bool isBlock;

  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final colors = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final time = MediaQuery.widthOf(context) >= scaler.scale(300)
        ? this.time
        : null;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: ControlFill(
            color: selected ? colors.card : null,
            builder: (context, clear) => ShadButton.ghost(
              // Zero lets the row grow with its text.
              height: 0,
              padding: const EdgeInsets.symmetric(
                horizontal: overhang,
                vertical: 8,
              ),
              gap: 12,
              backgroundColor: clear ?? (selected ? colors.card : null),
              hoverBackgroundColor: clear,
              onPressed: onPressed,
              leading: time == null
                  ? null
                  : ExcludeSemantics(
                      child: SizedBox(
                        width: scaler.scale(54),
                        child: Text(
                          time,
                          textAlign: TextAlign.start,
                          style: theme.textTheme.h4.copyWith(
                            color: colors.foreground,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
              trailing: Icon(
                selected ? LucideIcons.check : icon,
                size: 20,
                applyTextScaling: true,
                color: colors.primaryText,
              ),
              child: Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      textAlign: TextAlign.start,
                      style:
                          (isBlock ? theme.textTheme.h3 : theme.textTheme.large)
                              .copyWith(color: colors.foreground),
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
      ),
    );
  }
}
