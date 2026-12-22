import '../device/autostart.dart';
import 'alert_content.dart';

/// What can keep alerts from working until the person allows it.
enum AlertPermission { notifications, fullScreen, overlay, battery }

/// Looks after the permissions that alerts need, where there are any to give.
abstract class AlertPermissions {
  Future<List<AlertPermission>> missing();

  /// Takes the person to where [p] is allowed.
  Future<void> open(AlertPermission p);
}

/// Covers the screen with a trial of an alert, and says whether its sound could
/// play. Throws a [StateError] while another alert is on the screen.
typedef TryAlert = Future<bool> Function(AlertContent content);

/// What Settings offers about the alerts of this system, besides turning them
/// on and off. What the system does not have is null.
class AlertOptions {
  const AlertOptions({this.trial, this.autostart, this.quit, this.permissions});

  final TryAlert? trial;

  /// Opening the app when the session starts.
  final Autostart? autostart;

  /// Ends the app, which closing its window does not do.
  final Future<void> Function()? quit;

  final AlertPermissions? permissions;
}
