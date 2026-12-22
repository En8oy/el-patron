import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/device/linux_background.dart';
import 'package:el_patron/domain/language.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../screens/signed_in_app.dart' show ana;
import 'fake_linux_desktop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late SettingsRepository settings;
  late FakeLinuxDesktop desktop;
  late ValueNotifier<AccountState> account;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    desktop = FakeLinuxDesktop();
    account = ValueNotifier(const SignedIn(ana));
  });
  tearDown(() => db.close());

  Future<void> start() async {
    LinuxBackground(desktop, settings, account).start();
    await pumpEventQueue();
  }

  test('closing hides the window only while alerts are on', () async {
    await start();
    expect(desktop.hides.last, isTrue);
    await settings.setAlertsOn(false);
    await pumpEventQueue();
    expect(desktop.hides.last, isFalse);
    await settings.setAlertsOn(true);
    await pumpEventQueue();
    expect(desktop.hides.last, isTrue);
  });

  test('closing quits while nobody is signed in: there are no alerts, nor '
      'Settings to quit from', () async {
    account.value = const SignedOut();
    await start();
    expect(desktop.hides, everyElement(isFalse));
    account.value = const SignedIn(ana);
    expect(desktop.hides.last, isTrue);
    account.value = const SignedOut();
    expect(desktop.hides.last, isFalse);
  });

  test('the first time that the window hides, it says so', () async {
    await settings.setLanguage(AppLanguage.spanish);
    await start();
    desktop.closings.add(null);
    await pumpEventQueue();
    final notice = desktop.shown.single;
    expect(notice.title, 'El Patrón sigue aquí');
    expect(notice.text, contains('ventana cerrada'));
    expect(notice.openLabel, 'Abrir');

    desktop.closings.add(null);
    await pumpEventQueue();
    expect(desktop.shown, hasLength(1));

    // Nor after a restart.
    final next = desktop = FakeLinuxDesktop();
    await start();
    next.closings.add(null);
    await pumpEventQueue();
    expect(next.shown, isEmpty);
  });

  test('says it the next time when it could not', () async {
    desktop.mute = true;
    await start();
    desktop.closings.add(null);
    await pumpEventQueue();
    desktop.mute = false;
    desktop.closings.add(null);
    await pumpEventQueue();
    expect(desktop.shown, hasLength(1));
  });
}
