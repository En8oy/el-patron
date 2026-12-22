import 'dart:async';

import 'package:el_patron/device/linux_desktop.dart';
import 'package:flutter/foundation.dart';

typedef ShownNotice = ({
  String title,
  String text,
  String openLabel,
  bool stays,
  bool silent,
});

/// Keeps what it is asked for. Its notifications are 1, 2, 3...
class FakeLinuxDesktop implements LinuxDesktop {
  List<int>? monitors = [1];
  final monitorChanges = StreamController<void>.broadcast(sync: true);
  final forgettings = StreamController<int>.broadcast(sync: true);
  final shown = <ShownNotice>[];
  final closed = <int>[];
  final hides = <bool>[];
  final asks = <bool>[];
  final closeQuestions = StreamController<void>.broadcast(sync: true);

  /// What else was asked, by name.
  final asked = <String>[];
  final touches = StreamController<int>.broadcast(sync: true);
  final closings = StreamController<void>.broadcast(sync: true);

  /// Whether there is no service of notifications.
  bool mute = false;

  @override
  final cannotNotify = ValueNotifier(false);

  /// How long a notification takes to be shown and to be closed.
  Duration showing = Duration.zero;
  Duration closing = Duration.zero;

  @override
  Future<List<int>?> monitorIds() async => monitors;

  @override
  Stream<void> get monitorsChanged => monitorChanges.stream;

  @override
  Stream<int> get forgotten => forgettings.stream;

  @override
  Future<int?> notify({
    required String title,
    required String text,
    required String openLabel,
    bool stays = false,
    bool silent = false,
  }) async {
    if (mute) return null;
    shown.add((
      title: title,
      text: text,
      openLabel: openLabel,
      stays: stays,
      silent: silent,
    ));
    final number = shown.length;
    if (showing > Duration.zero) await Future<void>.delayed(showing);
    return number;
  }

  @override
  Future<void> closeNotification(int number) async {
    closed.add(number);
    if (closing > Duration.zero) await Future<void>.delayed(closing);
  }

  @override
  Stream<int> get touched => touches.stream;

  @override
  Stream<void> get hidden => closings.stream;

  @override
  Future<void> hideOnClose(bool hides) async => this.hides.add(hides);

  @override
  Future<void> askOnClose(bool asks) async => this.asks.add(asks);

  @override
  Stream<void> get closeAsked => closeQuestions.stream;

  @override
  Future<void> hideWindow() async => asked.add('hideWindow');

  @override
  Future<void> showWindow() async => asked.add('showWindow');

  @override
  Future<void> quit() async => asked.add('quit');
}
