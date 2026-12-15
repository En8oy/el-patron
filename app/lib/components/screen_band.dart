import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../theme.dart';
import 'growing_button.dart';

/// The widest the content of a screen gets.
const maxContentWidth = 1100.0;

/// From this window width on, screens use their wide layout.
const wideWindow = 900.0;

/// The loud strip with the title at the top of a screen.
///
/// Its color spans the window; its text lines up with content of [maxWidth].
class ScreenBand extends StatelessWidget {
  const ScreenBand({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.onBack,
    this.maxWidth = maxContentWidth,
  });

  final String title;
  final String? subtitle;
  final List<BandAction> actions;

  /// Shows a back button. Leave it out when the screen has another way back.
  final VoidCallback? onBack;

  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final ink = theme.colorScheme.bandForeground;
    return ColoredBox(
      color: theme.colorScheme.band,
      child: SafeArea(
        bottom: false,
        child: PageColumn(
          maxWidth: maxWidth,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (onBack != null)
                GrowingButton(
                  label: 'Back',
                  icon: LucideIcons.arrowLeft,
                  color: ink,
                  onPressed: onBack!,
                ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 24,
                runSpacing: 14,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: theme.textTheme.h1.copyWith(color: ink),
                      // Already large: growing more would break its words.
                      textScaler: MediaQuery.textScalerOf(context)
                          .clamp(maxScaleFactor: 1.4),
                    ),
                  ),
                  if (actions.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final action in actions)
                          GrowingButton(
                            label: action.label,
                            icon: action.icon,
                            color: ink,
                            onPressed: action.onPressed,
                          ),
                      ],
                    ),
                ],
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: theme.textTheme.lead.copyWith(color: ink),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef BandAction = ({String label, IconData icon, VoidCallback onPressed});

/// The body of a page: the band, and the [child] scrolling with it.
class BandPage extends StatelessWidget {
  const BandPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.onBack,
    this.overhang = 0,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final List<BandAction> actions;
  final VoidCallback? onBack;

  /// How far the [child] reaches beyond the band's text on each side.
  final double overhang;

  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenBand(
          title: title,
          subtitle: subtitle,
          actions: actions,
          onBack: onBack,
        ),
        SafeArea(
          top: false,
          child: PageColumn(
            maxWidth: maxContentWidth + 2 * overhang,
            padding: EdgeInsets.symmetric(
              horizontal: 24 - overhang,
              vertical: 24,
            ),
            child: child,
          ),
        ),
      ],
    ),
  );
}

/// Centers [child] and keeps it from growing wider than [maxWidth], not
/// counting the [padding].
class PageColumn extends StatelessWidget {
  const PageColumn({
    super.key,
    this.maxWidth = maxContentWidth,
    this.padding = const EdgeInsets.symmetric(horizontal: 24),
    required this.child,
  });

  final double maxWidth;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final room = constraints.maxWidth - padding.horizontal;
      final side = math.max(0.0, (room - maxWidth) / 2);
      return Padding(
        padding: padding + EdgeInsets.symmetric(horizontal: side),
        child: child,
      );
    },
  );
}
