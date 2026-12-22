import 'dart:io';

import 'package:flutter/widgets.dart';

import 'account/account.dart';
import 'account/create_account.dart';
import 'alerts/alert_app.dart';
import 'alerts/alert_options.dart';
import 'alerts/android_alerts.dart';
import 'alerts/linux_alerts.dart';
import 'app.dart';
import 'data/database.dart';
import 'data/settings_repository.dart';
import 'device/autostart.dart';
import 'device/linux_background.dart';
import 'device/linux_desktop.dart';
import 'device/supervision_device.dart';
import 'device/system_device.dart';
import 'theme.dart';

/// Where AlertActivity.kt starts.
@pragma('vm:entry-point')
Future<void> alertMain() => runAndroidAlert();

Future<void> main(List<String> arguments) async {
  if (Platform.isLinux && arguments.contains(alertArgument)) {
    return runAlertProcess(stdin, end: exit);
  }
  registerFontLicenses();
  final database = AppDatabase();
  final account = await createAccount(database);
  final device = SystemDevice();
  final desktop = Platform.isLinux ? LinuxDesktop() : null;
  final linux = desktop == null
      ? null
      : _linuxAlerts(desktop, database, account, device);
  final android = Platform.isAndroid ? AndroidAlerts() : null;
  runApp(
    DeviceScope(
      device: device,
      child: ElPatronApp(
        database: database,
        account: account,
        alerts: linux,
        androidAlerts: android,
        window: desktop,
        // What a system does not have is null.
        alertOptions: linux == null
            ? AlertOptions(
                trial: android?.trial,
                systemWaits: android != null,
                permissions: android,
              )
            : _options(linux, desktop!),
      ),
    ),
  );
}

AlertOptions _options(LinuxAlerts alerts, LinuxDesktop desktop) {
  final autostart = Autostart(
    Autostart.folderIn(Platform.environment),
    Platform.resolvedExecutable,
  );
  // Settings shows how it is if this fails.
  autostart.repair().ignore();
  return AlertOptions(
    trial: alerts.trial,
    autostart: autostart,
    quit: alerts.quit,
    cannotNotify: desktop.cannotNotify,
  );
}

LinuxAlerts _linuxAlerts(
  LinuxDesktop desktop,
  AppDatabase database,
  Account account,
  SystemDevice device,
) {
  LinuxBackground(desktop, SettingsRepository(database), account.state).start();
  return LinuxAlerts(
    desktop,
    launch: alertLauncher(Platform.resolvedExecutable),
    ring: () => device.play(Cue.alert),
    hush: () => device.hush(Cue.alert),
  );
}
