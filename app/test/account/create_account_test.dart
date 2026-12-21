import 'dart:io';

import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/account/create_account.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/sync/sync_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../sync/supabase_sync_api_test.dart' show storedSession;

/// A PC without internet.
class _Offline extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..connectionFactory = (_, _, _) =>
            throw const SocketException('unreachable');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the app opens without internet with a session to renew', () async {
    SharedPreferences.setMockInitialValues({
      'session': storedSession(
        DateTime.now().subtract(const Duration(days: 30)),
      ),
    });
    HttpOverrides.global = _Offline();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await SyncStore(db).setOwner('person', 'ana@example.com');

    final clock = Stopwatch()..start();
    final account = await createAccount(db);
    await account.open();
    expect(clock.elapsed, lessThan(const Duration(seconds: 5)));
    expect(account.state.value, isA<SignedIn>());
    // The first tries to renew it take some seconds.
    for (var i = 0; account.sync.status.value is Syncing && i < 300; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(account.sync.status.value, isA<WaitingForInternet>());
    expect(account.state.value, isA<SignedIn>());

    await account.signOut();
    expect(account.state.value, const SignedOut());
    final stored = await SharedPreferences.getInstance();
    expect(stored.getString('session'), isNull);
    await account.dispose();
    await Supabase.instance.dispose();
  });
}
