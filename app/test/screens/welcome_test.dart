import 'dart:async';

import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/alerts/alert_options.dart';
import 'package:el_patron/app.dart';
import 'package:el_patron/components/device_setup.dart';
import 'package:el_patron/components/problem_notice.dart';
import 'package:el_patron/components/step_progress.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/screens/home_screen.dart';
import 'package:el_patron/screens/sign_in_screen.dart';
import 'package:el_patron/screens/welcome_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../account/fake_auth_api.dart';
import '../alerts/fake_alert_options.dart';
import '../components/harness.dart';
import 'signed_in_app.dart';

/// Where nothing can be read or written.
class _BrokenSettings extends SettingsRepository {
  _BrokenSettings(super.db, {this.reads = false});

  final bool reads;

  @override
  Future<bool> onboardingSeen() async =>
      reads ? false : throw Exception('unreadable');

  @override
  Future<void> setOnboardingSeen() async => throw Exception('read only');
}

void main() {
  setUpAll(loadStyleFonts);

  late AppDatabase db;
  late FakeAccount account;
  late AlertOptions options;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    account = FakeAccount(state: const SignedOut());
    options = AlertOptions(permissions: FakePermissions());
  });
  tearDown(() => db.close());

  final t = textsIn('en');
  final signIn = find.byType(SignInScreen);

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ElPatronApp(
        // Another app each time.
        key: UniqueKey(),
        database: db,
        account: account,
        emailCodes: true,
        alertOptions: options,
      ),
    );
    await tester.pumpAndSettle();
  }

  void testWelcome(
    String name,
    Future<void> Function(WidgetTester tester) body,
  ) => testWidgets(name, (tester) async {
    setView(tester);
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await body(tester);
    await closeApp(tester);
  });

  Future<void> next(WidgetTester tester) => tapOn(tester, find.text(t.next));
  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  void expectStep(WidgetTester tester, int step, int count) => expect(
    tester.widget<StepProgress>(find.byType(StepProgress)).progress,
    (step: step, count: count),
  );

  Future<bool> seen(WidgetTester tester) async =>
      (await tester.runAsync(() => SettingsRepository(db).onboardingSeen()))!;

  testWelcome('goes through every step to the account', (tester) async {
    await open(tester);
    expect(find.text(t.welcomeTitle), findsOneWidget);
    expectStep(tester, 1, 4);
    expect(find.text(t.back), findsNothing);

    await next(tester);
    expect(find.text(t.welcomeWorkTitle), findsOneWidget);
    expect(find.text(t.welcomeAlerts), findsOneWidget);
    expectStep(tester, 2, 4);

    await next(tester);
    expect(find.byType(DeviceSetup), findsOneWidget);
    expectStep(tester, 3, 4);
    await tapOn(tester, find.text(t.back));
    expectStep(tester, 2, 4);
    await next(tester);
    expect(await seen(tester), isFalse);

    await next(tester);
    expect(signIn, findsOneWidget);
    expectStep(tester, 4, 4);
    expect(await seen(tester), isTrue);

    account.state.value = const SignedIn(ana);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWelcome('skips to the account and comes back', (tester) async {
    await open(tester);
    await next(tester);
    await tapOn(tester, find.text(t.skipSteps));
    expect(signIn, findsOneWidget);
    expect(await seen(tester), isTrue);
    await tapOn(tester, find.text(t.back));
    expectStep(tester, 2, 4);
  });

  for (final (name, size) in [
    ('a phone', const Size(390, 844)),
    ('a wide window', const Size(1200, 800)),
  ]) {
    testWelcome('the buttons stay in place and focused on $name', (
      tester,
    ) async {
      setView(tester, size: size);
      await open(tester);
      final nextButton = find.text(t.next);
      final skip = find.text(t.skipSteps);
      final places = (tester.getRect(nextButton), tester.getRect(skip));
      final focus = Focus.of(tester.element(nextButton))..requestFocus();
      await tester.pump();
      await next(tester);
      expect((tester.getRect(nextButton), tester.getRect(skip)), places);
      expect(focus.hasFocus, isTrue);
      await next(tester);
      expect((tester.getRect(nextButton), tester.getRect(skip)), places);
    });
  }

  testWelcome('turning a large phone keeps what was allowed', (tester) async {
    final permissions = FakePermissions()..lacking = [AlertPermission.battery];
    options = AlertOptions(permissions: permissions);
    setView(tester, size: const Size(412, 915));
    await open(tester);
    await next(tester);
    await next(tester);
    permissions.lacking = [];
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text(t.allowed), findsOneWidget);
    tester.view.physicalSize = const Size(915, 412);
    await tester.pumpAndSettle();
    expect(find.text(t.allowed), findsOneWidget);
    tester.view.physicalSize = const Size(412, 915);
    await tester.pumpAndSettle();
    expect(find.text(t.allowed), findsOneWidget);
  });

  testWelcome('turning a large phone keeps the field being typed', (
    tester,
  ) async {
    setView(tester, size: const Size(412, 915));
    await open(tester);
    await tapOn(tester, find.text(t.skipSteps));
    await type(tester, t.email, 'ana@');
    expect(hasFocus(tester, t.email), isTrue);
    tester.view.physicalSize = const Size(915, 412);
    await tester.pumpAndSettle();
    expect(textIn(tester, t.email), 'ana@');
    expect(hasFocus(tester, t.email), isTrue);
    // The keyboard is still up.
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWelcome('back waits for the answer of the sign-in', (tester) async {
    final auth = FakeAuthApi(FakeAccounts(), FakeSessionFile())
      ..answer = Completer();
    await tester.pumpWidget(
      testApp(
        home: WelcomeScreen(
          settings: SettingsRepository(db),
          options: options,
          auth: auth,
          now: DateTime.now,
          emailCodes: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapOn(tester, find.text(t.skipSteps));
    await type(tester, t.email, 'ana@example.com');
    await type(tester, t.password, 'wrong');
    await tapOn(tester, find.text(t.signIn));
    await tapOn(tester, find.text(t.back));
    expect(signIn, findsOneWidget);
    auth.answer!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(ProblemNotice), findsOneWidget);
    await tapOn(tester, find.text(t.back));
    expect(signIn, findsNothing);
  });

  testWelcome('has three steps without a device to set up', (tester) async {
    options = const AlertOptions();
    await open(tester);
    expectStep(tester, 1, 3);
    await next(tester);
    // Nothing alerts there yet.
    expect(find.text(t.welcomeAlerts), findsNothing);
    expect(find.text(t.welcomePlan), findsOneWidget);
    await next(tester);
    expect(signIn, findsOneWidget);
    expectStep(tester, 3, 3);
  });

  testWelcome('is not shown again', (tester) async {
    await open(tester);
    await tapOn(tester, find.text(t.skipSteps));
    await open(tester);
    expect(signIn, findsOneWidget);
    expect(find.byType(StepProgress), findsNothing);
    expect(find.text(t.back), findsNothing);
  });

  testWelcome('is shown again when closed halfway', (tester) async {
    await open(tester);
    await next(tester);
    await open(tester);
    expect(find.text(t.welcomeTitle), findsOneWidget);
  });

  testWelcome('goes straight to the sign-in after signing out', (tester) async {
    // Someone who had the app before it had an introduction.
    account.state.value = const SignedIn(ana);
    await open(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    account.state.value = const SignedOut();
    await tester.pumpAndSettle();
    expect(signIn, findsOneWidget);
    expect(find.byType(StepProgress), findsNothing);
  });

  testWelcome('goes back one thing at a time from a code', (tester) async {
    await open(tester);
    await tapOn(tester, find.text(t.skipSteps));
    await tapOn(tester, find.text(t.createAnAccount));
    expect(find.text(t.createAccountTitle), findsOneWidget);
    await systemBack(tester);
    expect(find.text(t.createAccountTitle), findsNothing);
    expect(signIn, findsOneWidget);
    await systemBack(tester);
    expect(signIn, findsNothing);
    expect(find.text(t.welcomeTitle), findsOneWidget);
  });

  testWelcome('the back of the system goes back a step', (tester) async {
    await open(tester);
    await next(tester);
    await next(tester);
    await systemBack(tester);
    expectStep(tester, 2, 4);
    await systemBack(tester);
    expectStep(tester, 1, 4);
  });

  for (final reads in [false, true]) {
    testWelcome(
      reads
          ? 'goes on when it cannot be saved that it was seen'
          : 'shows the sign-in when the choice cannot be read',
      (tester) async {
        await tester.pumpWidget(
          testApp(
            home: WelcomeScreen(
              settings: _BrokenSettings(db, reads: reads),
              options: options,
              auth: FakeAuthApi(FakeAccounts(), FakeSessionFile()),
              now: DateTime.now,
              emailCodes: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (reads) await tapOn(tester, find.text(t.skipSteps));
        expect(signIn, findsOneWidget);
      },
    );
  }

  for (final (size, textScale, locale) in inEveryLanguage(const [
    (Size(320, 568), 2),
    (Size(390, 844), 1),
    (Size(1200, 800), 1),
  ])) {
    for (final style in PatronStyle.values) {
      testWidgets('fits $size with text at $textScale in $locale with '
          '${style.name}', (tester) async {
        final texts = textsIn('$locale');
        setView(tester, size: size, textScale: textScale);
        tester.platformDispatcher.localesTestValue = [locale];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final semantics = tester.ensureSemantics();
        options = AlertOptions(
          permissions: FakePermissions()..lacking = [...AlertPermission.values],
          autostart: FakeAutostart(),
        );
        await tester.runAsync(() => SettingsRepository(db).setStyle(style));
        await open(tester);
        for (var step = 1; step < 4; step++) {
          expectStep(tester, step, 4);
          await expectFits(tester);
          await tapOn(tester, find.text(texts.next));
        }
        expect(signIn, findsOneWidget);
        await expectFits(tester);
        semantics.dispose();
        await closeApp(tester);
      });
    }
  }
}
