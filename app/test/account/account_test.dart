import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/sync/sync_api.dart';
import 'package:el_patron/sync/sync_runner.dart';
import 'package:flutter_test/flutter_test.dart';

import '../sync/device.dart' show evenings, task;
import '../sync/fake_sync_api.dart';
import 'fake_auth_api.dart';

/// The server of the sync, with the rows of each account apart.
class _Server implements SyncApi {
  _Server(this._auth, this._ofPerson);

  final FakeAuthApi _auth;
  final Map<String, FakeServer> _ofPerson;

  SyncFailure? failure;

  /// Run while a request is on its way back.
  Future<void> Function()? onAnswer;

  FakeSyncApi _open() {
    if (failure case final failure?) throw failure;
    final person = _auth.person;
    if (person == null) throw const SessionEnded();
    if (!_auth.accounts.has(person)) throw const AccountDeleted();
    return FakeSyncApi(_ofPerson.putIfAbsent(person.id, FakeServer.new));
  }

  @override
  Future<Pulled> pull(int since) async {
    final page = await _open().pull(since);
    await onAnswer?.call();
    return page;
  }

  @override
  Future<SyncRows> push(SyncRows changes) async {
    final kept = await _open().push(changes);
    await onAnswer?.call();
    return kept;
  }

  @override
  Stream<void> get changes => const Stream.empty();
}

/// Counts the steps of the account that write.
class _Store extends SyncStore {
  _Store(super.db);

  Future<void> Function()? onStep;

  /// Thrown instead of reading the owner, while it is not null.
  Object? failure;

  @override
  Future<String?> owner() async {
    if (failure case final failure?) throw failure;
    return super.owner();
  }

  @override
  Future<void> setOwner(String userId, String email) async {
    await onStep?.call();
    await super.setOwner(userId, email);
  }

  @override
  Future<void> clearAccount({String? leaving}) async {
    await onStep?.call();
    await super.clearAccount(leaving: leaving);
  }

  @override
  Future<void> forgetLeaving() async {
    await onStep?.call();
    await super.forgetLeaving();
  }

  @override
  Future<void> setDeleting(bool value) async {
    await onStep?.call();
    await super.setDeleting(value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // What outlives the app.
  late AppDatabase db;
  late FakeSessionFile file;
  late FakeAccounts accounts;
  late Map<String, FakeServer> servers;

  // The app that is open.
  late FakeAuthApi auth;
  late _Store store;
  late _Server server;
  late Account account;
  late TaskRepository tasks;

  /// Opens the app on the device, as after closing it.
  void launch() {
    auth = FakeAuthApi(accounts, file);
    store = _Store(db);
    server = _Server(auth, servers);
    account = Account(
      auth,
      store,
      SyncRunner(store, server, settle: const Duration(milliseconds: 5)),
    );
    tasks = TaskRepository(db);
    addTearDown(account.sync.stop);
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    file = FakeSessionFile();
    accounts = FakeAccounts();
    servers = {};
    launch();
  });

  Future<void> until(bool Function() isTrue) async {
    for (var i = 0; !isTrue(); i++) {
      if (i > 1000) fail('It never happened');
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  Future<void> untilSynced() => until(
    () => switch (account.sync.status.value) {
      Synced(at: _?) => true,
      _ => false,
    },
  );

  Future<int> rowsHere() async {
    var count = await store.pending();
    for (final table in SyncStore.syncedTables) {
      final rows = await db.customSelect('SELECT id FROM $table').get();
      count += rows.length;
    }
    return count;
  }

  Matcher refuses(AuthProblem problem) =>
      throwsA(isA<AuthRefused>().having((e) => e.problem, 'problem', problem));

  /// Ana, signed in with everything synced.
  Future<Person> withAna() async {
    final ana = accounts.create('ana@example.com');
    await account.open();
    await account.auth.signIn('ana@example.com', 'password');
    await tasks.save(task('of-ana', usual: evenings));
    await RoutineRepository(db).save(
      Routine(
        id: 'r',
        name: 'Plan',
        entries: [RoutineEntry(id: 'e', task: task('of-ana'))],
      ),
    );
    expect(await account.tryToEmpty(), 0);
    return ana;
  }

  group('open', () {
    test('without an owner is signed out, and nothing syncs', () async {
      await account.open();
      expect(account.state.value, const SignedOut());
      expect(account.sync.status.value, const Synced(null));
    });

    test('with its session needs no internet', () async {
      final ana = await withAna();
      await account.sync.stop();
      launch();
      server.failure = const Offline();
      await account.open();
      expect(account.state.value, SignedIn(ana));
      await until(() => account.sync.status.value is WaitingForInternet);
      expect(account.state.value, SignedIn(ana));
    });

    test('with an owner without a session has to sign in again', () async {
      await withAna();
      await account.sync.stop();
      file.person = null;
      launch();
      await account.open();
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(account.sync.status.value, const Synced(null));
      expect(await rowsHere(), isNonZero);
    });

    test('can be tried again after a failure', () async {
      final ana = await withAna();
      await account.sync.stop();
      launch();
      store.failure = StateError('broken');
      await expectLater(account.open(), throwsStateError);
      store.failure = null;
      await account.open();
      expect(account.state.value, SignedIn(ana));
      auth.change(null);
      await until(() => account.state.value is SessionExpired);
    });

    test('takes the owner when the app closed before storing it', () async {
      final ana = accounts.create('ana@example.com');
      await tasks.save(task('before'));
      file.person = ana;
      launch();
      await account.open();
      expect(account.state.value, SignedIn(ana));
      expect(await store.owner(), ana.id);
      await untilSynced();
      expect(servers[ana.id]!.row('tasks', 'before'), isNotNull);
    });

    test('drops the session of someone who is not the owner', () async {
      await withAna();
      await account.sync.stop();
      final eva = accounts.create('eva@example.com');
      file.person = eva;
      launch();
      await account.open();
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(file.person, isNull);
      expect(servers[eva.id], isNull);
    });
  });

  group('signing in', () {
    test(
      'the first person owns the data of the device, and it syncs',
      () async {
        await tasks.save(task('before'));
        final ana = accounts.create('ana@example.com');
        await account.open();
        await account.auth.signIn('ana@example.com', 'password');
        expect(account.state.value, SignedIn(ana));
        expect(await store.owner(), ana.id);
        expect(await store.ownerEmail(), 'ana@example.com');
        await untilSynced();
        expect(servers[ana.id]!.row('tasks', 'before'), isNotNull);
      },
    );

    test('with a new account', () async {
      await account.open();
      await account.auth.signUp('ana@example.com', 'password');
      expect(account.state.value, const SignedOut());
      await expectLater(
        account.auth.confirmSignUp('ana@example.com', '000000'),
        refuses(AuthProblem.wrongCode),
      );
      expect(account.state.value, const SignedOut());
      await account.auth.confirmSignUp('ana@example.com', FakeAuthApi.code);
      expect(account.state.value, isA<SignedIn>());
    });

    test('a failure changes nothing', () async {
      await account.open();
      await expectLater(
        account.auth.signIn('ana@example.com', 'password'),
        refuses(AuthProblem.wrongPassword),
      );
      expect(account.state.value, const SignedOut());
      expect(await store.owner(), isNull);
    });

    test('again, as the owner, syncs what waited', () async {
      final ana = await withAna();
      auth.change(null);
      await until(() => account.state.value is SessionExpired);
      await tasks.save(task('while-expired'));
      expect(await account.tryToEmpty(), 1);
      await account.auth.signIn('ana@example.com', 'password');
      expect(account.state.value, SignedIn(ana));
      await untilSynced();
      expect(servers[ana.id]!.row('tasks', 'while-expired'), isNotNull);
    });

    for (final way in ['password', 'recovery', 'google']) {
      test('as someone who is not the owner is refused, by $way', () async {
        final ana = await withAna();
        final eva = accounts.create('eva@example.com');
        auth.change(null);
        await until(() => account.state.value is SessionExpired);
        final states = <AccountState>[];
        account.state.addListener(() => states.add(account.state.value));

        final signedIn = switch (way) {
          'password' => account.auth.signIn('eva@example.com', 'password'),
          'recovery' =>
            account.auth
                .sendRecovery('eva@example.com')
                .then(
                  (_) => account.auth.recover(
                    'eva@example.com',
                    FakeAuthApi.code,
                    'another password',
                  ),
                ),
          _ => account.auth.signInWithGoogle(),
        };
        if (way == 'google') {
          unawaited(
            until(() => auth.googleRequests == 1)
                .then((_) => auth.returnFromGoogle(eva)),
          );
        }
        await expectLater(signedIn, refuses(AuthProblem.otherAccount));
        await pumpEventQueue();
        expect(states, isEmpty);
        expect(auth.person, isNull);
        expect(file.person, isNull);
        expect(await store.owner(), ana.id);
        expect(await rowsHere(), isNonZero);
        expect(servers[eva.id], isNull);
      });
    }

    test('Google can be cancelled, also before it starts', () async {
      await account.open();
      final first = account.auth.signInWithGoogle();
      account.auth.cancelGoogle();
      await expectLater(first, refuses(AuthProblem.cancelled));
      expect(auth.googleRequests, 0);

      final second = account.auth.signInWithGoogle();
      unawaited(
        until(() => auth.googleRequests == 1)
            .then((_) => account.auth.cancelGoogle()),
      );
      await expectLater(second, refuses(AuthProblem.cancelled));
      expect(account.state.value, const SignedOut());
    });

    test('another way does not wait for Google', () async {
      accounts.create('ana@example.com');
      await account.open();
      final google = account.auth.signInWithGoogle();
      final refused = expectLater(google, refuses(AuthProblem.cancelled));
      await until(() => auth.googleRequests == 1);
      await account.auth.signIn('ana@example.com', 'password');
      await refused;
      expect(account.state.value, isA<SignedIn>());
    });
  });

  group('a session that ends', () {
    test('by itself keeps the data and stops the sync', () async {
      await withAna();
      final before = await rowsHere();
      auth.change(null);
      await until(() => account.state.value is SessionExpired);
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(account.sync.status.value, const Synced(null));
      expect(await rowsHere(), before);
    });

    test('is also found by the sync, and stays ended after closing', () async {
      await withAna();
      server.failure = const SessionEnded();
      await account.sync.syncNow();
      await until(() => account.state.value is SessionExpired);
      expect(auth.person, isNull);
      expect(await rowsHere(), isNonZero);
      launch();
      await account.open();
      expect(account.state.value, const SessionExpired('ana@example.com'));
    });

    test('is not the same as being without internet', () async {
      final ana = await withAna();
      server.failure = const Offline();
      await tasks.save(task('offline'));
      expect(await account.tryToEmpty(), 1);
      await pumpEventQueue();
      expect(account.state.value, SignedIn(ana));
      expect(auth.person, ana);
    });
  });

  group('signing out', () {
    test('leaves nothing, also when changes were left', () async {
      await withAna();
      server.failure = const Offline();
      await tasks.save(task('unsent'));
      expect(await account.tryToEmpty(), 1);
      await account.signOut();
      expect(account.state.value, const SignedOut());
      expect(account.sync.status.value, const Synced(null));
      expect(await rowsHere(), 0);
      expect(await store.owner(), isNull);
      expect(file.person, isNull);
    });

    test('refuses when more changes are left than were agreed', () async {
      final ana = await withAna();
      server.failure = const Offline();
      await tasks.save(task('unsent'));
      expect(await account.tryToEmpty(), 1);
      await tasks.save(task('after the question'));
      await expectLater(
        account.signOut(expectedPending: 1),
        throwsA(isA<ChangesLeft>().having((e) => e.count, 'count', 2)),
      );
      expect(account.state.value, SignedIn(ana));
      expect(await rowsHere(), isNonZero);
      await account.signOut(expectedPending: 2);
      expect(account.state.value, const SignedOut());
      expect(await rowsHere(), 0);
    });

    test('with an ended session leaves nothing', () async {
      await withAna();
      auth.change(null);
      await until(() => account.state.value is SessionExpired);
      await account.signOut();
      expect(account.state.value, const SignedOut());
      expect(await rowsHere(), 0);
    });

    test('signing out during a sync leaves no row of the account', () async {
      final ana = await withAna();
      servers[ana.id]!.push({
        'schedules': [
          {
            'id': 'theirs',
            'updated_at': '2026-01-01T00:00:00Z',
            'deleted_at': null,
            'weekdays': 1,
            'frequency': '{"type":"every","minutes":60}',
          },
        ],
      });
      final answer = Completer<void>();
      var asked = false;
      server.onAnswer = () {
        asked = true;
        return answer.future;
      };
      unawaited(account.sync.syncNow());
      await until(() => asked);
      await account.signOut();
      answer.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await rowsHere(), 0);
      expect(await store.revision(), 0);
      expect(account.state.value, const SignedOut());
    });

    test('nothing of a person reaches the next one', () async {
      final ana = await withAna();
      server.failure = const Offline();
      await tasks.save(task('unsent'));
      await account.signOut();
      // As a form that was saving when the person signed out.
      await tasks.save(task('late'));
      server.failure = null;

      final eva = accounts.create('eva@example.com');
      await account.auth.signIn('eva@example.com', 'password');
      await untilSynced();
      expect(account.state.value, SignedIn(eva));
      expect(await rowsHere(), 0);
      await tasks.save(task('of-eva'));
      expect(await account.tryToEmpty(), 0);
      expect(servers[eva.id]!.row('tasks', 'of-eva'), isNotNull);
      for (final id in ['of-ana', 'unsent', 'late']) {
        expect(servers[eva.id]!.row('tasks', id), isNull, reason: id);
      }
      expect(servers[ana.id]!.row('tasks', 'of-eva'), isNull);

      // And back, without closing the app.
      await account.signOut();
      await account.auth.signIn('ana@example.com', 'password');
      await untilSynced();
      expect(await tasks.watchAll().first, hasLength(1));
    });

    test('cancels Google', () async {
      await account.open();
      final google = account.auth.signInWithGoogle();
      final refused = expectLater(google, refuses(AuthProblem.cancelled));
      await until(() => auth.googleRequests == 1);
      await account.signOut();
      await refused;
    });
  });

  group('deleting the account', () {
    test('deletes it there and here', () async {
      final ana = await withAna();
      await account.deleteAccount();
      expect(accounts.has(ana), isFalse);
      expect(account.state.value, const SignedOut());
      expect(await rowsHere(), 0);
      expect(file.person, isNull);
    });

    test('changes nothing here when the server fails', () async {
      final ana = await withAna();
      final before = await rowsHere();
      auth.problem = AuthProblem.offline;
      await expectLater(account.deleteAccount(), refuses(AuthProblem.offline));
      expect(account.state.value, SignedIn(ana));
      expect(await rowsHere(), before);
      await untilSynced();
      await until(() => account.sync.status.value is Synced);
      await pumpEventQueue();
      expect(await store.isDeleting(), isFalse);
      // It is not deleted later because it was once asked for.
      auth.change(null);
      await until(() => account.state.value is SessionExpired);
      expect(await rowsHere(), before);
    });

    test('a lost answer ends as deleted once the server is reached', () async {
      final ana = await withAna();
      auth.loseAnswers = true;
      server.failure = const Offline();
      await expectLater(account.deleteAccount(), refuses(AuthProblem.offline));
      expect(accounts.has(ana), isFalse);
      expect(account.state.value, SignedIn(ana));
      server.failure = null;
      await account.sync.syncNow();
      await until(() => account.state.value is SignedOut);
      expect(await rowsHere(), 0);
      expect(file.person, isNull);
    });

    test('with a refused session keeps the data', () async {
      await withAna();
      final before = await rowsHere();
      auth.refuseSession = true;
      await expectLater(account.deleteAccount(), refuses(AuthProblem.unknown));
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(await rowsHere(), before);
      await account.sync.stop();
      launch();
      await account.open();
      expect(account.state.value, const SessionExpired('ana@example.com'));
    });

    test('that failed never empties the device when the session ends for '
        'another reason', () async {
      final ana = await withAna();
      auth.problem = AuthProblem.offline;
      server.failure = const Offline();
      await expectLater(account.deleteAccount(), refuses(AuthProblem.offline));
      await tasks.save(task('after'));
      final before = await rowsHere();
      auth.change(null);
      await until(() => account.state.value is! SignedIn);
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(await rowsHere(), before);
      // Nor when it is the sync that finds it, in the next opening.
      await account.sync.stop();
      file.person = ana;
      launch();
      server.failure = const SessionEnded();
      await account.open();
      await until(() => account.state.value is! SignedIn);
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(await rowsHere(), before);
      // And signing in again finds the account there.
      server.failure = null;
      await account.auth.signIn('ana@example.com', 'password');
      await untilSynced();
      await pumpEventQueue();
      expect(await store.isDeleting(), isFalse);
      expect(servers[ana.id]!.row('tasks', 'after'), isNotNull);
    });

    test('again with a refused session does not end as deleted', () async {
      final ana = await withAna();
      final before = await rowsHere();
      server.failure = const Offline();
      auth.problem = AuthProblem.offline;
      await expectLater(account.deleteAccount(), refuses(AuthProblem.offline));
      auth.problem = null;
      auth.refuseSession = true;
      await expectLater(account.deleteAccount(), refuses(AuthProblem.unknown));
      expect(accounts.has(ana), isTrue);
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(await rowsHere(), before);
    });

    test('from another device keeps the copy', () async {
      final ana = await withAna();
      final before = await rowsHere();
      accounts.delete(ana);
      await account.sync.syncNow();
      await until(() => account.state.value is! SignedIn);
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(await rowsHere(), before);
    });

    test('a sync that ended just before a second try does not erase its '
        'note', () async {
      var armed = false;
      Future<void>? second;
      // Before the one of the account, so the second try gets its turn first.
      account.sync.status.addListener(() {
        if (!armed || account.sync.status.value is! Synced) return;
        armed = false;
        server.failure = const Offline();
        second = expectLater(
          account.deleteAccount(),
          refuses(AuthProblem.offline),
        );
      });
      final ana = await withAna();
      auth.problem = AuthProblem.offline;
      server.failure = const Offline();
      await expectLater(account.deleteAccount(), refuses(AuthProblem.offline));
      await until(() => account.sync.status.value is WaitingForInternet);
      server.failure = null;
      auth.problem = null;
      auth.loseAnswers = true;
      armed = true;
      await account.sync.syncNow();
      await until(() => second != null);
      await second;
      await pumpEventQueue();
      expect(accounts.has(ana), isFalse);
      expect(await store.isDeleting(), isTrue);
      server.failure = null;
      await account.sync.syncNow();
      await until(() => account.state.value is SignedOut);
      expect(await rowsHere(), 0);
    });

    test('needs a session', () async {
      await withAna();
      auth.change(null);
      await until(() => account.state.value is SessionExpired);
      await expectLater(account.deleteAccount(), refuses(AuthProblem.unknown));
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(await rowsHere(), isNonZero);
    });
  });

  group('the app closes', () {
    /// Runs [action] until its step number [last], where the app closes, and
    /// opens it again. Returns whether it closed.
    Future<bool> cut(int last, Future<void> Function() action) async {
      var steps = 0;
      final closed = Completer<void>();
      Future<void> onStep() async {
        if (closed.isCompleted || steps++ == last) {
          if (!closed.isCompleted) closed.complete();
          await Completer<void>().future;
        }
      }

      auth.onStep = store.onStep = onStep;
      await Future.any([action(), closed.future]);
      final wasClosed = closed.isCompleted;
      await account.sync.stop();
      launch();
      await account.open();
      return wasClosed;
    }

    /// Nothing is left, and the next person gets nothing.
    Future<void> expectEmptied() async {
      expect(account.state.value, const SignedOut());
      expect(file.person, isNull);
      expect(await rowsHere(), 0);
      final eva = accounts.create('eva@example.com');
      await account.auth.signIn('eva@example.com', 'password');
      await untilSynced();
      expect(await rowsHere(), 0);
      expect(servers[eva.id]!.row('tasks', 'of-ana'), isNull);
      // Neither is Eva signed out for what the one before left to finish.
      await account.sync.stop();
      launch();
      await account.open();
      expect(account.state.value, SignedIn(eva));
    }

    for (var step = 0; step < 3; step++) {
      test('while signing out, at step $step', () async {
        final ana = await withAna();
        final before = await rowsHere();
        expect(await cut(step, () => account.signOut()), isTrue);
        if (step == 0) {
          // Nothing had begun.
          expect(account.state.value, SignedIn(ana));
          expect(await rowsHere(), before);
        } else {
          await expectEmptied();
        }
      });
    }

    test('after signing out', () async {
      await withAna();
      expect(await cut(3, () => account.signOut()), isFalse);
      await expectEmptied();
    });

    for (var step = 0; step < 6; step++) {
      test('while deleting the account, at step $step', () async {
        final ana = await withAna();
        final before = await rowsHere();
        expect(await cut(step, () => account.deleteAccount()), isTrue);
        if (step < 2) {
          // The server was not reached.
          await untilSynced();
          await pumpEventQueue();
          expect(accounts.has(ana), isTrue);
          expect(account.state.value, SignedIn(ana));
          expect(await rowsHere(), before);
          expect(await store.isDeleting(), isFalse);
        } else {
          expect(accounts.has(ana), isFalse);
          await until(() => account.state.value is SignedOut);
          await expectEmptied();
        }
      });
    }

    test('after deleting the account', () async {
      await withAna();
      expect(await cut(6, () => account.deleteAccount()), isFalse);
      await expectEmptied();
    });

    test('and without the word of the server the data stays', () async {
      await withAna();
      final before = await rowsHere();
      await cut(2, () => account.deleteAccount());
      await account.sync.stop();
      expect(await rowsHere(), before);
      file.person = null;
      launch();
      await account.open();
      expect(account.state.value, const SessionExpired('ana@example.com'));
      expect(await rowsHere(), before);
      await account.signOut();
      expect(await rowsHere(), 0);
    });

    test('while the first person signs in', () async {
      final ana = accounts.create('ana@example.com');
      await tasks.save(task('before'));
      await account.open();
      final closed = await cut(
        0,
        () => account.auth.signIn('ana@example.com', 'password'),
      );
      expect(closed, isTrue);
      expect(account.state.value, SignedIn(ana));
      await untilSynced();
      expect(servers[ana.id]!.row('tasks', 'before'), isNotNull);
    });
  });
}
