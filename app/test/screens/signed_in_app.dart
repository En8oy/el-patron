import 'dart:async';

import 'package:el_patron/account/account.dart';
import 'package:el_patron/alerts/alert_device.dart';
import 'package:el_patron/alerts/alert_options.dart';
import 'package:el_patron/alerts/android_alerts.dart';
import 'package:el_patron/app.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/device/app_window.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/home_screen.dart';
import 'package:el_patron/screens/supervision_screen.dart';
import 'package:el_patron/sync/sync_runner.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../account/fake_auth_api.dart';
import '../components/harness.dart';

const ana = Person(id: 'ana', email: 'ana@example.com');

/// A sync whose [status] the test sets.
class FakeSync implements SyncRunner {
  @override
  final ValueNotifier<SyncStatus> status = ValueNotifier(const Synced(null));

  /// How many times the person asked to sync.
  int asked = 0;

  @override
  void start() {}

  @override
  Future<void> syncNow() async => asked++;

  @override
  Future<void> stop() async {}
}

/// An account without a server, whose [state] the test sets.
class FakeAccount implements Account {
  FakeAccount({AccountState state = const SignedIn(ana), this.hasServer = true})
    : state = ValueNotifier(state);

  @override
  final ValueNotifier<AccountState> state;

  @override
  final bool hasServer;

  @override
  final FakeSync sync = FakeSync();

  @override
  late final AuthApi auth = FakeAuthApi(FakeAccounts(), FakeSessionFile());

  /// What [tryToEmpty] finds left to send.
  int pending = 0;

  /// Thrown by [signOut] and [deleteAccount], while it is not null.
  Object? failure;

  /// While it is not null, [signOut] and [deleteAccount] wait for it.
  Completer<void>? answer;

  /// What was asked of the account, by name.
  final asked = <String>[];

  /// What [open] throws, while it is not null.
  Object? openingFailure;

  @override
  Future<void> open() async {
    if (openingFailure case final failure?) throw failure;
  }

  /// While it is not null, [tryToEmpty] waits for it.
  Completer<void>? emptying;

  @override
  Future<int> tryToEmpty() async {
    asked.add('tryToEmpty');
    await emptying?.future;
    await sync.syncNow();
    return pending;
  }

  Future<void> _leave(String name) async {
    asked.add(name);
    await answer?.future;
    if (failure case final failure?) throw failure;
    state.value = const SignedOut();
  }

  @override
  Future<void> signOut({int? expectedPending}) async {
    if (expectedPending != null && pending > expectedPending) {
      asked.add('signOut refused');
      throw ChangesLeft(pending);
    }
    await _leave('signOut');
  }

  @override
  Future<void> deleteAccount() => _leave('deleteAccount');

  @override
  Future<void> dispose() async {}
}

/// The app on [database] as someone signed in sees it, or as [account] says.
ElPatronApp signedInApp(
  AppDatabase database, {
  DateTime Function() now = DateTime.now,
  Account? account,
  AlertDevice? alerts,
  AndroidAlerts? androidAlerts,
  AppWindow? window,
  AlertOptions alertOptions = const AlertOptions(),
}) => ElPatronApp(
  database: database,
  account: account ?? FakeAccount(),
  now: now,
  alerts: alerts,
  androidAlerts: androidAlerts,
  window: window,
  alertOptions: alertOptions,
);

/// Opens the supervision of [task] and takes it to its end, with the results on
/// the screen.
Future<void> finishSupervision(WidgetTester tester, Task task) async {
  var elapsed = Duration.zero;
  openSupervision(
    tester.element(find.byType(HomeScreen)),
    task,
    elapsed: () => elapsed,
  );
  await tester.pumpAndSettle();
  elapsed = const Duration(hours: 1);
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
  expect(find.text(textsIn('en').close), findsOneWidget);
}
