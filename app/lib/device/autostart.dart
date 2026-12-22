import 'dart:io';

import '../config.dart';

/// Opens the app without its window when the session starts, on Linux, with a
/// file in a folder that the desktop reads.
class Autostart {
  /// [_program] is the path of this one.
  const Autostart(this._folder, this._program);

  /// Where the desktop of this person looks, given their [environment].
  static Directory folderIn(Map<String, String> environment) {
    final chosen = environment['XDG_CONFIG_HOME'] ?? '';
    final config = chosen.startsWith('/')
        ? chosen
        : '${environment['HOME']}/.config';
    return Directory('$config/autostart');
  }

  final Directory _folder;
  final String _program;

  File get _file => File('${_folder.path}/dev.elpatron.app.desktop');

  Future<bool> get isOn => _file.exists();

  Future<void> turnOn() async {
    await _folder.create(recursive: true);
    // The program between quotes, as its key asks, and then the backslashes
    // again, as every value does.
    final quoted = _program
        .replaceAllMapped(RegExp(r'["`$\\]'), (match) => '\\${match[0]}')
        .replaceAll('%', '%%')
        .replaceAll(r'\', r'\\');
    await _file.writeAsString('''
[Desktop Entry]
Type=Application
Name=$appName
Exec="$quoted" --background
Terminal=false
''');
  }

  Future<void> turnOff() async {
    if (await isOn) await _file.delete();
  }
}
