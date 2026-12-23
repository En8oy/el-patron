import 'dart:io';

import 'package:el_patron/alerts/alert_options.dart';
import 'package:el_patron/device/autostart.dart';

/// Whether it starts with the session, kept here instead of in a file.
class FakeAutostart implements Autostart {
  bool on = false;

  /// Whether the file cannot be written.
  bool broken = false;

  @override
  Future<bool> get isOn async => on;

  @override
  Future<void> repair() async {}

  @override
  Future<void> turnOn() => _write(true);

  @override
  Future<void> turnOff() => _write(false);

  Future<void> _write(bool value) async {
    if (broken) throw const FileSystemException('read only');
    on = value;
  }
}

class FakePermissions implements AlertPermissions {
  var lacking = <AlertPermission>[];
  final opened = <AlertPermission>[];

  /// Whether [missing] fails.
  bool unreadable = false;

  @override
  Future<List<AlertPermission>> missing() async {
    if (unreadable) throw Exception('unreadable');
    return [...lacking];
  }

  @override
  Future<void> open(AlertPermission p) async => opened.add(p);
}
