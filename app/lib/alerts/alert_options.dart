import 'package:flutter/foundation.dart';

import '../device/autostart.dart';
import 'alert_content.dart';

/// What can keep alerts from working until the person allows it.
enum AlertPermission {
  notifications,
  fullScreen,
  overlay,
  battery,
  exactAlarms,
}

/// Looks after the permissions that alerts need, where there are any to give.
abstract class AlertPermissions {
  Future<List<AlertPermission>> missing();

  /// Takes the person to where [p] is allowed.
  Future<void> open(AlertPermission p);
}

/// How long after the person asks for a trial it comes.
const trialWait = Duration(seconds: 10);

/// Covers the screen with a trial of an alert, and says whether its sound could
/// play: only Linux may return false, and Settings names what to install there.
/// Where the system waits by itself, it returns as soon as the trial is asked
/// for. Throws a [StateError] while another alert is on the screen.
typedef TryAlert = Future<bool> Function(AlertContent content);

/// What Settings offers about the alerts of this system, besides turning them
/// on and off. What the system does not have is null.
class AlertOptions {
  const AlertOptions({
    this.trial,
    this.systemWaits = false,
    this.autostart,
    this.quit,
    this.permissions,
    this.cannotNotify,
  });

  final TryAlert? trial;

  /// Whether the system waits [trialWait] by itself, so that the trial comes
  /// also with the app closed. Otherwise Settings waits.
  final bool systemWaits;

  /// Opening the app when the session starts.
  final Autostart? autostart;

  /// Ends the app, which closing its window does not do.
  final Future<void> Function()? quit;

  final AlertPermissions? permissions;

  /// Whether the last notification could not be shown, where that is known.
  final ValueListenable<bool>? cannotNotify;
}
