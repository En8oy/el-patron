import 'dart:async';

import 'package:flutter/foundation.dart';

import '../account/account.dart';
import '../data/settings_repository.dart';
import '../l10n/chosen_texts.dart';
import 'linux_desktop.dart';

/// Lets the app go on with its window closed while it has alerts to give, and
/// tells the person the first time.
class LinuxBackground {
  LinuxBackground(this._desktop, this._settings, this._account);

  final LinuxDesktop _desktop;
  final SettingsRepository _settings;
  final ValueListenable<AccountState> _account;

  /// False until it is read: closing quits then.
  var _alertsOn = false;

  /// Goes on until the app ends.
  void start() {
    _settings.watchAlertsOn().listen((on) {
      _alertsOn = on;
      _choose();
    }, onError: (Object _) {});
    _account.addListener(_choose);
    _desktop.hidden.listen((_) => unawaited(_tellOnce()));
  }

  /// Signed out there are no alerts, nor Settings to quit from.
  void _choose() => unawaited(
    _desktop.hideOnClose(_alertsOn && _account.value is! SignedOut),
  );

  Future<void> _tellOnce() async {
    try {
      if (await _settings.closingTold()) return;
      final texts = await chosenTexts(_settings);
      final notice = await _desktop.notify(
        title: texts.stillHere,
        text: texts.stillHereDetail,
        openLabel: texts.openTheApp,
      );
      if (notice != null) await _settings.setClosingTold();
    } catch (_) {
      // It is told the next time.
    }
  }
}
