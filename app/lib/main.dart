import 'dart:io';

import 'package:flutter/widgets.dart';

import 'account/account.dart';
import 'account/create_account.dart';
import 'alerts/alert_app.dart';
import 'alerts/linux_alerts.dart';
import 'app.dart';
import 'data/database.dart';
import 'data/settings_repository.dart';
import 'device/linux_background.dart';
import 'device/linux_desktop.dart';
import 'device/supervision_device.dart';
import 'device/system_device.dart';
import 'theme.dart';

Future<void> main(List<String> arguments) async {
  if (Platform.isLinux && arguments.contains(alertArgument)) {
    return runAlertProcess(stdin, end: exit);
  }
  registerFontLicenses();
  final database = AppDatabase();
  final account = await createAccount(database);
  final device = SystemDevice();
  runApp(
    DeviceScope(
      device: device,
      child: ElPatronApp(
        database: database,
        account: account,
        alerts: Platform.isLinux
            ? _linuxAlerts(database, account, device)
            : null,
      ),
    ),
  );
}

LinuxAlerts _linuxAlerts(
  AppDatabase database,
  Account account,
  SupervisionDevice device,
) {
  final desktop = LinuxDesktop();
  LinuxBackground(desktop, SettingsRepository(database), account.state).start();
  return LinuxAlerts(
    desktop,
    launch: alertLauncher(Platform.resolvedExecutable),
    ring: () => device.play(Cue.insists),
  );
}
