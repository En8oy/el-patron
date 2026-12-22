import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'boss.dart';
import 'growing_button.dart';
import 'heading.dart';

/// What a screen shows while it has nothing: why, and what to do about it.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.temper,
    required this.title,
    required this.message,
    required this.action,
    this.actionIcon = LucideIcons.plus,
    required this.onAction,
    this.more,
  });

  /// How El Patrón takes it. Without it he is not there.
  final BossTemper? temper;

  final String title;
  final String message;

  /// The label of the button that creates the first thing.
  final String action;
  final IconData actionIcon;
  final VoidCallback onAction;

  /// Another button, beside the first.
  final Widget? more;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (temper case final temper?) ...[
        Boss(temper, pose: BossPose.hips, size: 168),
        const SizedBox(height: 16),
      ],
      Heading(title),
      const SizedBox(height: 12),
      Text(message, style: ShadTheme.of(context).textTheme.p),
      const SizedBox(height: 24),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          GrowingButton(
            label: action,
            icon: actionIcon,
            variant: ShadButtonVariant.primary,
            large: true,
            onPressed: onAction,
          ),
          ?more,
        ],
      ),
    ],
  );
}
