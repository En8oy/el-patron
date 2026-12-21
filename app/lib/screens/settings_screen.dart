import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../account/account.dart';
import '../components/account_section.dart';
import '../components/choice_picker.dart';
import '../components/screen_band.dart';
import '../components/setting_builder.dart';
import '../components/single_write.dart';
import '../data/settings_repository.dart';
import '../domain/appearance.dart';
import '../domain/language.dart';
import '../l10n/texts.dart';

/// The choices kept on this device. Each one is saved at once.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.account,
    required this.now,
    required this.onSignInAgain,
  });

  final SettingsRepository settings;
  final Account account;
  final DateTime Function() now;
  final VoidCallback onSignInAgain;

  @override
  State<SettingsScreen> createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen> with SingleWrite {
  final _account = GlobalKey<AccountSectionState>();

  /// Whether something is being saved, or the account is leaving: the person
  /// stays here meanwhile.
  bool get isWriting => isBusy || (_account.currentState?.isBusy ?? false);

  Future<void> _chooseLanguage(AppLanguage? language) => write(
    context.texts.languageNotSaved,
    () => widget.settings.setLanguage(language),
  );

  Future<void> _chooseAppearance(Appearance? appearance) => write(
    context.texts.appearanceNotSaved,
    () => widget.settings.setAppearance(appearance),
  );

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Scaffold(
      backgroundColor: ShadTheme.of(context).colorScheme.background,
      body: BandPage(
        title: texts.settings,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 24,
          children: [
            AccountSection(
              key: _account,
              account: widget.account,
              now: widget.now,
              onSignInAgain: widget.onSignInAgain,
            ),
            SettingBuilder(
              watch: widget.settings.watchLanguage,
              loading: const SizedBox.shrink(),
              builder: (context, language) => ChoicePicker<AppLanguage?>(
                label: texts.language,
                choices: [
                  Choice(null, texts.sameAsSystem),
                  for (final language in AppLanguage.values)
                    Choice(language, language.ownName),
                ],
                value: language,
                onChanged: _chooseLanguage,
              ),
            ),
            SettingBuilder(
              watch: widget.settings.watchAppearance,
              loading: const SizedBox.shrink(),
              builder: (context, appearance) => ChoicePicker<Appearance?>(
                label: texts.appearance,
                choices: [
                  Choice(null, texts.sameAsSystem),
                  for (final appearance in Appearance.values)
                    Choice(appearance, switch (appearance) {
                      Appearance.light => texts.light,
                      Appearance.dark => texts.dark,
                    }),
                ],
                value: appearance,
                onChanged: _chooseAppearance,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
