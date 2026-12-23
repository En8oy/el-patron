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
class BossPage extends StatefulWidget {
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
    this.footer,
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

  /// Stays at the bottom while the rest scrolls.
  final Widget? footer;

  /// Without any, the band takes their place on a phone, and the [subtitle] does
  /// in a wide window.
  final List<Widget> children;

  @override
  State<BossPage> createState() => _BossPageState();
}

class _BossPageState extends State<BossPage> {
  /// Takes the children from one layout to the other as they are when the
  /// window changes, as when a phone is turned.
  final _content = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final wide = window.width >= wideWindow;
    final theme = ShadTheme.of(context);
    final band = _band(context, wide: wide, low: window.height < _lowWindow);
    final column = SafeArea(
      top: wide,
      bottom: widget.footer == null,
      child: PageColumn(
        maxWidth: narrowPageWidth,
        padding: const EdgeInsets.all(24),
        child: Column(
          key: _content,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            if (_saysBeside(wide))
              Text(
                widget.subtitle!,
                style: theme.textTheme.h3.copyWith(
                  color: theme.colorScheme.foreground,
                ),
              ),
            ...widget.children,
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: widget.children.isEmpty && !wide
          ? _aboveFooter(_AsHigh(key: widget.scrollKey, child: band))
          : wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _AsHigh(child: band)),
                Expanded(
                  child: _aboveFooter(
                    _AsHigh(key: widget.scrollKey, child: column),
                  ),
                ),
              ],
            )
          : _aboveFooter(
              SingleChildScrollView(
                key: widget.scrollKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [band, column],
                ),
              ),
            ),
    );
  }

  /// Whether the subtitle takes the place of the children, beside the band.
  bool _saysBeside(bool wide) =>
      wide && widget.children.isEmpty && widget.subtitle != null;

  Widget _aboveFooter(Widget child) => widget.footer == null
      ? child
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          // What hangs from the band is painted over the footer.
          verticalDirection: VerticalDirection.up,
          children: [
            SafeArea(
              top: false,
              child: PageColumn(
                maxWidth: narrowPageWidth,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: widget.footer!,
              ),
            ),
            Expanded(child: child),
          ],
        );

  Widget _band(BuildContext context, {required bool wide, required bool low}) {
    final texts = context.texts;
    final shown = low ? null : widget.pose;
    final size = switch ((low, shown)) {
      (true, _) => 96.0,
      (_, null) => wide ? 240.0 : 120.0,
      _ when wide => 320.0,
      _ => widget.children.isEmpty ? 240.0 : 180.0,
    };
    return ScreenBand(
      title: widget.title,
      isName: widget.isName,
      subtitle: _saysBeside(wide) ? null : widget.subtitle,
      maxWidth: narrowPageWidth,
      top:
          widget.onBack == null &&
              widget.onSkip == null &&
              widget.progress == null
          ? null
          : Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                if (widget.onBack != null)
                  GrowingButton(
                    label: texts.back,
                    icon: LucideIcons.arrowLeft,
                    onPressed: widget.onBack,
                  ),
                if (widget.progress case final progress?)
                  StepProgress(progress),
                if (widget.onSkip != null)
                  GrowingButton(
                    label: texts.skipSteps,
                    onPressed: widget.onSkip,
                  ),
              ],
            ),
      picture: Center(
        child: Boss(widget.temper, pose: shown, size: size, onBand: true),
      ),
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
