import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../account/account.dart';
import '../alerts/alert_options.dart';
import '../components/account_section.dart';
import '../components/alerts_section.dart';
import '../components/choice_picker.dart';
import '../components/screen_band.dart';
import '../components/setting_builder.dart';
import '../components/single_write.dart';
import '../data/settings_repository.dart';
import '../domain/appearance.dart';
import '../domain/language.dart';
import '../domain/look.dart';
import '../l10n/texts.dart';
import '../theme/palette.dart';

/// The choices kept on this device. Each one is saved at once.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.account,
    required this.now,
    required this.onSignInAgain,
    this.alerts,
  });

  final SettingsRepository settings;
  final Account account;
  final DateTime Function() now;
  final VoidCallback onSignInAgain;

  /// What this system offers about alerts; null where there are none.
  final AlertOptions? alerts;

  @override
  State<SettingsScreen> createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen> with SingleWrite {
  final _account = GlobalKey<AccountSectionState>();

  /// Keeps the section, and a trial that is coming, when a notice appears.
  final _alerts = GlobalKey<AlertsSectionState>();

  /// Whether something is being saved, or the account is leaving: the person
  /// stays here meanwhile.
  bool get isWriting =>
      isBusy ||
      (_account.currentState?.isBusy ?? false) ||
      (_alerts.currentState?.isBusy ?? false);

  Future<void> _chooseLanguage(AppLanguage? language) => write(
    context.texts.languageNotSaved,
    () => widget.settings.setLanguage(language),
  );

  Future<void> _chooseAppearance(Appearance? appearance) => write(
    context.texts.appearanceNotSaved,
    () => widget.settings.setAppearance(appearance),
  );

  Future<void> _chooseStyle(PatronStyle style) =>
      write(context.texts.styleNotSaved, () => widget.settings.setStyle(style));

  /// Offers the original color of the style, and each color with its spot.
  Widget _colorPicker(
    AppTexts texts, {
    required Key key,
    required String label,
    required PatronColor? value,
    required Future<void> Function(PatronColor? color) save,
  }) => ChoicePicker<PatronColor?>(
    key: key,
    label: label,
    choices: [
      Choice(null, texts.originalColor),
      for (final color in PatronColor.values)
        Choice(color, switch (color) {
          PatronColor.red => texts.colorRed,
          PatronColor.orange => texts.colorOrange,
          PatronColor.yellow => texts.colorYellow,
          PatronColor.green => texts.colorGreen,
          PatronColor.turquoise => texts.colorTurquoise,
          PatronColor.blue => texts.colorBlue,
          PatronColor.purple => texts.colorPurple,
          PatronColor.pink => texts.colorPink,
          PatronColor.gray => texts.colorGray,
        }, spot: swatchOf(color)),
    ],
    value: value,
    onChanged: (color) => write(texts.colorNotSaved, () => save(color)),
  );

  Widget _lookPickers(BuildContext context, Look look) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 24,
      children: [
        ChoicePicker<PatronStyle>(
          label: texts.style,
          choices: [
            for (final style in PatronStyle.values)
              Choice(style, switch (style) {
                PatronStyle.comic => texts.styleComic,
                PatronStyle.pixel => texts.stylePixel,
                PatronStyle.neon => texts.styleNeon,
                PatronStyle.elegant => texts.styleElegant,
              }),
          ],
          value: look.style,
          onChanged: _chooseStyle,
        ),
        _colorPicker(
          texts,
          key: const ValueKey('main color'),
          label: texts.mainColor,
          value: look.main,
          save: widget.settings.setMainColor,
        ),
        _colorPicker(
          texts,
          key: const ValueKey('button color'),
          label: texts.buttonColor,
          value: look.accent,
          save: widget.settings.setAccentColor,
        ),
      ],
    );
  }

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
              watch: widget.settings.watchLook,
              loading: const SizedBox.shrink(),
              // Null when it cannot be read.
              builder: (context, look) =>
                  _lookPickers(context, look ?? const Look()),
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
            if (widget.alerts case final alerts?)
              AlertsSection(
                key: _alerts,
                settings: widget.settings,
                options: alerts,
                now: widget.now,
              ),
          ],
        ),
      ),
    );
  }
}
