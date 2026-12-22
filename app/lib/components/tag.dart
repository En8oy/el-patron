import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme/style_details.dart';

/// A loud word that marks one thing among others, such as what is next.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final color = theme.colorScheme.primaryForeground;
    return ShadBadge(
      shape: StyleScope.of(context).tag,
      hoverBackgroundColor: theme.colorScheme.primary,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Icon(icon, size: 14, applyTextScaling: true, color: color),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.small.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
