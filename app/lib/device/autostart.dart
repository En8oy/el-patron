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

  /// Whether the file is there and opens a program that is there.
  Future<bool> get isOn async =>
      await _file.exists() && await _opensSomething(await _file.readAsString());

  /// Opens this program instead of one that is gone, as after moving the app.
  /// Another copy that is still there is left alone. For when the app starts.
  Future<void> repair() async {
    if (!await _file.exists()) return;
    final text = await _file.readAsString();
    if (_programIn(text) == null || await _opensSomething(text)) return;
    // The rest stays: a desktop turns it off there with a line of its own.
    await _file.writeAsString(text.replaceFirst(_execLine, _exec));
  }

  static final _execLine = RegExp(r'^Exec=(.*)$', multiLine: true);

  /// Of a program without its folder, it cannot tell and says yes.
  static Future<bool> _opensSomething(String text) async {
    final program = _programIn(text);
    if (program == null) return false;
    return !program.startsWith('/') || await File(program).exists();
  }

  /// The program that the file with [text] opens: what [_exec] writes, read
  /// back. It may be written by hand, without quotes.
  static String? _programIn(String text) {
    String unescaped(String text) =>
        text.replaceAllMapped(RegExp(r'\\(.)'), (match) => match[1]!);
    final value = _execLine.firstMatch(text)?[1];
    if (value == null) return null;
    final first = RegExp(r'^\s*(?:"((?:[^"\\]|\\.)*)"|([^"\s]\S*))')
        .firstMatch(unescaped(value));
    final program = first?[2] ?? (first == null ? null : unescaped(first[1]!));
    return program?.replaceAll('%%', '%');
  }

  String get _exec {
    // The program between quotes, as its key asks, and then the backslashes
    // again, as every value does.
    final quoted = _program
        .replaceAllMapped(RegExp(r'["`$\\]'), (match) => '\\${match[0]}')
        .replaceAll('%', '%%')
        .replaceAll(r'\', r'\\');
    return 'Exec="$quoted" --background';
  }

  Future<void> turnOn() async {
    await _folder.create(recursive: true);
    await _file.writeAsString('''
[Desktop Entry]
Type=Application
Name=$appName
$_exec
Terminal=false
''');
  }

  Future<void> turnOff() async {
    if (await _file.exists()) await _file.delete();
  }
}
