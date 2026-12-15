import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/choice_picker.dart';
import '../components/language_builder.dart';
import '../components/screen_band.dart';
import '../components/single_write.dart';
import '../data/settings_repository.dart';
import '../domain/language.dart';
import '../l10n/texts.dart';

/// The choices kept on this device. Each one is saved at once.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.settings});

  final SettingsRepository settings;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleWrite {
  Future<void> _choose(AppLanguage? language) => write(
    context.texts.languageNotSaved,
    () => widget.settings.setLanguage(language),
  );

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return PopScope(
      // A write that fails has to be able to say so.
      canPop: !isBusy,
      child: Scaffold(
        backgroundColor: ShadTheme.of(context).colorScheme.background,
        body: BandPage(
          title: texts.settings,
          // Unlike pop, it obeys the PopScope.
          onBack: () => Navigator.maybePop(context),
          child: LanguageBuilder(
            settings: widget.settings,
            loading: const SizedBox.shrink(),
            builder: (context, language) => ChoicePicker<AppLanguage?>(
              label: texts.language,
              choices: [
                Choice(null, texts.sameAsSystem),
                for (final language in AppLanguage.values)
                  Choice(language, language.ownName),
              ],
              value: language,
              onChanged: _choose,
            ),
          ),
        ),
      ),
    );
  }
}
