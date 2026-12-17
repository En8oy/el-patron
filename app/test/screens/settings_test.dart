import 'dart:async';

import 'package:drift/drift.dart' show LazyDatabase, TableUpdate;
import 'package:drift/native.dart';
import 'package:el_patron/app.dart';
import 'package:el_patron/components/choice_picker.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/domain/appearance.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/theme.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';

const phone = Size(390, 844);
const desktop = Size(1200, 800);
const english = Locale('en', 'US');
const spanish = Locale('es', 'MX');

/// A language the app will never speak.
const unknown = Locale('xx');

/// The item of the navigation bar for the section with this key name.
Finder item(String section) => find.byKey(ValueKey('go to $section'));

void main() {
  setUpAll(loadTitleFont);

  late AppDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });
  tearDown(() => db.close());

  /// Opens the app on [db].
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(ElPatronApp(database: db));
    await tester.pumpAndSettle();
  }

  /// Closing the streams of the database takes one more frame.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  /// Runs [body] on a system that lists the languages in [system].
  void testSettings(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    List<Locale> system = const [english],
    Size size = phone,
    double textScale = 1,
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    tester.platformDispatcher.localesTestValue = system;
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await body(tester);
    await close(tester);
  });

  Future<void> choose(WidgetTester tester, AppLanguage? language) async {
    await tester.runAsync(() => settings.setLanguage(language));
    await tester.pumpAndSettle();
  }

  /// Makes every read of the language fail, and those who watch read again.
  Future<void> breakLanguage(WidgetTester tester) async {
    await tester.runAsync(() async {
      await db.customStatement('DROP TABLE device_settings');
      db.notifyUpdates({TableUpdate.onTable(db.deviceSettings)});
    });
    await tester.pumpAndSettle();
  }

  /// The option called [name] among those of [T], the language or the
  /// appearance: both offer the one of the system.
  Finder choice<T>(String name) => find.descendant(
    of: find.byType(ChoicePicker<T?>),
    matching: find.text(name),
  );

  bool isChosen<T>(WidgetTester tester, String name) => tester
      .widget<ShadToggle>(
        find.ancestor(of: choice<T>(name), matching: find.byType(ShadToggle)),
      )
      .value;

  /// The color behind the sections, which tells light from dark.
  Color background(WidgetTester tester) =>
      ShadTheme.of(tester.element(item('today'))).colorScheme.background;
  Color backgroundIn(Brightness brightness) =>
      patronTheme(brightness).colorScheme.background;

  for (final (system, today) in [
    ([spanish], 'Hoy'),
    ([unknown, const Locale('es')], 'Hoy'),
    ([unknown], 'Today'),
    ([english, spanish], 'Today'),
  ]) {
    testSettings('a system in $system shows "$today"', system: system, (
      tester,
    ) async {
      await open(tester);
      // In the band and in the bar.
      expect(find.text(today), findsNWidgets(2));
    });
  }

  testSettings('choosing a language changes the app at once and stays', (
    tester,
  ) async {
    await open(tester);
    await tapOn(tester, item('settings'));
    expect(find.text('Language'), findsOneWidget);
    expect(isChosen<AppLanguage>(tester, 'Same as the system'), isTrue);

    await tapOn(tester, find.text('Español'));
    expect(find.text('Ajustes'), findsNWidgets(2));
    expect(find.text('Idioma'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(isChosen<AppLanguage>(tester, 'Español'), isTrue);
    expect(isChosen<AppLanguage>(tester, 'Igual que el sistema'), isFalse);

    await close(tester);
    await open(tester);
    expect(find.text('Hoy'), findsNWidgets(2));
  });

  testSettings('the language of the system can be chosen again', (
    tester,
  ) async {
    await tester.runAsync(() => settings.setLanguage(AppLanguage.spanish));
    await open(tester);
    await tapOn(tester, item('settings'));
    expect(isChosen<AppLanguage>(tester, 'Español'), isTrue);
    await tapOn(tester, choice<AppLanguage>('Igual que el sistema'));
    expect(isChosen<AppLanguage>(tester, 'Same as the system'), isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsNWidgets(2));
  });

  testSettings('the appearance follows the system until one is chosen', (
    tester,
  ) async {
    final system = tester.platformDispatcher;
    system.platformBrightnessTestValue = Brightness.dark;
    addTearDown(system.clearPlatformBrightnessTestValue);
    await open(tester);
    expect(background(tester), backgroundIn(Brightness.dark));

    await tapOn(tester, item('settings'));
    expect(isChosen<Appearance>(tester, 'Same as the system'), isTrue);
    await tapOn(tester, find.text('Light'));
    expect(isChosen<Appearance>(tester, 'Light'), isTrue);
    expect(background(tester), backgroundIn(Brightness.light));

    await close(tester);
    await open(tester);
    expect(background(tester), backgroundIn(Brightness.light));

    await tapOn(tester, item('settings'));
    await tapOn(tester, find.text('Dark'));
    system.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(background(tester), backgroundIn(Brightness.dark));
    await tapOn(tester, choice<Appearance>('Same as the system'));
    expect(background(tester), backgroundIn(Brightness.light));
  });

  testSettings('says so when the appearance is not saved', (tester) async {
    await open(tester);
    await tapOn(tester, item('settings'));
    await tester.runAsync(
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE INSERT ON device_settings '
        "BEGIN SELECT RAISE(FAIL, 'disk full'); END",
      ),
    );
    await tapOn(tester, find.text('Dark'));
    expect(find.text('The appearance was not saved'), findsOneWidget);
    expect(isChosen<Appearance>(tester, 'Same as the system'), isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  // On phones the form is a page over the sections.
  for (final size in [phone, desktop]) {
    testSettings(
      'a form keeps what was typed when the language changes at '
      '${size.width} px',
      size: size,
      (tester) async {
        await open(tester);
        await tapOn(tester, item('library'));
        await tapOn(tester, find.text('Create a task'));
        await type(tester, 'Name', 'Guitarra');
        await choose(tester, AppLanguage.spanish);
        // Also the bar under a page.
        expect(find.text('Biblioteca', skipOffstage: false), findsWidgets);
        final name = find.text('Guitarra');
        expect(name, findsOneWidget);
        expect(tester.widget<EditableText>(name).focusNode.hasFocus, isTrue);
      },
    );
  }

  testSettings('shows no text until it knows the language', (tester) async {
    final opened = Completer<void>();
    // A database that never opens never closes.
    addTearDown(() => opened.isCompleted ? null : opened.complete());
    await tester.runAsync(() async {
      await db.close();
      db = AppDatabase(
        LazyDatabase(() async {
          await opened.future;
          return NativeDatabase.memory();
        }),
      );
    });
    await open(tester);
    expect(find.byType(Text), findsNothing);
    expect(
      tester.widget<ColoredBox>(find.byType(ColoredBox)).color,
      patronTheme(Brightness.light).colorScheme.background,
    );
    opened.complete();
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsNWidgets(2));
  });

  testWidgets('a database that cannot be read follows the system', (
    tester,
  ) async {
    setView(tester);
    tester.platformDispatcher.localesTestValue = [spanish];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.runAsync(db.close);
    // Never closed: it never opened.
    final broken = AppDatabase(LazyDatabase(() => throw Exception('no disk')));
    await tester.pumpWidget(ElPatronApp(database: broken));
    await tester.pumpAndSettle();
    expect(find.text('Hoy'), findsNWidgets(2));
    expect(
      find.textContaining('No se pudieron abrir tus tareas'),
      findsOneWidget,
    );

    await tapOn(tester, item('settings'));
    expect(isChosen<AppLanguage>(tester, 'Igual que el sistema'), isTrue);
    await tapOn(tester, find.text('English'));
    expect(find.text('El idioma no se guardó'), findsOneWidget);
    expect(isChosen<AppLanguage>(tester, 'Igual que el sistema'), isTrue);
    // The message goes away by itself.
    await tester.pumpAndSettle(const Duration(seconds: 10));
    await close(tester);
  });

  testSettings('a later error keeps the language already read', (tester) async {
    await tester.runAsync(() => settings.setLanguage(AppLanguage.spanish));
    await open(tester);
    await tapOn(tester, item('settings'));
    await breakLanguage(tester);
    expect(find.text('Ajustes'), findsNWidgets(2));
    expect(isChosen<AppLanguage>(tester, 'Español'), isTrue);
  });

  testSettings('says so when the language is not saved', (tester) async {
    await open(tester);
    await tapOn(tester, item('settings'));
    await tester.runAsync(
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE INSERT ON device_settings '
        "BEGIN SELECT RAISE(FAIL, 'disk full'); END",
      ),
    );
    await tapOn(tester, find.text('Español'));
    expect(find.text('The language was not saved'), findsOneWidget);
    expect(isChosen<AppLanguage>(tester, 'Same as the system'), isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  for (final (size, textScale, system) in inEveryLanguage([
    (const Size(320, 568), 2.0),
    (const Size(900, 412), 2.0),
    (desktop, 1.0),
  ])) {
    testSettings(
      'everything is reachable at ${size.width} px and $textScale text in '
      '$system',
      system: [system],
      size: size,
      textScale: textScale,
      (tester) async {
        final semantics = tester.ensureSemantics();
        await open(tester);
        await expectFits(tester);
        await tapOn(tester, item('settings'));
        expect(find.text('Español'), findsOneWidget);
        await expectFits(tester);
        await tapOn(tester, choice<Appearance>(textsIn('$system').dark));
        await expectFits(tester);
        semantics.dispose();
      },
    );
  }
}
