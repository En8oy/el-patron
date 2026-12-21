import 'dart:io';

import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/account/create_account.dart';
import 'package:el_patron/account/google_return.dart';
import 'package:el_patron/account/supabase_auth_api.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/sync/sync_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Response;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    expect(account.hasServer, isTrue);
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

  test('the session of a sign-in is stored for the next opening', () async {
    SharedPreferences.setMockInitialValues({});
    final session = storedSession(DateTime.now().add(const Duration(hours: 1)));
    final network = MockClient(
      (request) async => Response(session, 200, request: request),
    );
    final storage = SharedPreferencesLocalStorage(persistSessionKey: 'session');
    await Supabase.initialize(
      url: 'http://server.test',
      publishableKey: 'key',
      httpClient: network,
      authOptions: FlutterAuthClientOptions(
        localStorage: storage,
        detectSessionInUri: false,
      ),
    );
    final auth = SupabaseAuthApi(
      Supabase.instance.client,
      storage,
      GoogleSignIn(() => throw UnimplementedError(), (_) async => false),
      newSession: (verifiers) => GoTrueClient(
        url: 'http://server.test/auth/v1',
        autoRefreshToken: false,
        httpClient: network,
        asyncStorage: verifiers,
      ),
    );
    await auth.signIn('ana@example.com', 'password');
    await pumpEventQueue();
    final stored = await SharedPreferences.getInstance();
    expect(stored.getString('session'), contains('"refresh_token":"refresh"'));
    await auth.signOut();
    expect(stored.getString('session'), isNull);
    await Supabase.instance.dispose();
  });

  test(
    'a session that cannot be read is removed, and the next one stored',
    () async {
      // It cannot be read as a text.
      SharedPreferences.setMockInitialValues({'session': 5});
      HttpOverrides.global = _Offline();
      addTearDown(() => HttpOverrides.global = null);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await SyncStore(db).setOwner('person', 'ana@example.com');

      for (var opening = 1; opening <= 2; opening++) {
        final account = await createAccount(db);
        await account.open();
        expect(account.state.value, const SessionExpired('ana@example.com'));
        final stored = await SharedPreferences.getInstance();
        expect(stored.get('session'), isNull);
        // It reaches the server, which this PC cannot.
        await expectLater(
          account.auth.signIn('ana@example.com', 'password'),
          _refuses(AuthProblem.offline),
        );
        await account.dispose();
        await Supabase.instance.dispose();
      }
    },
  );

  group('when Supabase cannot start', () {
    late AppDatabase db;
    late Account account;

    Future<void> start() async {
      SharedPreferences.setMockInitialValues({});
      account = await createAccount(
        db,
        startSupabase: (_) async => throw Exception('broken'),
      );
      addTearDown(account.dispose);
      await account.open();
    }

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
    });

    test('the data of the device still opens', () async {
      await SyncStore(db).setOwner('person', 'ana@example.com');
      await start();
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(account.hasServer, isFalse);
    });

    test('nobody can sign in, and it says so', () async {
      await start();
      expect(account.state.value, const SignedOut());
      await expectLater(
        account.auth.signIn('ana@example.com', 'password'),
        _refuses(AuthProblem.unavailable),
      );
      expect(account.state.value, const SignedOut());
    });

    test('a session left to drop is left for the next opening', () async {
      final store = SyncStore(db);
      await store.clearAccount(leaving: 'person');
      await start();
      expect(account.state.value, const SignedOut());
      expect(await store.leaving(), 'person');
    });
  });
}

Matcher _refuses(AuthProblem problem) => throwsA(
  isA<AuthRefused>().having((refused) => refused.problem, 'problem', problem),
);
