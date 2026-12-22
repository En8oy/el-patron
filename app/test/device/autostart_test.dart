import 'dart:io';

import 'package:el_patron/device/autostart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory home;
  setUp(() => home = Directory.systemTemp.createTempSync('autostart'));
  tearDown(() => home.deleteSync(recursive: true));

  // The folder may not be there yet.
  Directory folder() => Directory('${home.path}/config/autostart');
  Autostart autostart([String program = '/opt/el patron/el_patron']) =>
      Autostart(folder(), program);

  /// A program that is there, called [name].
  String program(String name) =>
      (File('${home.path}/$name')..createSync(recursive: true)).path;

  /// Writes the file by hand.
  void write(String text) => (File(
    '${folder().path}/dev.elpatron.app.desktop',
  )..createSync(recursive: true)).writeAsStringSync(text);
  String written() => (folder().listSync().single as File).readAsStringSync();

  test('is off until it is turned on', () async {
    final here = autostart(program('el patron/el_patron'));
    expect(await here.isOn, isFalse);
    await here.turnOn();
    expect(await here.isOn, isTrue);
    await autostart().turnOn();
    expect(
      folder().listSync().single.uri.pathSegments.last,
      'dev.elpatron.app.desktop',
    );
    expect(written(), '''
[Desktop Entry]
Type=Application
Name=El Patrón
Exec="/opt/el patron/el_patron" --background
Terminal=false
''');
  });

  test('turning it on again has the program of now', () async {
    await autostart('/old/el_patron').turnOn();
    await autostart('/new/el_patron').turnOn();
    expect(written(), contains('Exec="/new/el_patron" --background\n'));
  });

  // Elsewhere paths have other rules.
  final onlyLinux = Platform.isLinux ? false : 'Only for Linux';

  test('is off when the program that it opens is gone', () async {
    final old = program('old/el_patron');
    await autostart(old).turnOn();
    // Another copy that is there counts.
    expect(await autostart(program('new/el_patron')).isOn, isTrue);
    File(old).deleteSync();
    expect(await autostart(program('new/el_patron')).isOn, isFalse);
    // Turning it off still deletes the file.
    await autostart().turnOff();
    expect(folder().listSync(), isEmpty);
  }, skip: onlyLinux);

  test('reads back any path that it writes', () async {
    for (final name in [r'a"b$c`d\e', '100% %% %f', 'é ñ', r'"', 'a b']) {
      final path = program(name);
      await autostart(path).turnOn();
      expect(await autostart(path).isOn, isTrue, reason: name);
      File(path).deleteSync();
      expect(await autostart(path).isOn, isFalse, reason: name);
    }
  }, skip: onlyLinux);

  group('when the app starts', () {
    test('takes the place of a program that is gone', () async {
      await autostart('/gone/el_patron').turnOn();
      final now = program('new/el_patron');
      await autostart(now).repair();
      expect(written(), contains('Exec="$now" --background\n'));
      expect(await autostart(now).isOn, isTrue);
    });

    test('leaves another copy that is still there', () async {
      final other = program('other/el_patron');
      await autostart(other).turnOn();
      final before = written();
      await autostart(program('new/el_patron')).repair();
      expect(written(), before);
    });

    test('writes nothing without the file', () async {
      await autostart(program('new/el_patron')).repair();
      expect(folder().existsSync(), isFalse);
    });

    test('keeps the rest of the file, as who turned it off there', () async {
      write('[Desktop Entry]\nExec=/gone/el_patron --background\nHidden=true');
      final now = program('new/el_patron');
      await autostart(now).repair();
      expect(
        written(),
        '[Desktop Entry]\nExec="$now" --background\nHidden=true',
      );
    });

    test('leaves what it cannot tell', () async {
      for (final text in ['', 'Exec=', 'Exec=el_patron --background']) {
        write(text);
        await autostart(program('new/el_patron')).repair();
        expect(written(), text);
      }
    });
  }, skip: onlyLinux);

  test('turning it off deletes the file, also twice', () async {
    await autostart().turnOn();
    await autostart().turnOff();
    expect(folder().listSync(), isEmpty);
    expect(await autostart().isOn, isFalse);
    await autostart().turnOff();
  });

  test('quotes what the desktop would read in the path', () async {
    await autostart(r'/a"b/$HOME/`id`/c\d/100%').turnOn();
    // Once for the quotes, and the backslashes again for the file.
    expect(
      written(),
      contains(
        r'Exec="/a\\"b/\\$HOME/\\`id\\`/c\\\\d/100%%" --background'
        '\n',
      ),
    );
  });

  test('finds the folder of the person', () {
    String of(Map<String, String> environment) =>
        Autostart.folderIn(environment).path;
    expect(of({'HOME': '/home/ana'}), '/home/ana/.config/autostart');
    expect(
      of({'HOME': '/home/ana', 'XDG_CONFIG_HOME': '/config'}),
      '/config/autostart',
    );
    // The specification ignores one that is not absolute.
    for (final wrong in ['', 'config']) {
      expect(
        of({'HOME': '/home/ana', 'XDG_CONFIG_HOME': wrong}),
        '/home/ana/.config/autostart',
      );
    }
  });
}
