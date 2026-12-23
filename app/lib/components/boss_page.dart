import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import 'boss.dart';
import 'growing_button.dart';
import 'narrow_page.dart' show narrowPageWidth;
import 'screen_band.dart';
import 'step_progress.dart';

/// Below this window height only the face of El Patrón fits.
const _lowWindow = 640.0;

/// A page where El Patrón, on the band, says the [title], and a short column of
/// [children] that goes with it: below on a phone, beside in a wide window. For
/// what is shown before the sections of the app.
class BossPage extends StatelessWidget {
  const BossPage({
    super.key,
    this.scrollKey,
    this.progress,
    required this.temper,
    this.pose,
    required this.title,
    this.isName = false,
    this.subtitle,
    this.onBack,
    this.onSkip,
    required this.children,
  });

  /// A new one begins at the top.
  final Key? scrollKey;

  /// Null outside a path of steps.
  final Progress? progress;

  final BossTemper temper;

  /// Null for his face alone.
  final BossPose? pose;

  final String title;

  /// See [ScreenBand.isName].
  final bool isName;

  final String? subtitle;
  final VoidCallback? onBack;
  final VoidCallback? onSkip;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final wide = window.width >= wideWindow;
    final band = _band(context, wide: wide, low: window.height < _lowWindow);
    final column = SafeArea(
      top: wide,
      child: PageColumn(
        maxWidth: narrowPageWidth,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: children,
        ),
      ),
    );
    return Scaffold(
      backgroundColor: ShadTheme.of(context).colorScheme.background,
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _AsHigh(child: band)),
                Expanded(
                  child: _AsHigh(key: scrollKey, child: column),
                ),
              ],
            )
          : SingleChildScrollView(
              key: scrollKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [band, column],
              ),
            ),
    );
  }

  Widget _band(BuildContext context, {required bool wide, required bool low}) {
    final texts = context.texts;
    final shown = low ? null : pose;
    final size = switch ((low, shown)) {
      (true, _) => 96.0,
      (_, null) => wide ? 240.0 : 120.0,
      _ => wide ? 320.0 : 180.0,
    };
    return ScreenBand(
      title: title,
      isName: isName,
      subtitle: subtitle,
      maxWidth: narrowPageWidth,
      above: [
        if (onBack != null || onSkip != null)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onBack != null)
                GrowingButton(
                  label: texts.back,
                  icon: LucideIcons.arrowLeft,
                  onPressed: onBack,
                ),
              if (onSkip != null)
                GrowingButton(label: texts.skipSteps, onPressed: onSkip),
            ],
          ),
        if (progress case final progress?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: StepProgress(progress),
          ),
        Center(
          child: Boss(temper, pose: shown, size: size, onBand: true),
        ),
      ],
    );
  }
}

/// A [child] at least as high as the window, which scrolls when it is higher.
class _AsHigh extends StatelessWidget {
  const _AsHigh({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: child,
      ),
    ),
  );
}
