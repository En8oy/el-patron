import 'package:flutter/services.dart';

/// Calls into each system's native code.
class PlatformApi {
  static const _channel = MethodChannel('elpatron/platform');

  /// Windows and Linux only.
  Future<int> monitorCount() async =>
      (await _channel.invokeMethod<int>('monitorCount'))!;

  /// Linux only, for lock screens the alert cannot cover.
  Future<void> notify(String message) =>
      _channel.invokeMethod('notify', {'message': message});

  Future<void> clearNotification() =>
      _channel.invokeMethod('clearNotification');

  /// Android only, like everything below.
  Future<void> schedule(Duration delay, String message) =>
      _channel.invokeMethod('schedule', {
        'delayMillis': delay.inMilliseconds,
        'message': message,
      });

  Future<List<String>> missingPermissions() async =>
      (await _channel.invokeListMethod<String>('missingPermissions'))!;

  Future<void> openPermission(String name) =>
      _channel.invokeMethod('openPermission', {'name': name});

  Future<String> launchMessage() async =>
      (await _channel.invokeMethod<String>('launchMessage'))!;

  Future<void> finishAlert() => _channel.invokeMethod('finishAlert');
}
