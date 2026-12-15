import 'dart:async';

import 'package:drift/drift.dart' show LazyDatabase, TableUpdate;
import 'package:drift/native.dart';
import 'package:el_patron/app.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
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

  bool isChosen(WidgetTester tester, String choice) => tester
      .widget<ShadToggle>(
        find.ancestor(of: find.text(choice), matching: find.byType(ShadToggle)),
      )
      .value;

  for (final (system, today) in [
    ([spanish], 'Hoy'),
    ([const Locale('fr'), const Locale('es')], 'Hoy'),
    ([const Locale('fr')], 'Today'),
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
    await tapOn(tester, find.text('Settings'));
    expect(find.text('Language'), findsOneWidget);
    expect(isChosen(tester, 'Same as the system'), isTrue);

    await tapOn(tester, find.text('Español'));
    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.text('Idioma'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(isChosen(tester, 'Español'), isTrue);
    expect(isChosen(tester, 'Igual que el sistema'), isFalse);

    await close(tester);
    await open(tester);
    expect(find.text('Hoy'), findsNWidgets(2));
  });

  testSettings('the language of the system can be chosen again', (
    tester,
  ) async {
    await tester.runAsync(() => settings.setLanguage(AppLanguage.spanish));
    await open(tester);
    await tapOn(tester, find.text('Ajustes'));
    expect(isChosen(tester, 'Español'), isTrue);
    await tapOn(tester, find.text('Igual que el sistema'));
    expect(isChosen(tester, 'Same as the system'), isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsNWidgets(2));
  });

  testSettings('the Back button returns to Today', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Back'));
    expect(find.text('Language'), findsNothing);
    expect(find.text('Today'), findsNWidgets(2));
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

    await tapOn(tester, find.text('Ajustes'));
    expect(isChosen(tester, 'Igual que el sistema'), isTrue);
    await tapOn(tester, find.text('English'));
    expect(find.text('El idioma no se guardó'), findsOneWidget);
    expect(isChosen(tester, 'Igual que el sistema'), isTrue);
    // The message goes away by itself.
    await tester.pumpAndSettle(const Duration(seconds: 10));
    await close(tester);
  });

  testSettings('a later error keeps the language already read', (tester) async {
    await tester.runAsync(() => settings.setLanguage(AppLanguage.spanish));
    await open(tester);
    await tapOn(tester, find.text('Ajustes'));
    await breakLanguage(tester);
    expect(find.text('Ajustes'), findsOneWidget);
    expect(isChosen(tester, 'Español'), isTrue);
  });

  testSettings('says so when the language is not saved', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Settings'));
    await tester.runAsync(
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE INSERT ON device_settings '
        "BEGIN SELECT RAISE(FAIL, 'disk full'); END",
      ),
    );
    await tapOn(tester, find.text('Español'));
    expect(find.text('The language was not saved'), findsOneWidget);
    expect(isChosen(tester, 'Same as the system'), isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  for (final system in [english, spanish]) {
    for (final (size, textScale) in [
      (const Size(320, 568), 2.0),
      (const Size(900, 412), 2.0),
      (desktop, 1.0),
    ]) {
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
          await tapOn(tester, find.byIcon(LucideIcons.settings));
          expect(find.text('Español'), findsOneWidget);
          await expectFits(tester);
          semantics.dispose();
        },
      );
    }
  }
}
