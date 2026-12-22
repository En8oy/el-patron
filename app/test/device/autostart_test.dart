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
  String written() => (folder().listSync().single as File).readAsStringSync();

  test('is off until it is turned on', () async {
    expect(await autostart().isOn, isFalse);
    await autostart().turnOn();
    expect(await autostart().isOn, isTrue);
    expect(
      folder().listSync().single.path,
      '${folder().path}/dev.elpatron.app.desktop',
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
