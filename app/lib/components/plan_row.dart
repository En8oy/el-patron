import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import 'growing_button.dart';
import 'heading.dart';
import 'tag.dart';

/// Where a task stands in the day.
enum PlanState { passed, next, later }

/// A task in the plan of a day: the time of the alert that matters now, and
/// whether it is the next one or has passed.
class PlanRow extends StatelessWidget {
  const PlanRow({
    super.key,
    required this.time,
    required this.name,
    required this.detail,
    required this.state,
    this.onStart,
  });

  final String time;
  final String name;

  /// Left out when empty.
  final String detail;

  final PlanState state;

  /// Shows a button to start the task.
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final about = _about(context);
    if (onStart == null) return about;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        about,
        // Out of what is merged, to be a button of its own.
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GrowingButton(
            label: context.texts.start,
            spokenLabel: context.texts.startTask(name),
            icon: LucideIcons.play,
            onPressed: onStart!,
          ),
        ),
      ],
    );
  }

  Widget _about(BuildContext context) {
    final theme = ShadTheme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final ink = _inkOf(theme, state);
    final when = Text(
      time,
      style: theme.textTheme.h4.copyWith(
        color: ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final mark = _markOf(context, state);
    return MergeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // With little room, everything goes below each other.
          final beside = constraints.maxWidth >= scaler.scale(260);
          final what = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!beside) when,
              Text(name, style: theme.textTheme.large.copyWith(color: ink)),
              if (detail.isNotEmpty) Text(detail, style: theme.textTheme.muted),
              if (!beside && mark != null)
                Padding(padding: const EdgeInsets.only(top: 5), child: mark),
            ],
          );
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: beside
                  ? Row(
                      spacing: 12,
                      children: [
                        SizedBox(width: scaler.scale(54), child: when),
                        Expanded(child: what),
                        ?mark,
                      ],
                    )
                  : what,
            ),
          );
        },
      ),
    );
  }
}

/// A time block in the plan of a day, with its tasks inside.
class PlanBlock extends StatelessWidget {
  const PlanBlock({
    super.key,
    required this.name,
    required this.hours,
    required this.state,
    required this.children,
  });

  /// How far it reaches beyond its rows on each side.
  static const overhang = 10.0;

  final String name;
  final String hours;
  final PlanState state;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final ink = _inkOf(theme, state);
    return Container(
      padding: const EdgeInsets.fromLTRB(overhang, 14, overhang, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.card,
        borderRadius: theme.radius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 5,
              children: [
                Heading(name, small: true, color: ink),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 5,
                  children: [
                    Text(
                      hours,
                      style: theme.textTheme.small.copyWith(color: ink),
                    ),
                    ?_markOf(context, state),
                  ],
                ),
              ],
            ),
          ),
          if (children.isEmpty) const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }
}

Color _inkOf(ShadThemeData theme, PlanState state) => state == PlanState.passed
    ? theme.colorScheme.mutedForeground
    : theme.colorScheme.foreground;

Widget? _markOf(BuildContext context, PlanState state) => switch (state) {
  PlanState.passed => Text(
    context.texts.alertPassed,
    style: ShadTheme.of(context).textTheme.muted,
  ),
  PlanState.next => Tag(context.texts.alertNext, icon: LucideIcons.bellRing),
  PlanState.later => null,
};
