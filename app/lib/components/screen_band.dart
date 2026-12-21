import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import '../theme.dart';
import 'growing_button.dart';
import 'section_notices.dart';
import 'text_growth.dart';

/// The widest the content of a screen gets.
const maxContentWidth = 1100.0;

/// From this window width on, screens use their wide layout.
const wideWindow = 900.0;

/// The width of "Biblioteca" as a title, and a little more for the space that the
/// page adds between letters, which does not grow with the text.
const _longestWord = 222.0;

/// The loud strip with the title at the top of a screen.
///
/// Its color spans the window; its text lines up with content of [maxWidth].
class ScreenBand extends StatelessWidget {
  const ScreenBand({
    super.key,
    required this.title,
    this.status,
    this.subtitle,
    this.actions = const [],
    this.onBack,
    this.maxWidth = maxContentWidth,
  });

  final String title;

  /// The state of things now, in bold above the [subtitle]. With it, the
  /// [actions] sit beside these two instead of beside the title.
  final String? status;

  final String? subtitle;
  final List<BandAction> actions;

  /// Shows a back button. Leave it out when the screen has another way back.
  final VoidCallback? onBack;

  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final ink = theme.colorScheme.bandForeground;
    final heading = Semantics(
      header: true,
      child: LayoutBuilder(
        builder: (context, constraints) => Text(
          title,
          style: theme.textTheme.h1.copyWith(color: ink),
          textScaler: MediaQuery.textScalerOf(context).clamp(
            maxScaleFactor: growthIn(
              constraints.maxWidth,
              longest: _longestWord,
              limit: 1.4,
            ),
          ),
        ),
      ),
    );
    final lead = theme.textTheme.lead.copyWith(color: ink);
    final about = status == null && subtitle == null
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (status != null)
                Text(
                  status!,
                  style: theme.textTheme.h4.copyWith(
                    color: ink,
                    fontSize: lead.fontSize,
                  ),
                ),
              if (subtitle != null) Text(subtitle!, style: lead),
            ],
          );
    final buttons = [
      for (final action in actions)
        GrowingButton(
          label: action.label,
          icon: action.icon,
          color: ink,
          onPressed: action.onPressed,
        ),
    ];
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
                  label: context.texts.back,
                  icon: LucideIcons.arrowLeft,
                  color: ink,
                  onPressed: onBack!,
                ),
              if (status == null) ...[
                _beside(heading, buttons),
                ?about,
              ] else ...[
                heading,
                _beside(about!, buttons),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The [buttons] at the end of the line of [child], or below it when they do
/// not fit.
Widget _beside(Widget child, List<Widget> buttons) => Wrap(
  alignment: WrapAlignment.spaceBetween,
  crossAxisAlignment: WrapCrossAlignment.center,
  spacing: 24,
  runSpacing: 14,
  children: [
    child,
    if (buttons.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: buttons),
  ],
);

typedef BandAction = ({String label, IconData icon, VoidCallback onPressed});

/// The body of a page: the band, and the [child] scrolling with it.
class BandPage extends StatelessWidget {
  const BandPage({
    super.key,
    required this.title,
    this.status,
    this.subtitle,
    this.actions = const [],
    this.onBack,
    this.overhang = 0,
    required this.child,
  });

  final String title;

  /// See [ScreenBand.status].
  final String? status;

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
          status: status,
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
            child: withNotices([
              for (final notice in SectionNotices.of(context))
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: overhang),
                  child: notice,
                ),
            ], child),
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
