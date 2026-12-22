import 'alert_content.dart';

/// How an alert that covers the screen ended.
enum AlertAnswer { start, snooze, skip, timeout, failed }

/// What alerts need from the system.
abstract class AlertDevice {
  /// Covers the screen with the alert until it is answered.
  Future<AlertAnswer> cover(AlertContent content);

  /// Shows a normal notification.
  Future<void> notify(AlertContent content);

  /// Takes away the notification of the alert [id].
  Future<void> clear(String id);

  /// The id of a notification that was touched. Each sign-in listens anew.
  Stream<String> get opened;

  /// Brings the app to the front: it may be hidden.
  Future<void> openApp();

  /// Takes away what is on the screen, and the pending [cover] ends.
  Future<void> closeAll();
}
