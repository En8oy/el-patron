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
    isName: true,
    children: [
      ProblemNotice(context.texts.dataNotOpened),
      // 24 from the notice, with the spacing of the page.
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: GrowingButton(
          label: context.texts.tryAgain,
          variant: ShadButtonVariant.primary,
          large: true,
          onPressed: onTryAgain,
        ),
      ),
    ],
  );
}
