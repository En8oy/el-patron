import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../config.dart';
import '../theme/style_details.dart';
import 'boss_face.dart';
import 'boss_painter.dart';

export 'boss_face.dart' show BossPose, BossTemper;

/// El Patrón himself, in the style and colors of the app.
///
/// His brow, his lid and his pupil move when his [temper] changes. He is only a
/// drawing: what he means is always written beside him.
class Boss extends StatelessWidget {
  const Boss(
    this.temper, {
    super.key,
    this.pose,
    required this.size,
    this.onBand = false,
  });

  final BossTemper temper;

  /// Null for the face alone.
  final BossPose? pose;

  /// The width and the height.
  final double size;

  /// Whether he stands on the band, in its colors.
  final bool onBand;

  @override
  Widget build(BuildContext context) => _Drawing(
    temper: temper,
    pose: pose,
    size: Size.square(size),
    box: pose == null ? bossFaceBox : bossBodyBox,
    onBand: onBand,
  );
}

class _Drawing extends StatelessWidget {
  const _Drawing({
    required this.temper,
    this.pose,
    required this.size,
    required this.box,
    this.onBand = false,
  });

  final BossTemper temper;
  final BossPose? pose;
  final Size size;
  final Rect box;
  final bool onBand;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final details = StyleScope.of(context);
    final colors = BossColors.of(theme, details.boss, onBand: onBand);
    return RepaintBoundary(
      child: TweenAnimationBuilder<BossFace>(
        tween: _FaceTween(BossFace.of(temper)),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 320),
        // The brow falls a little too far, and comes back.
        curve: Curves.easeOutBack,
        builder: (context, face, _) => CustomPaint(
          size: size,
          painter: BossPainter(
            face: face,
            drawing: details.boss,
            colors: colors,
            pose: pose,
            snores: temper == BossTemper.asleep,
            glows: details.glowsIn(theme.brightness),
            box: box,
          ),
        ),
      ),
    );
  }
}

class _FaceTween extends Tween<BossFace> {
  _FaceTween(BossFace end) : super(end: end);

  @override
  BossFace lerp(double t) => BossFace.lerp(begin!, end!, t);
}

/// The name of the app for the band, where the Ó is El Patrón.
///
/// Screen readers read the name. It gets smaller where it does not fit.
class BossName extends StatelessWidget {
  const BossName({super.key, required this.style});

  /// Of the letters.
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final details = StyleScope.of(context);
    final [before, after] = appName.toUpperCase().split('Ó');
    // As high as the letters, and a little more, like every round letter.
    final height = style.fontSize! * details.capHeight * 1.04;
    return Semantics(
      label: appName,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: before),
              WidgetSpan(
                alignment: PlaceholderAlignment.aboveBaseline,
                baseline: TextBaseline.alphabetic,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: height * .05),
                  child: _Drawing(
                    temper: BossTemper.watching,
                    size: Size(
                      height * bossLetterBox.width / bossLetterBox.height,
                      height,
                    ),
                    box: bossLetterBox,
                    onBand: true,
                  ),
                ),
              ),
              TextSpan(text: after),
            ],
          ),
          style: style,
          maxLines: 1,
          softWrap: false,
          textScaler: TextScaler.noScaling,
        ),
      ),
    );
  }
}
