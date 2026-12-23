import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import '../theme.dart';
import '../theme/oklch.dart';
import '../theme/style_details.dart';
import 'boss.dart';
import 'growing_button.dart';
import 'section_notices.dart';
import 'text_growth.dart';

/// The widest the content of a screen gets.
const maxContentWidth = 1100.0;

/// From this window width on, screens use their wide layout.
const wideWindow = 900.0;

/// The loud strip with the title at the top of a screen.
///
/// Its color spans the window; its text lines up with content of [maxWidth].
/// What hangs from its edge takes no room and is painted over by what comes
/// after it, so a page that scrolls apart from it needs a [BandAbove].
class ScreenBand extends StatelessWidget {
  const ScreenBand({
    super.key,
    required this.title,
    this.isName = false,
    this.status,
    this.subtitle,
    this.actions = const [],
    this.onBack,
    this.top,
    this.picture,
    this.maxWidth = maxContentWidth,
  });

  final String title;

  /// Whether the title is the name of the app, which is drawn as its logo.
  final bool isName;

  /// The state of things now, in bold above the [subtitle]. With it, the
  /// [actions] sit beside these two instead of beside the title.
  final String? status;

  final String? subtitle;
  final List<BandAction> actions;

  /// Shows a back button. Leave it out when the screen has another way back.
  final VoidCallback? onBack;

  /// Stays at the top of a band made higher than what it has, while the rest is
  /// in the middle.
  final Widget? top;

  /// Goes above the title.
  final Widget? picture;

  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final details = StyleScope.of(context);
    final band = theme.colorScheme.band;
    final ink = theme.colorScheme.bandForeground;
    final glows = details.glowsIn(theme.brightness);
    final titleStyle = theme.textTheme.h1.copyWith(
      color: ink,
      shadows: glows
          ? [Shadow(color: ink.withValues(alpha: .55), blurRadius: 18)]
          : null,
    );
    final heading = Semantics(
      header: true,
      child: isName
          ? BossName(style: titleStyle.copyWith(fontSize: details.h1 + 8))
          : LayoutBuilder(
              builder: (context, constraints) => Text(
                title,
                style: titleStyle,
                textScaler: MediaQuery.textScalerOf(context).clamp(
                  maxScaleFactor: growthIn(
                    constraints.maxWidth,
                    longest: details.longestTitle,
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
          onPressed: action.onPressed,
        ),
    ];
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (onBack != null)
          GrowingButton(
            label: context.texts.back,
            icon: LucideIcons.arrowLeft,
            onPressed: onBack!,
          ),
        ?picture,
        if (status == null) ...[
          _beside(heading, buttons),
          ?about,
        ] else ...[
          heading,
          _beside(about!, buttons),
        ],
      ],
    );
    return StatusBarIcons(
      over: band,
      child: CustomPaint(
        foregroundPainter: switch (details.bandEdge) {
          BandEdge.squares => _SquaresPainter(band),
          BandEdge.glow when glows => _LinePainter(ink, width: 2, glows: true),
          BandEdge.line => _LinePainter(theme.colorScheme.bandLine, width: 1),
          BandEdge.glow || BandEdge.none => null,
        },
        child: ColoredBox(
          color: band,
          child: SafeArea(
            bottom: false,
            child: ShadTheme(
              data: onBand(theme, details),
              child: PageColumn(
                maxWidth: maxWidth,
                padding: EdgeInsets.fromLTRB(
                  24,
                  28 + details.bandExtraPadding,
                  24,
                  22 + details.bandExtraPadding,
                ),
                child: top == null ? content : _below(top!, content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The [content] of a band, in the middle of what [top] leaves.
Widget _below(Widget top, Widget content) => Column(
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    top,
    Padding(padding: const EdgeInsets.only(top: 12), child: content),
    const SizedBox.shrink(),
  ],
);

/// Gives the status bar icons that read [over] a color, where [child] is behind
/// it. The innermost one there wins.
class StatusBarIcons extends StatelessWidget {
  const StatusBarIcons({super.key, required this.over, required this.child});

  final Color over;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final icons = contrast(_black, over) >= contrast(_white, over)
        ? Brightness.dark
        : Brightness.light;
    return AnnotatedRegion(
      // Only the status bar.
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: icons,
        // The same for iOS, which asks for the brightness of the bar.
        statusBarBrightness: icons == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: child,
    );
  }
}

const _black = Color(0xFF000000);
const _white = Color(0xFFFFFFFF);

/// A row of squares that hangs from the band, painted below it.
class _SquaresPainter extends CustomPainter {
  const _SquaresPainter(this.color);

  static const _side = 8.0;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += 2 * _side) {
      canvas.drawRect(
        Rect.fromLTRB(
          x,
          // Over the band too, whose edge can fall between two pixels: the
          // ground would show through in a thin line.
          size.height - 1,
          math.min(x + _side, size.width),
          size.height + _side,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SquaresPainter old) => color != old.color;
}

/// A line along the lower edge of the band, and its glow below.
class _LinePainter extends CustomPainter {
  const _LinePainter(this.color, {required this.width, this.glows = false});

  final Color color;
  final double width;
  final bool glows;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    // On whole pixels: a thin line between two of them would hardly be seen.
    final bottom = size.height.ceilToDouble();
    if (glows) {
      const blur = 24.0;
      canvas
        ..save()
        // Not over the bar beside the band, nor over the band.
        ..clipRect(Rect.fromLTRB(0, bottom, size.width, bottom + 2 * blur))
        ..drawRect(
          // Wider, so that it does not fade towards the sides.
          EdgeInsets.symmetric(horizontal: 2 * blur).inflateRect(box),
          BoxShadow(
            color: color.withValues(alpha: .35),
            blurRadius: blur,
          ).toPaint(),
        )
        ..restore();
    }
    canvas.drawRect(
      Rect.fromLTRB(0, bottom - width, size.width, bottom),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      color != old.color || width != old.width || glows != old.glows;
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

/// A [band] that stays above a [child] that scrolls apart from it. What hangs
/// from the band is painted over the child.
class BandAbove extends StatelessWidget {
  const BandAbove({super.key, required this.band, required this.child});

  /// Null when there is no room for it.
  final Widget? band;

  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    // From the bottom up, since the last one is painted over the others.
    verticalDirection: VerticalDirection.up,
    children: [
      Expanded(child: child),
      ?band,
    ],
  );
}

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
