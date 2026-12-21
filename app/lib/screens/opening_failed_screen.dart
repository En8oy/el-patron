import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/growing_button.dart';
import '../components/problem_notice.dart';
import '../components/screen_band.dart';
import '../l10n/texts.dart';

/// What the app shows when it cannot find whose the data of this device is.
class OpeningFailedScreen extends StatelessWidget {
  const OpeningFailedScreen({super.key, required this.onTryAgain});

  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: BandPage(
      title: 'El Patrón',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 24,
        children: [
          ProblemNotice(context.texts.dataNotOpened),
          GrowingButton(
            label: context.texts.tryAgain,
            variant: ShadButtonVariant.primary,
            large: true,
            onPressed: onTryAgain,
          ),
        ],
      ),
    ),
  );
}
