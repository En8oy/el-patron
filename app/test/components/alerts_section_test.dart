import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/alerts/alert_content.dart';
import 'package:el_patron/alerts/alert_device.dart';
import 'package:el_patron/alerts/alert_options.dart';
import 'package:el_patron/components/alerts_section.dart';
import 'package:el_patron/components/growing_button.dart';
import 'package:el_patron/components/section_notices.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/device/autostart.dart';
import 'package:el_patron/domain/appearance.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:el_patron/screens/supervision_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../alerts/fake_alert_device.dart';
import '../screens/signed_in_app.dart';
import 'harness.dart';

/// Whether it starts with the session, kept here instead of in a file.
class _FakeAutostart implements Autostart {
  bool on = false;

  /// Whether the file cannot be written.
  bool broken = false;

  @override
  Future<bool> get isOn async => on;

  @override
  Future<void> repair() async {}

  @override
  Future<void> turnOn() => _write(true);

  @override
  Future<void> turnOff() => _write(false);

  Future<void> _write(bool value) async {
    if (broken) throw const FileSystemException('read only');
    on = value;
  }
}

class _FakePermissions implements AlertPermissions {
  var lacking = <AlertPermission>[];
  final opened = <AlertPermission>[];

  @override
  Future<List<AlertPermission>> missing() async => [...lacking];

  @override
  Future<void> open(AlertPermission p) async => opened.add(p);
}

/// Settings whose alerts are read when the test says.
class _UnreadSettings implements SettingsRepository {
  final on = StreamController<bool>();

  @override
  Stream<bool> watchAlertsOn() => on.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _ladder = Task(
  id: 'ladder',
  name: 'Ladder',
  type: TaskType.exercise,
  closing: Closing.optionalNote,
  supervision: Supervision(
    restSeconds: 15,
    parts: [Part(reps: 10, seconds: 40)],
  ),
  usualSchedule: Schedule(
    weekdays: {2},
    frequency: ExactTimes([ClockTime(8, 10)]),
  ),
);

void main() {
  setUpAll(loadStyleFonts);

  late AppDatabase db;
  late SettingsRepository settings;
  late FakeAlertDevice device;
  late FakeAccount account;
  late _FakeAutostart autostart;
  late _FakePermissions permissions;
  late ValueNotifier<bool> cannotNotify;
  late int quits;

  /// What each trial answers: whether its sound played.
  late bool sounds;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    device = FakeAlertDevice();
    account = FakeAccount();
    autostart = _FakeAutostart();
    permissions = _FakePermissions();
    cannotNotify = ValueNotifier(false);
    quits = 0;
    sounds = true;
  });
  tearDown(() => db.close());

  Future<bool> trial(AlertContent content) async {
    await device.cover(content);
    return sounds;
  }

  AlertOptions linux() => AlertOptions(
    trial: trial,
    autostart: autostart,
    quit: () async => quits++,
    cannotNotify: cannotNotify,
  );

  AlertOptions android() =>
      AlertOptions(trial: trial, permissions: permissions);

  AppTexts en() => textsIn('en');

  Future<void> goTo(WidgetTester tester, String section) =>
      tapOn(tester, find.byKey(ValueKey('go to $section')));

  Future<void> open(
    WidgetTester tester, {
    AlertOptions? options,
    bool alerts = true,
    bool settingsOpen = true,
    DateTime Function() now = DateTime.now,
  }) async {
    await tester.pumpWidget(
      signedInApp(
        db,
        now: now,
        account: account,
        alerts: alerts ? device : null,
        alertOptions: options ?? linux(),
      ),
    );
    await tester.pumpAndSettle();
    if (settingsOpen) await goTo(tester, 'settings');
  }

  /// A test on a window that shows the whole app, which it closes at the end.
  void testAlerts(
    String name,
    Future<void> Function(WidgetTester tester) body,
  ) => testWidgets(name, (tester) async {
    setView(tester);
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await body(tester);
    await closeApp(tester);
  });

  final section = find.byType(AlertsSection);

  /// The choice called [name] of the picker with [key].
  Finder choice(String key, String name) =>
      find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(name));

  bool isChosen(WidgetTester tester, String key, String name) => tester
      .widget<ShadToggle>(
        find.ancestor(of: choice(key, name), matching: find.byType(ShadToggle)),
      )
      .value;

  Future<bool> alertsOn(WidgetTester tester) async =>
      (await tester.runAsync(() => settings.watchAlertsOn().first))!;

  Future<void> setOn(WidgetTester tester, bool on) async {
    await tester.runAsync(() => settings.setAlertsOn(on));
    await tester.pumpAndSettle();
  }

  testAlerts('turns alerts off and on', (tester) async {
    await open(tester);
    expect(isChosen(tester, 'alerts on', en().alertsOn), isTrue);
    await tapOn(tester, choice('alerts on', en().alertsOff));
    expect(await alertsOn(tester), isFalse);
    expect(isChosen(tester, 'alerts on', en().alertsOff), isTrue);
    await tapOn(tester, choice('alerts on', en().alertsOn));
    expect(await alertsOn(tester), isTrue);
  });

  testAlerts('a platform without alerts has no section and no notice', (
    tester,
  ) async {
    await setOn(tester, false);
    await open(tester, alerts: false, settingsOpen: false);
    expect(find.text(en().alertsAreOff), findsNothing);
    await goTo(tester, 'settings');
    expect(section, findsNothing);
  });

  testAlerts('shows only the parts that the system has', (tester) async {
    await open(tester, options: const AlertOptions());
    expect(section, findsOneWidget);
    expect(find.text(en().tryAlert), findsNothing);
    expect(find.text(en().startWithSession), findsNothing);
    expect(find.text(en().quitApp), findsNothing);
    expect(find.text(en().appGoesOn), findsNothing);
    expect(find.text(en().xiaomiSteps), findsNothing);
  });

  group('the trial', () {
    Future<void> press(WidgetTester tester) =>
        tapOn(tester, find.text(en().tryAlert));

    Future<void> wait(WidgetTester tester, int seconds) async {
      await tester.pump(Duration(seconds: seconds));
      await tester.pumpAndSettle();
    }

    Future<void> answer(WidgetTester tester, AlertAnswer answer) async {
      device.answer(answer);
      await tester.pumpAndSettle();
    }

    GrowingButton button(WidgetTester tester, String label) =>
        tester.widget<GrowingButton>(find.widgetWithText(GrowingButton, label));

    testAlerts('covers the screen 10 seconds after, once, with the look and '
        'language chosen', (tester) async {
      await tester.runAsync(() async {
        await settings.setStyle(PatronStyle.neon);
        await settings.setLanguage(AppLanguage.spanish);
        await settings.setAppearance(Appearance.dark);
      });
      final es = textsIn('es');
      await open(tester);
      await tapOn(tester, find.text(es.tryAlert));
      expect(button(tester, es.tryAlertComing).onPressed, isNull);
      expect(find.text(es.tryAlert), findsNothing);
      await wait(tester, 9);
      expect(device.covered, isEmpty);
      await wait(tester, 1);
      final content = device.covered.single;
      expect(content.title, es.trialTitle);
      expect(content.message, es.trialMessage);
      expect(content.aim, isNull);
      expect(content.canSnooze, isFalse);
      expect(content.language, AppLanguage.spanish);
      expect(content.look.style, PatronStyle.neon);
      expect(content.brightness, Brightness.dark);
      await answer(tester, AlertAnswer.start);
      expect(button(tester, es.tryAlert).onPressed, isNotNull);
      expect(find.text(es.trialSilent), findsNothing);
      // Nothing is kept of it.
      final log = await tester.runAsync(settings.alertLog);
      expect(log!.toJson(), '{}');
    });

    testAlerts('works with alerts off', (tester) async {
      await setOn(tester, false);
      await open(tester);
      await press(tester);
      await wait(tester, 10);
      expect(device.covered, hasLength(1));
      await answer(tester, AlertAnswer.skip);
    });

    testAlerts('goes on after leaving Settings', (tester) async {
      await open(tester);
      await press(tester);
      await goTo(tester, 'today');
      await wait(tester, 10);
      expect(device.covered, hasLength(1));
      await answer(tester, AlertAnswer.skip);
    });

    testAlerts('goes on when a notice appears above the section', (
      tester,
    ) async {
      await open(tester);
      await press(tester);
      account.state.value = const SessionExpired('ana@example.com');
      await tester.pumpAndSettle();
      expect(find.text(en().tryAlertComing), findsOneWidget);
      await wait(tester, 10);
      expect(device.covered, hasLength(1));
      await answer(tester, AlertAnswer.skip);
    });

    testAlerts('is cancelled by signing out', (tester) async {
      await open(tester);
      await press(tester);
      account.state.value = const SignedOut();
      await tester.pumpAndSettle();
      await wait(tester, 10);
      expect(device.covered, isEmpty);
    });

    testAlerts('says that an alert is already showing', (tester) async {
      await open(tester);
      await press(tester);
      unawaited(
        device.cover(
          trialContent(
            texts: en(),
            now: DateTime(2026),
            look: const Look(),
            brightness: Brightness.light,
          ),
        ),
      );
      await wait(tester, 10);
      expect(find.text(en().alertAlreadyShowing), findsOneWidget);
      expect(button(tester, en().tryAlert).onPressed, isNotNull);
      await answer(tester, AlertAnswer.skip);
      // The next one does not say it any more.
      await press(tester);
      expect(find.text(en().alertAlreadyShowing), findsNothing);
      await wait(tester, 10);
      await answer(tester, AlertAnswer.skip);
    });

    testAlerts('says after it that the sound could not play', (tester) async {
      sounds = false;
      await open(tester);
      await press(tester);
      await wait(tester, 10);
      expect(find.text(en().trialSilent), findsNothing);
      await answer(tester, AlertAnswer.skip);
      expect(find.text(en().trialSilent), findsOneWidget);
      sounds = true;
      await press(tester);
      expect(find.text(en().trialSilent), findsNothing);
      await wait(tester, 10);
      await answer(tester, AlertAnswer.skip);
      expect(find.text(en().trialSilent), findsNothing);
    });

    /// Presses twice before the button is drawn again.
    Future<void> pressTwice(WidgetTester tester) async {
      final button = find.text(en().tryAlert);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    testAlerts('comes once when pressed twice before it is drawn again', (
      tester,
    ) async {
      await open(tester);
      await pressTwice(tester);
      await wait(tester, 10);
      expect(device.covered, hasLength(1));
      expect(find.text(en().alertAlreadyShowing), findsNothing);
      await answer(tester, AlertAnswer.skip);
    });

    testAlerts('pressed twice, is cancelled by signing out too', (
      tester,
    ) async {
      await open(tester);
      await pressTwice(tester);
      account.state.value = const SignedOut();
      await tester.pumpAndSettle();
      await wait(tester, 10);
      expect(tester.takeException(), isNull);
      expect(device.covered, isEmpty);
    });

    testAlerts('says that it could not be shown, and can be pressed again', (
      tester,
    ) async {
      await open(
        tester,
        options: AlertOptions(
          trial: (_) async => throw PlatformException(code: 'store'),
        ),
      );
      await press(tester);
      await wait(tester, 10);
      expect(tester.takeException(), isNull);
      expect(find.text(en().trialNotShown), findsOneWidget);
      expect(button(tester, en().tryAlert).onPressed, isNotNull);
      await press(tester);
      expect(find.text(en().trialNotShown), findsNothing);
      await wait(tester, 10);
    });

    testAlerts('is cancelled when a supervision starts', (tester) async {
      await open(tester);
      await press(tester);
      openSupervision(tester.element(section), _ladder);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await wait(tester, 10);
      expect(device.covered, isEmpty);
      await tapOn(tester, find.text(en().leave));
      await tapOn(tester, find.text(en().leave).last);
      expect(button(tester, en().tryAlert).onPressed, isNotNull);
      await wait(tester, 10);
      expect(device.covered, isEmpty);
    });

    group('where the system waits by itself', () {
      late List<AlertContent> asked;
      setUp(() => asked = []);

      AlertOptions waits({Object? failure}) => AlertOptions(
        trial: (content) async {
          asked.add(content);
          if (failure != null) throw failure;
          return true;
        },
        systemWaits: true,
      );

      testAlerts('is asked at once, and the button stays busy for the wait', (
        tester,
      ) async {
        final now = DateTime(2026, 12, 22, 8);
        await open(tester, options: waits(), now: () => now);
        await press(tester);
        expect(asked.single.at, now.add(const Duration(seconds: 10)));
        expect(button(tester, en().tryAlertComing).onPressed, isNull);
        await goTo(tester, 'today');
        await wait(tester, 9);
        await goTo(tester, 'settings');
        expect(button(tester, en().tryAlertComing).onPressed, isNull);
        await wait(tester, 1);
        expect(button(tester, en().tryAlert).onPressed, isNotNull);
        expect(asked, hasLength(1));
      });

      testAlerts('says at once that an alert is already showing', (
        tester,
      ) async {
        await open(tester, options: waits(failure: StateError('showing')));
        await press(tester);
        expect(find.text(en().alertAlreadyShowing), findsOneWidget);
        expect(button(tester, en().tryAlert).onPressed, isNotNull);
      });
    });

    test('the sound it cannot play is named as README does', () {
      for (final language in ['en', 'es']) {
        expect(
          textsIn(language).trialSilent,
          allOf(
            contains('gstreamer1.0-plugins-good'),
            contains('gst-plugins-good'),
          ),
        );
      }
    });
  });

  group('on Linux', () {
    testAlerts('starts with the session when the person says so', (
      tester,
    ) async {
      await open(tester);
      expect(isChosen(tester, 'autostart', en().no), isTrue);
      await tapOn(tester, choice('autostart', en().yes));
      expect(autostart.on, isTrue);
      expect(isChosen(tester, 'autostart', en().yes), isTrue);
      await tapOn(tester, choice('autostart', en().no));
      expect(autostart.on, isFalse);
      expect(isChosen(tester, 'autostart', en().no), isTrue);
    });

    testAlerts('reads the file again each time the section appears', (
      tester,
    ) async {
      autostart.on = true;
      await open(tester);
      expect(isChosen(tester, 'autostart', en().yes), isTrue);
      await goTo(tester, 'today');
      // Deleted by hand.
      autostart.on = false;
      await goTo(tester, 'settings');
      expect(isChosen(tester, 'autostart', en().no), isTrue);
      autostart.on = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(isChosen(tester, 'autostart', en().yes), isTrue);
    });

    testAlerts('says when starting with the session cannot be saved', (
      tester,
    ) async {
      autostart.broken = true;
      await open(tester);
      await tapOn(tester, choice('autostart', en().yes));
      expect(find.text(en().autostartNotSaved), findsOneWidget);
      expect(isChosen(tester, 'autostart', en().no), isTrue);
      await tapOn(tester, find.bySemanticsLabel(en().close));
    });

    testAlerts('says that the app goes on only while alerts are on, and '
        'quits at once', (tester) async {
      await open(tester);
      expect(find.text(en().appGoesOn), findsOneWidget);
      await setOn(tester, false);
      expect(find.text(en().appGoesOn), findsNothing);
      await tapOn(tester, find.text(en().quitApp));
      expect(quits, 1);
    });
  });

  group('the permissions of Android', () {
    testAlerts('lists the missing ones, each with a button, and the steps of '
        'Xiaomi', (tester) async {
      permissions.lacking = [...AlertPermission.values];
      await open(tester, options: android());
      final names = [
        en().permissionNotifications,
        en().permissionFullScreen,
        en().permissionOverlay,
        en().permissionBattery,
        en().permissionExactAlarms,
      ];
      for (final (i, permission) in AlertPermission.values.indexed) {
        expect(find.text(names[i]), findsOneWidget);
        await tapOn(
          tester,
          find.widgetWithText(GrowingButton, en().fixPermission).at(i),
        );
        expect(permissions.opened.last, permission);
      }
      expect(find.text(en().xiaomiSteps), findsOneWidget);
    });

    testAlerts('reads them again when the app comes back', (tester) async {
      permissions.lacking = [AlertPermission.battery];
      await open(tester, options: android());
      expect(find.text(en().permissionBattery), findsOneWidget);
      permissions.lacking = [];
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text(en().permissionBattery), findsNothing);
      expect(find.text(en().fixPermission), findsNothing);
      // No app can check them.
      expect(find.text(en().xiaomiSteps), findsOneWidget);
    });
  });

  group('the notice of Today', () {
    testAlerts('says that alerts are off, and leads to Settings', (
      tester,
    ) async {
      await open(tester, settingsOpen: false);
      expect(find.text(en().alertsAreOff), findsNothing);
      await setOn(tester, false);
      expect(find.text(en().alertsAreOff), findsOneWidget);
      await tapOn(tester, find.text(en().openSettings));
      expect(section, findsOneWidget);
      // Only Today says it.
      expect(find.text(en().alertsAreOff), findsNothing);
      await setOn(tester, true);
      await goTo(tester, 'today');
      expect(find.text(en().alertsAreOff), findsNothing);
    });

    testAlerts('says that alerts can fail while a permission is missing', (
      tester,
    ) async {
      permissions.lacking = [AlertPermission.overlay];
      await open(tester, options: android(), settingsOpen: false);
      expect(find.text(en().alertsCanFail), findsOneWidget);
      permissions.lacking = [];
      await goTo(tester, 'settings');
      await goTo(tester, 'today');
      expect(find.text(en().alertsCanFail), findsNothing);
    });

    testAlerts('says that notifications are not shown while that lasts, also '
        'in Settings', (tester) async {
      final notice = find.text(en().alertsCannotNotify);
      await open(tester, settingsOpen: false);
      expect(notice, findsNothing);
      cannotNotify.value = true;
      await tester.pumpAndSettle();
      expect(notice, findsOneWidget);
      await tapOn(tester, find.text(en().openSettings));
      expect(section, findsOneWidget);
      expect(notice, findsOneWidget);
      cannotNotify.value = false;
      await tester.pumpAndSettle();
      expect(notice, findsNothing);
      await goTo(tester, 'today');
      expect(notice, findsNothing);

      // Only that they are off matters then.
      cannotNotify.value = true;
      await setOn(tester, false);
      expect(notice, findsNothing);
      expect(find.text(en().alertsAreOff), findsOneWidget);
    });
  });

  group('the notice, before the choice is read', () {
    late _UnreadSettings unread;

    Future<void> openNotices(WidgetTester tester) async {
      unread = _UnreadSettings();
      permissions.lacking = [AlertPermission.overlay];
      await tester.pumpWidget(
        testApp(
          home: AlertsNotices(
            settings: unread,
            permissions: permissions,
            onOpenSettings: () {},
            child: Builder(
              builder: (context) =>
                  Column(children: SectionNotices.of(context)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('says nothing, and then only that alerts are off', (
      tester,
    ) async {
      await openNotices(tester);
      expect(find.text(en().alertsCanFail), findsNothing);
      unread.on.add(false);
      await tester.pumpAndSettle();
      expect(find.text(en().alertsCanFail), findsNothing);
      expect(find.text(en().alertsAreOff), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('keeps that of the permissions when it cannot be read', (
      tester,
    ) async {
      await openNotices(tester);
      unread.on.addError(Exception('no table'));
      await tester.pumpAndSettle();
      expect(find.text(en().alertsCanFail), findsOneWidget);
      await closeApp(tester);
    });
  });

  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 2.0),
  ])) {
    for (final style in PatronStyle.values) {
      testWidgets('fits ${size.width} px and $textScale text in $locale with '
          '${style.name}', (tester) async {
        setView(tester, size: size, textScale: textScale);
        tester.platformDispatcher.localesTestValue = [locale];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final semantics = tester.ensureSemantics();
        await tester.runAsync(() => settings.setStyle(style));
        final t = textsIn('$locale');
        sounds = false;
        cannotNotify.value = true;
        permissions.lacking = [...AlertPermission.values];
        // Every part at once, which no system has.
        await open(
          tester,
          options: AlertOptions(
            trial: trial,
            autostart: autostart,
            quit: () async {},
            permissions: permissions,
            cannotNotify: cannotNotify,
          ),
        );
        await tapOn(tester, find.text(t.tryAlert));
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();
        device.answer(AlertAnswer.skip);
        await tester.pumpAndSettle();
        expect(find.text(t.trialSilent), findsOneWidget);
        await expectFits(tester);
        await goTo(tester, 'today');
        expect(find.text(t.alertsCanFail), findsOneWidget);
        expect(find.text(t.alertsCannotNotify), findsOneWidget);
        await expectFits(tester);
        await setOn(tester, false);
        expect(find.text(t.alertsAreOff), findsOneWidget);
        await expectFits(tester);
        await closeApp(tester);
        semantics.dispose();
      });
    }
  }
}
