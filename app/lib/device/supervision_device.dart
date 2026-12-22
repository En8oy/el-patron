import 'package:flutter/widgets.dart';

/// The moments of a supervision that make a sound, and [alert], for an alert
/// that covers the screen.
enum Cue { countdown, partStarts, restStarts, insists, finished, alert }

/// The buttons of the notification. [next] is "Done" in a part and "Skip rest"
/// in a rest. Before the first part, and while paused, only [pauseOrResume]
/// does something.
enum DeviceAction { next, pauseOrResume, addMinute }

/// What the notification says, in the language of the app.
class SupervisionNotice {
  const SupervisionNotice({
    required this.title,
    required this.text,
    required this.remaining,
    required this.paused,
    required this.nextLabel,
    required this.pauseLabel,
    required this.addLabel,
  });

  final String title;
  final String text;

  /// When the notice is shown. Negative counts up.
  final Duration remaining;

  /// Whether [remaining] stands still.
  final bool paused;

  /// Null when the button would do nothing, like [addLabel]: there is none.
  final String? nextLabel;
  final String pauseLabel;
  final String? addLabel;

  @override
  bool operator ==(Object other) =>
      other is SupervisionNotice &&
      other.title == title &&
      other.text == text &&
      other.remaining == remaining &&
      other.paused == paused &&
      other.nextLabel == nextLabel &&
      other.pauseLabel == pauseLabel &&
      other.addLabel == addLabel;

  @override
  int get hashCode => Object.hash(
    title,
    text,
    remaining,
    paused,
    nextLabel,
    pauseLabel,
    addLabel,
  );
}

/// What a supervision needs from the system. Any of it may fail, which never
/// stops the supervision.
abstract interface class SupervisionDevice {
  /// Called before the first notice. Asks for what it needs.
  Future<void> start();

  /// True also where there is no notification to show.
  Future<bool> get canNotify;

  Future<void> play(Cue cue);

  Future<void> keepScreenOn(bool on);

  /// Shows [notice] in place of the one before. The time runs by itself: this
  /// is called when anything else changes.
  Future<void> show(SupervisionNotice notice);

  /// Takes the notice away.
  Future<void> stop();

  Stream<DeviceAction> get actions;

  /// Whether the device is locked, each time it changes.
  Stream<bool> get locked;
}

/// Does nothing.
class SilentDevice implements SupervisionDevice {
  const SilentDevice();

  @override
  Future<void> start() async {}

  @override
  Future<bool> get canNotify async => true;

  @override
  Future<void> play(Cue cue) async {}

  @override
  Future<void> keepScreenOn(bool on) async {}

  @override
  Future<void> show(SupervisionNotice notice) async {}

  @override
  Future<void> stop() async {}

  @override
  Stream<DeviceAction> get actions => const Stream.empty();

  @override
  Stream<bool> get locked => const Stream.empty();
}

/// Gives the supervisions below it their device. Without one, they are silent.
class DeviceScope extends InheritedWidget {
  const DeviceScope({super.key, required this.device, required super.child});

  final SupervisionDevice device;

  static SupervisionDevice of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DeviceScope>()?.device ??
      const SilentDevice();

  @override
  bool updateShouldNotify(DeviceScope oldWidget) => device != oldWidget.device;
}
