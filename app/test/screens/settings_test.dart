import 'dart:async';

import 'package:drift/drift.dart'
    show
        LazyDatabase,
        QueryExecutor,
        QueryInterceptor,
        ApplyInterceptor,
        TableUpdate;
import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/components/account_section.dart';
import 'package:el_patron/components/choice_picker.dart';
import 'package:el_patron/components/screen_band.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/domain/appearance.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/screens/library_screen.dart';
import 'package:el_patron/screens/sign_in_screen.dart';
import 'package:el_patron/theme.dart';
import 'package:el_patron/theme/palette.dart';
import 'package:el_patron/theme/style_details.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';
import 'signed_in_app.dart';

const phone = Size(390, 844);
const desktop = Size(1200, 800);
const english = Locale('en', 'US');
const spanish = Locale('es', 'MX');

/// A language the app will never speak.
const unknown = Locale('xx');

/// Keeps the reads of one setting waiting until [answer].
class _SlowRead extends QueryInterceptor {
  _SlowRead(this.key);

  final String key;

  final _gate = Completer<void>();

  /// Whether it has been read for.
  bool asked = false;

  void answer() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (args.contains(key)) {
      asked = true;
      await _gate.future;
    }
    return executor.runSelect(statement, args);
  }
}

/// The item of the navigation bar for the section with this key name.
Finder item(String section) => find.byKey(ValueKey('go to $section'));

void main() {
  setUpAll(loadStyleFonts);

  late AppDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });
  tearDown(() => db.close());

  /// Opens the app on [db].
  Future<void> open(WidgetTester tester, {Account? account}) async {
    await tester.pumpWidget(signedInApp(db, account: account));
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
    await tester.pumpWidget(signedInApp(broken));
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

  const chosen = Look(
    style: PatronStyle.pixel,
    main: PatronColor.purple,
    accent: PatronColor.yellow,
  );

  const mainColor = ValueKey('main color');
  const buttonColor = ValueKey('button color');
  final styles = find.byType(ChoicePicker<PatronStyle>);

  /// The option called [name] of the [picker].
  Finder optionIn(Finder picker, String name) =>
      find.descendant(of: picker, matching: find.text(name));

  /// The names of the chosen options of the three pickers of the look.
  List<String> chosenLook(WidgetTester tester) => [
    for (final picker in [
      styles,
      find.byKey(mainColor),
      find.byKey(buttonColor),
    ])
      tester
          .widget<Text>(
            find.descendant(
              of: find.descendant(
                of: picker,
                matching: find.byWidgetPredicate(
                  (widget) => widget is ShadToggle && widget.value,
                ),
              ),
              matching: find.byType(Text),
            ),
          )
          .data!,
  ];

  Future<void> pick(WidgetTester tester, Finder picker, String name) =>
      tapOn(tester, optionIn(picker, name));

  Future<void> save(WidgetTester tester, Look look) async {
    // One at a time: the queries of an open app, which the next write waits
    // for, only run while frames are pumped.
    for (final write in [
      () => settings.setStyle(look.style),
      () => settings.setMainColor(look.main),
      () => settings.setAccentColor(look.accent),
    ]) {
      await tester.runAsync(write);
      await tester.pumpAndSettle();
    }
  }

  /// The app around [inside] has the colors, the fonts and the shapes of [look].
  void expectLook(
    WidgetTester tester,
    Look look, {
    Brightness mode = Brightness.light,
    Finder? inside,
  }) {
    final context = tester.element(inside ?? item('settings'));
    final theme = ShadTheme.of(context);
    final expected = patronTheme(mode, look);
    expect(theme.colorScheme.background, expected.colorScheme.background);
    expect(theme.colorScheme.band, expected.colorScheme.band);
    expect(theme.colorScheme.primary, expected.colorScheme.primary);
    expect(theme.textTheme.h1.fontFamily, expected.textTheme.h1.fontFamily);
    expect(StyleScope.of(context), detailsOf(look.style));
  }

  testSettings('the look is chosen between the account and the language', (
    tester,
  ) async {
    await open(tester);
    await tapOn(tester, item('settings'));
    final places = [
      for (final finder in [
        find.byType(AccountSection),
        find.text('Style'),
        find.text('Main color'),
        find.text('Button color'),
        find.text('Language'),
      ])
        tester.getTopLeft(finder).dy,
    ];
    expect(places, [...places]..sort());
    expect(chosenLook(tester), ['Comic', 'Original', 'Original']);
    expectLook(tester, const Look());
  });

  testSettings('choosing a look changes the app at once and stays', (
    tester,
  ) async {
    await open(tester);
    await tapOn(tester, item('settings'));
    await pick(tester, styles, 'Pixel art');
    expectLook(tester, const Look(style: PatronStyle.pixel));
    await pick(tester, find.byKey(mainColor), 'Purple');
    expectLook(
      tester,
      const Look(style: PatronStyle.pixel, main: PatronColor.purple),
    );
    await pick(tester, find.byKey(buttonColor), 'Yellow');
    expectLook(tester, chosen);
    expect(chosenLook(tester), ['Pixel art', 'Purple', 'Yellow']);

    await close(tester);
    await open(tester);
    await tapOn(tester, item('settings'));
    expectLook(tester, chosen);
    expect(chosenLook(tester), ['Pixel art', 'Purple', 'Yellow']);

    await tapOn(tester, find.text('Dark'));
    expectLook(tester, chosen, mode: Brightness.dark);
    expect(chosenLook(tester), ['Pixel art', 'Purple', 'Yellow']);
  });

  testSettings('the original colors can be chosen again', (tester) async {
    await save(tester, chosen);
    await open(tester);
    await tapOn(tester, item('settings'));
    await pick(tester, find.byKey(mainColor), 'Original');
    expectLook(
      tester,
      const Look(style: PatronStyle.pixel, accent: PatronColor.yellow),
    );
    await pick(tester, find.byKey(buttonColor), 'Original');
    expectLook(tester, const Look(style: PatronStyle.pixel));
    expect(chosenLook(tester), ['Pixel art', 'Original', 'Original']);
  });

  testSettings('each color has a spot of it, with an outline', (tester) async {
    await save(tester, const Look(accent: PatronColor.green));
    await open(tester);
    await tapOn(tester, item('settings'));
    final colors = ShadTheme.of(tester.element(item('settings'))).colorScheme;
    for (final (key, selected) in [
      (mainColor, null),
      (buttonColor, PatronColor.green),
    ]) {
      final picker = find.byKey(key);
      final spots = find.descendant(
        of: picker,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(spots, findsNWidgets(PatronColor.values.length));
      for (final (index, color) in PatronColor.values.indexed) {
        final spot = spots.at(index);
        final decoration =
            tester.widget<Container>(spot).decoration! as BoxDecoration;
        expect(decoration.color, swatchOf(color), reason: color.name);
        expect(
          decoration.border!.top.color,
          color == selected ? colors.primaryForeground : colors.foreground,
          reason: color.name,
        );
        expect(tester.getSize(spot), const Size(16, 16));
      }
    }
  });

  testSettings('says so when the look is not saved', (tester) async {
    await open(tester);
    await tapOn(tester, item('settings'));
    await tester.runAsync(
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE INSERT ON device_settings '
        "BEGIN SELECT RAISE(FAIL, 'disk full'); END",
      ),
    );
    for (final (picker, name, message) in [
      (styles, 'Neon', 'The style was not saved'),
      (find.byKey(mainColor), 'Red', 'The color was not saved'),
      (find.byKey(buttonColor), 'Blue', 'The color was not saved'),
    ]) {
      await pick(tester, picker, name);
      expect(find.text(message), findsOneWidget);
      expect(chosenLook(tester), ['Comic', 'Original', 'Original']);
      expectLook(tester, const Look());
      await tester.pumpAndSettle(const Duration(seconds: 10));
    }
  });

  testSettings(
    'a form keeps what was typed when the look changes',
    size: desktop,
    (tester) async {
      await open(tester);
      await tapOn(tester, item('library'));
      await tapOn(tester, find.text('Create a task'));
      await type(tester, 'Name', 'Guitarra');
      await save(tester, chosen);
      expectLook(tester, chosen, inside: item('library'));
      expect(find.byType(LibraryScreen), findsOneWidget);
      final name = find.text('Guitarra');
      expect(name, findsOneWidget);
      expect(tester.widget<EditableText>(name).focusNode.hasFocus, isTrue);
    },
  );

  testSettings('shows no other ground while it starts', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    // The language is read after the look, so that frames are drawn between.
    final language = _SlowRead('language');
    await tester.runAsync(() async {
      await db.close();
      db = AppDatabase(NativeDatabase.memory().interceptWith(language));
      await SettingsRepository(db).setStyle(PatronStyle.neon);
    });
    final neon = patronTheme(
      Brightness.dark,
      const Look(style: PatronStyle.neon),
    ).colorScheme.background;

    await tester.pumpWidget(signedInApp(db));
    var waited = 0;
    for (var frame = 0; frame < 100; frame++) {
      // Asked for, the language tells that the look has been read.
      final read = language.asked;
      if (find.byType(ShadApp).evaluate().isEmpty) {
        expect(find.byType(Text), findsNothing);
        expect(find.byType(ScreenBand), findsNothing);
        if (read) {
          waited++;
          expect(
            tester.widget<ColoredBox>(find.byType(ColoredBox)).color,
            neon,
          );
        }
      } else {
        for (final scaffold in tester.widgetList<Scaffold>(
          find.byType(Scaffold),
        )) {
          expect(scaffold.backgroundColor, neon);
        }
        if (find.byType(ScreenBand).evaluate().isNotEmpty) break;
      }
      if (waited == 3) language.answer();
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(waited, greaterThanOrEqualTo(3));
    expect(find.byType(ScreenBand), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testSettings('shows no frame until it knows the look', (tester) async {
    final look = _SlowRead('style');
    await tester.runAsync(() async {
      await db.close();
      db = AppDatabase(NativeDatabase.memory().interceptWith(look));
      await SettingsRepository(db).setStyle(PatronStyle.neon);
    });
    // As when the app starts: the frames of the tests before do not count.
    tester.binding.resetFirstFrameSent();

    await tester.pumpWidget(signedInApp(db));
    for (var frame = 0; frame < 100 && !look.asked; frame++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(look.asked, isTrue);
    await tester.pump(const Duration(milliseconds: 1));
    // What the system shows while an app starts stays, not comic.
    expect(tester.binding.sendFramesToEngine, isFalse);

    look.answer();
    await tester.pumpAndSettle();
    expect(tester.binding.sendFramesToEngine, isTrue);
    expect(find.byType(ScreenBand), findsWidgets);
  });

  testSettings('the sign-in screen has the chosen look', (tester) async {
    await save(tester, chosen);
    await open(tester, account: FakeAccount(state: const SignedOut()));
    expectLook(tester, chosen, inside: find.byType(SignInScreen));
  });

  for (final (size, textScale, system) in inEveryLanguage([
    (const Size(320, 568), 2.0),
  ])) {
    for (final style in PatronStyle.values) {
      testSettings(
        'the look can be chosen at ${size.width} px and $textScale text in '
        '$system with ${style.name}',
        system: [system],
        size: size,
        textScale: textScale,
        (tester) async {
          final semantics = tester.ensureSemantics();
          await save(tester, Look(style: style));
          await open(tester);
          await tapOn(tester, item('settings'));
          await expectFits(tester);
          semantics.dispose();
        },
      );
    }
  }
}
