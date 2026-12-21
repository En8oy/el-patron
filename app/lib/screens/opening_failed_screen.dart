import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/growing_button.dart';
import '../components/narrow_page.dart';
import '../components/problem_notice.dart';
import '../config.dart';
import '../l10n/texts.dart';

/// What the app shows when it cannot find whose the data of this device is.
class OpeningFailedScreen extends StatelessWidget {
  const OpeningFailedScreen({super.key, required this.onTryAgain});

  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) => NarrowPage(
    title: appName,
    children: [
      ProblemNotice(context.texts.dataNotOpened),
      const SizedBox(height: 8),
      GrowingButton(
        label: context.texts.tryAgain,
        variant: ShadButtonVariant.primary,
        large: true,
        onPressed: onTryAgain,
      ),
    ],
  );
}
