import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/domain/appearance.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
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

  test('keeps the chosen appearance until the system is chosen', () async {
    expect(await settings.watchAppearance().first, isNull);
    for (final appearance in Appearance.values) {
      await settings.setAppearance(appearance);
      expect(await SettingsRepository(db).watchAppearance().first, appearance);
    }
    await settings.setAppearance(null);
    expect(await settings.watchAppearance().first, isNull);
  });

  test('ignores an appearance this version does not know', () async {
    await settings.setAppearance(Appearance.dark);
    await db.customStatement("UPDATE device_settings SET value = 'xx'");
    expect(await settings.watchAppearance().first, isNull);
  });

  test('each choice is kept apart from the others', () async {
    await settings.setLanguage(AppLanguage.spanish);
    await settings.setAppearance(Appearance.dark);
    await settings.setLanguage(null);
    expect(await settings.watchLanguage().first, isNull);
    expect(await settings.watchAppearance().first, Appearance.dark);
  });

  test('remembers that the onboarding was seen', () async {
    expect(await settings.onboardingSeen(), isFalse);
    await settings.setOnboardingSeen();
    expect(await SettingsRepository(db).onboardingSeen(), isTrue);
  });

  group('the look', () {
    Future<Look> read() => SettingsRepository(db).watchLook().first;

    Future<Map<String, String>> stored() async => {
      for (final row in await db.select(db.deviceSettings).get())
        row.key: row.value,
    };

    test('is comic with its original colors until one is chosen', () async {
      expect(await read(), const Look());
    });

    test('each setter changes its part and keeps the others', () async {
      await settings.setStyle(PatronStyle.pixel);
      expect(await read(), const Look(style: PatronStyle.pixel));
      await settings.setMainColor(PatronColor.purple);
      expect(
        await read(),
        const Look(style: PatronStyle.pixel, main: PatronColor.purple),
      );
      await settings.setAccentColor(PatronColor.yellow);
      expect(
        await read(),
        const Look(
          style: PatronStyle.pixel,
          main: PatronColor.purple,
          accent: PatronColor.yellow,
        ),
      );
      expect(await stored(), {
        'style': 'pixel',
        'main_color': 'purple',
        'accent_color': 'yellow',
      });
      await settings.setStyle(PatronStyle.neon);
      expect(
        await read(),
        const Look(
          style: PatronStyle.neon,
          main: PatronColor.purple,
          accent: PatronColor.yellow,
        ),
      );
    });

    test('an original color removes its key', () async {
      await settings.setMainColor(PatronColor.red);
      await settings.setAccentColor(PatronColor.blue);
      await settings.setMainColor(null);
      expect(await stored(), {'accent_color': 'blue'});
      await settings.setAccentColor(null);
      expect(await stored(), isEmpty);
      expect(await read(), const Look());
    });

    test('ignores what this version does not know', () async {
      await db.customStatement(
        'INSERT INTO device_settings (key, value) VALUES '
        "('style', 'lottery'), ('main_color', 'beige'), "
        "('accent_color', 'green')",
      );
      expect(await read(), const Look(accent: PatronColor.green));
    });

    test('tells those who watch only when it changes', () async {
      final seen = <Look>[];
      final watching = settings.watchLook().listen(seen.add);
      await pumpEventQueue();
      await settings.setLanguage(AppLanguage.spanish);
      await pumpEventQueue();
      await settings.setStyle(PatronStyle.elegant);
      await pumpEventQueue();
      await settings.setStyle(PatronStyle.elegant);
      await pumpEventQueue();
      await watching.cancel();
      expect(seen, const [Look(), Look(style: PatronStyle.elegant)]);
    });
  });
}
