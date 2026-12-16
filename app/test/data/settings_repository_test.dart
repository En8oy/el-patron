import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/domain/language.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });
  tearDown(() => db.close());

  test('follows the system until a language is chosen', () async {
    expect(await settings.watchLanguage().first, isNull);
  });

  test('keeps the chosen language', () async {
    await settings.setLanguage(AppLanguage.spanish);
    expect(
      await SettingsRepository(db).watchLanguage().first,
      AppLanguage.spanish,
    );
    await settings.setLanguage(AppLanguage.english);
    expect(
      await SettingsRepository(db).watchLanguage().first,
      AppLanguage.english,
    );
  });

  test('goes back to the system', () async {
    await settings.setLanguage(AppLanguage.spanish);
    await settings.setLanguage(null);
    expect(await settings.watchLanguage().first, isNull);
  });

  test('tells those who watch when the language changes', () async {
    final seen = expectLater(
      settings.watchLanguage(),
      emitsInOrder([isNull, AppLanguage.spanish, isNull]),
    );
    await pumpEventQueue();
    await settings.setLanguage(AppLanguage.spanish);
    await pumpEventQueue();
    await settings.setLanguage(null);
    await seen;
  });

  test('ignores a language this version does not know', () async {
    await settings.setLanguage(AppLanguage.spanish);
    await db.customStatement("UPDATE device_settings SET value = 'xx'");
    expect(await SettingsRepository(db).watchLanguage().first, isNull);
  });
}
