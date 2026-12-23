import 'package:el_patron/alerts/alert_options.dart';
import 'package:el_patron/components/device_setup.dart';
import 'package:el_patron/domain/look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../alerts/fake_alert_options.dart';
import 'harness.dart';

void main() {
  setUpAll(loadStyleFonts);

  late FakePermissions permissions;
  late FakeAutostart autostart;

  setUp(() {
    permissions = FakePermissions();
    autostart = FakeAutostart();
  });

  Future<void> open(
    WidgetTester tester,
    AlertOptions options, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Locale locale = const Locale('en'),
    PatronStyle style = PatronStyle.comic,
  }) async {
    setView(tester, size: size, textScale: textScale);
    await tester.pumpWidget(
      testApp(
        locale: locale,
        look: Look(style: style),
        home: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: DeviceSetup(options: options),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// As when the person comes back from the settings of the system.
  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  final t = textsIn('en');

  testWidgets('lists only what is missing', (tester) async {
    permissions.lacking = [
      AlertPermission.notifications,
      AlertPermission.battery,
    ];
    await open(tester, AlertOptions(permissions: permissions));
    expect(find.text(t.whyNotifications), findsOneWidget);
    expect(find.text(t.whyBattery), findsOneWidget);
    expect(find.text(t.whyOverlay), findsNothing);
    expect(find.text(t.allow), findsNWidgets(2));
    expect(find.text(t.nothingToAllow), findsNothing);
    expect(find.text(t.xiaomiSteps), findsOneWidget);
    expect(find.text(t.startWithSession), findsNothing);
  });

  testWidgets('marks a permission once given', (tester) async {
    permissions.lacking = [
      AlertPermission.notifications,
      AlertPermission.battery,
    ];
    await open(tester, AlertOptions(permissions: permissions));
    await tapOn(tester, find.text(t.allow).first);
    expect(permissions.opened, [AlertPermission.notifications]);
    permissions.lacking = [AlertPermission.battery];
    await comeBack(tester);
    expect(find.text(t.whyNotifications), findsOneWidget);
    expect(find.text(t.allowed), findsOneWidget);
    expect(find.text(t.allow), findsOneWidget);
  });

  testWidgets('keeps one that was denied', (tester) async {
    permissions.lacking = [AlertPermission.overlay];
    await open(tester, AlertOptions(permissions: permissions));
    await tapOn(tester, find.text(t.allow));
    await comeBack(tester);
    expect(find.text(t.allowed), findsNothing);
    await tapOn(tester, find.text(t.allow));
    expect(permissions.opened, [
      AlertPermission.overlay,
      AlertPermission.overlay,
    ]);
  });

  testWidgets('says so when nothing is missing', (tester) async {
    await open(tester, AlertOptions(permissions: permissions));
    expect(find.text(t.nothingToAllow), findsOneWidget);
    expect(find.text(t.allow), findsNothing);
  });

  testWidgets('goes on when they cannot be read', (tester) async {
    permissions.unreadable = true;
    await open(tester, AlertOptions(permissions: permissions));
    expect(find.text(t.permissionsNotRead), findsOneWidget);
    expect(find.text(t.nothingToAllow), findsNothing);

    permissions
      ..unreadable = false
      ..lacking = [AlertPermission.battery];
    await comeBack(tester);
    expect(find.text(t.permissionsNotRead), findsNothing);
    expect(find.text(t.allow), findsOneWidget);
  });

  testWidgets('starts with the session on Linux', (tester) async {
    await open(tester, AlertOptions(autostart: autostart));
    expect(find.text(t.xiaomiSteps), findsNothing);
    expect(find.text(t.nothingToAllow), findsNothing);
    expect(find.text(t.whyStartWithSession), findsOneWidget);
    await tapOn(tester, find.text(t.yes));
    expect(autostart.on, isTrue);
    final yes = find.ancestor(
      of: find.text(t.yes),
      matching: find.byType(ShadToggle),
    );
    expect(tester.widget<ShadToggle>(yes).value, isTrue);
    await tapOn(tester, find.text(t.no));
    expect(autostart.on, isFalse);
  });

  testWidgets('says so when the start with the session is not saved', (
    tester,
  ) async {
    autostart.broken = true;
    await open(tester, AlertOptions(autostart: autostart));
    await tapOn(tester, find.text(t.yes));
    expect(find.text(t.autostartNotSaved), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('is not needed without permissions or autostart', () {
    expect(DeviceSetup.isNeeded(const AlertOptions()), isFalse);
    expect(DeviceSetup.isNeeded(AlertOptions(autostart: autostart)), isTrue);
    expect(
      DeviceSetup.isNeeded(AlertOptions(permissions: permissions)),
      isTrue,
    );
  });

  for (final (size, textScale, locale) in inEveryLanguage(const [
    (Size(320, 568), 2),
    (Size(390, 844), 1),
  ])) {
    for (final style in PatronStyle.values) {
      testWidgets('fits $size with text at $textScale in $locale with '
          '${style.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        permissions.lacking = [...AlertPermission.values];
        await open(
          tester,
          AlertOptions(permissions: permissions, autostart: autostart),
          size: size,
          textScale: textScale,
          locale: locale,
          style: style,
        );
        await expectReachableControls(tester);
        semantics.dispose();
      });
    }
  }
}
