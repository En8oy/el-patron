@Tags(['server'])
library;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/account/google_return.dart';
import 'package:el_patron/account/supabase_auth_api.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/repair.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/id.dart';
import 'package:el_patron/sync/supabase_sync_api.dart';
import 'package:el_patron/sync/sync_runner.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show EmptyLocalStorage, SupabaseClient;

import '../sync/device.dart' show task;
import 'local_server.dart' show LocalServer;

/// The binding without its fake network.
class _Binding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

/// The account of the app on a new device, joined as the app does.
class _Device {
  _Device(LocalServer server, String email)
    : client = server.newDevice(email),
      db = AppDatabase(NativeDatabase.memory()) {
    store = SyncStore(db);
    account = Account(
      SupabaseAuthApi(
        client,
        const EmptyLocalStorage(),
        GoogleSignIn(() => throw UnimplementedError(), (_) async => false),
        newSession: server.newSession,
      ),
      store,
      SyncRunner(
        store,
        SupabaseSyncApi(client, owner: store.owner),
        repair: Repair(db).run,
      ),
    );
    addTearDown(() async {
      await account.dispose();
      await db.close();
    });
  }

  final SupabaseClient client;
  final AppDatabase db;
  late final SyncStore store;
  late final Account account;
  late final tasks = TaskRepository(db);
}

void main() {
  _Binding();
  WidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late LocalServer server;
  setUpAll(() async => server = await LocalServer.find());

  late String email;
  setUp(() => email = '${newId()}@example.com');

  Future<_Device> newDevice([String? of]) async {
    final device = _Device(server, of ?? email);
    await device.account.open();
    expect(device.account.state.value, const SignedOut());
    return device;
  }

  Matcher refuses(AuthProblem problem) =>
      throwsA(isA<AuthRefused>().having((e) => e.problem, 'problem', problem));

  /// Someone new, with a device where they confirmed their email.
  Future<_Device> signUp() async {
    final device = await newDevice();
    await device.account.auth.signUp(email, 'password');
    await device.account.auth.confirmSignUp(email, await server.codeFor(email));
    expect(device.account.state.value, isA<SignedIn>());
    return device;
  }

  test('sign up and confirm, with a wrong code first', () async {
    final device = await newDevice();
    await device.tasks.save(task('before'));
    final auth = device.account.auth;
    await auth.signUp(' $email ', 'password');
    expect(device.account.state.value, const SignedOut());
    await expectLater(
      auth.signIn(email, 'password'),
      refuses(AuthProblem.notConfirmed),
    );
    // Only to who knows the password.
    await expectLater(
      auth.signIn(email, 'other password'),
      refuses(AuthProblem.wrongPassword),
    );

    final sent = (await server.emailsTo(email)).single;
    expect(sent.subject, contains('El Patrón'));
    expect(sent.body, contains('Type this code'));
    expect(sent.body, contains('Escribe este código'));
    expect(sent.body, isNot(contains('href')));
    final code = await server.codeFor(email);
    final wrong = code == '000000' ? '111111' : '000000';
    await expectLater(
      auth.confirmSignUp(email, wrong),
      refuses(AuthProblem.wrongCode),
    );
    await expectLater(
      auth.confirmSignUp(email, ''),
      refuses(AuthProblem.wrongCode),
    );
    expect(device.account.state.value, const SignedOut());

    await auth.confirmSignUp(email, code);
    final state = device.account.state.value as SignedIn;
    expect(state.person.email, email);
    expect(await device.store.owner(), state.person.id);
    expect(await device.account.tryToEmpty(), 0);

    final other = await newDevice();
    await other.account.auth.signIn(email, 'password');
    await other.account.sync.syncNow();
    expect((await other.tasks.watchAll().first).single.id, 'before');
  });

  test('sign up twice at once ends with the last password', () async {
    final device = await newDevice();
    final auth = device.account.auth;
    await auth.signUp(email, 'password 1');
    await auth.signUp(email, 'password 2');
    expect(await server.emailsTo(email), hasLength(1));
    await auth.confirmSignUp(email, await server.codeFor(email));
    await device.account.signOut();
    await auth.signIn(email, 'password 2');
    expect(device.account.state.value, isA<SignedIn>());
  });

  test('recover and sign in with the new password', () async {
    final first = await signUp();
    final device = await newDevice();
    final auth = device.account.auth;
    await auth.sendRecovery(email);
    // Asking again at once does not tell that the account exists.
    await auth.sendRecovery(email);
    final emails = await server.emailsTo(email);
    expect(emails, hasLength(2));
    expect(emails.first.body, contains('new password'));
    expect(emails.first.body, contains('contraseña nueva'));
    expect(emails.first.body, isNot(contains('href')));

    await auth.recover(email, await server.codeFor(email), 'new password');
    expect(device.account.state.value, isA<SignedIn>());
    await device.account.signOut();
    await expectLater(
      auth.signIn(email, 'password'),
      refuses(AuthProblem.wrongPassword),
    );
    await auth.signIn(email, 'new password');
    expect(device.account.state.value, isA<SignedIn>());
    expect(first.account.state.value, isNot(const SignedOut()));
  });

  test('sign up with an address that exists sends nothing', () async {
    final first = await signUp();
    final device = await newDevice();
    await device.account.auth.signUp(email, 'another password');
    expect(device.account.state.value, const SignedOut());
    expect(await server.emailsTo(email), hasLength(1));
    await first.account.signOut();
    await first.account.auth.signIn(email, 'password');
  });

  test('an address without an account is not told', () async {
    final device = await newDevice();
    await device.account.auth.sendRecovery(email);
    await device.account.auth.resendSignUp(email);
    await expectLater(
      device.account.auth.recover(email, '123456', 'password'),
      refuses(AuthProblem.wrongCode),
    );
    expect(await server.emailsTo(email), isEmpty);
  });

  test('what the server says of a wrong email and a long password', () async {
    final device = await newDevice();
    await expectLater(
      device.account.auth.signUp('ana', 'password'),
      refuses(AuthProblem.invalidEmail),
    );
    await expectLater(
      device.account.auth.signUp(email, 'password' * 10),
      refuses(AuthProblem.weakPassword),
    );
  });

  test('signing out keeps the other devices signed in', () async {
    final first = await signUp();
    await first.tasks.save(task('t'));
    final other = await newDevice();
    await other.account.auth.signIn(email, 'password');
    await first.account.signOut();
    expect(await first.tasks.watchAll().first, isEmpty);
    await other.client.auth.refreshSession();
    expect(await other.account.tryToEmpty(), 0);
    expect(other.account.state.value, isA<SignedIn>());
  });

  test(
    'delete the account, which ends the session of another device',
    () async {
      final first = await signUp();
      await first.tasks.save(task('t'));
      expect(await first.account.tryToEmpty(), 0);
      final other = await newDevice();
      await other.account.auth.signIn(email, 'password');
      await other.account.sync.syncNow();

      await first.account.deleteAccount();
      expect(first.account.state.value, const SignedOut());
      expect(await first.tasks.watchAll().first, isEmpty);
      expect(await server.hasAccount(email), isFalse);

      // Its token still looks right: the sync finds out.
      await other.account.sync.syncNow();
      for (
        var i = 0;
        other.account.state.value is! SessionExpired && i < 100;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(other.account.state.value, SessionExpired(email));
      expect(await other.tasks.watchAll().first, hasLength(1));
    },
  );

  test('the server lets the browser come back only to the app', () async {
    await signUp();
    final back = [
      for (final port in LoopbackDoor.ports)
        'http://localhost:$port/sign-in?state=0123456789abcdef',
      '${LinkDoor.address}?state=0123456789abcdef',
    ];
    for (final address in back) {
      expect(await server.returnAddress(email, address), address);
    }
    expect(
      await server.returnAddress(email, 'https://other.test/sign-in?state=0'),
      'http://localhost:47821/sign-in',
    );
  });
}
