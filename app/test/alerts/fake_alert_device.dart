import 'dart:async';

import 'package:el_patron/alerts/alert_content.dart';
import 'package:el_patron/alerts/alert_device.dart';

/// Keeps what it is asked for. The test answers each alert.
class FakeAlertDevice implements AlertDevice {
  final covered = <AlertContent>[];
  final notified = <AlertContent>[];
  final touches = StreamController<String>.broadcast(sync: true);

  /// The alert on the screen.
  Completer<AlertAnswer>? _pending;

  /// Whether [cover] and [notify] fail.
  bool broken = false;

  /// Whether there is nobody to show notifications.
  bool mute = false;

  /// While it is not null, a notification waits for it.
  Completer<void>? showing;

  /// Whether [closeAll] leaves the pending [cover] as it is.
  bool stuck = false;

  int closed = 0;

  /// How many times the app was brought to the front.
  int fronts = 0;

  bool get covering => _pending != null;

  void answer(AlertAnswer answer) {
    final pending = _pending!;
    _pending = null;
    pending.complete(answer);
  }

  @override
  Future<AlertAnswer> cover(AlertContent content) {
    // One at a time.
    if (covering) throw StateError('two alerts on the screen');
    covered.add(content);
    if (broken) return Future.error(StateError('cover'));
    return (_pending = Completer()).future;
  }

  @override
  Future<bool> notify(AlertContent content) async {
    notified.add(content);
    if (broken) throw StateError('notify');
    await showing?.future;
    return !mute;
  }

  @override
  Stream<String> get opened => touches.stream;

  @override
  Future<void> openApp() async => fronts++;

  @override
  Future<void> closeAll() async {
    closed++;
    if (covering && !stuck) answer(AlertAnswer.failed);
  }
}
