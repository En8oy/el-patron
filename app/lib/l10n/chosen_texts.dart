import 'package:flutter/widgets.dart';

import '../data/settings_repository.dart';
import 'app_texts.dart';

/// The texts in the language of the app, for what is shown outside of it.
Future<AppTexts> chosenTexts(SettingsRepository settings) async {
  final chosen = await settings.watchLanguage().first;
  return lookupAppTexts(
    chosen == null
        ? basicLocaleListResolution(
            WidgetsBinding.instance.platformDispatcher.locales,
            AppTexts.supportedLocales,
          )
        : Locale(chosen.code),
  );
}
