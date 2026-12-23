import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import '../theme.dart';
import '../theme/style_details.dart';

/// Where the person is in a path of steps. The first one is 1.
typedef Progress = ({int step, int count});

/// A mark for each step, on the band. The one of the current step is longer,
/// and those still to come are only outlines. Screen readers read it as text.
class StepProgress extends StatelessWidget {
  const StepProgress(this.progress, {super.key});

  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final ink = ShadTheme.of(context).colorScheme.bandForeground;
    final shape = StyleScope.of(context).tag;
    return Semantics(
      container: true,
      label: context.texts.stepOf(progress.step, progress.count),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          for (var step = 1; step <= progress.count; step++)
            AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              width: step == progress.step ? 32 : 12,
              height: 12,
              decoration: ShapeDecoration(
                color: step <= progress.step ? ink : ink.withValues(alpha: 0),
                shape: shape.copyWith(side: BorderSide(color: ink, width: 2)),
              ),
            ),
        ],
      ),
    );
  }
}
