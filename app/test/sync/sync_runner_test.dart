import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/sync/sync_api.dart';
import 'package:el_patron/sync/sync_runner.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device.dart' show task;
import 'fake_sync_api.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // Each test has its own.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeServer server;
  late FakeSyncApi api;
  late AppDatabase db;
  late _FaultyStore store;
  late TaskRepository tasks;
  late SyncRunner runner;
  late List<SyncStatus> shown;

  /// Runs [body] with a runner over an empty database, and stops it at the end.
  void run(
    String name,
    void Function(FakeAsync async) body, {
    Future<bool> Function()? repair,
  }) {
    test(name, () {
      fakeAsync((async) {
        server = FakeServer();
        api = FakeSyncApi(server);
        db = AppDatabase(NativeDatabase.memory());
        store = _FaultyStore(db);
        tasks = TaskRepository(db);
        runner = SyncRunner(store, api, repair: repair);
        shown = [];
        runner.status.addListener(() => shown.add(runner.status.value));
        body(async);
        unawaited(runner.stop().then((_) => db.close()));
        async.elapse(const Duration(minutes: 1));
        expect(async.pendingTimers, isEmpty);
      });
    });
  }

  /// Lets everything that needs no time happen.
  void settle(FakeAsync async) => async.elapse(Duration.zero);

  void save(FakeAsync async, String id, {String? name}) {
    unawaited(tasks.save(task(id, name: name)));
    settle(async);
  }

  void start(FakeAsync async) {
    runner.start();
    settle(async);
  }

  /// Something that moved the revision on another device.
  void otherDevicePushes(String id) => server.push({
    'tasks': [
      {
        'id': id,
        'updated_at': '2026-01-01T00:00:00Z',
        'deleted_at': null,
        'name': id,
        'type': 'other',
        'closing': 'optionalNote',
        'goal': null,
        'messages': '[]',
        'steps': '[]',
        'usual_schedule_id': null,
        'supervision': null,
        'alert': null,
      },
    ],
  });

  group('syncs', () {
    run('when it starts, and says when', (async) {
      expect(runner.status.value, const Synced(null));
      runner.start();
      expect(runner.status.value, const Syncing());
      settle(async);
      expect(api.pulls, 1);
      expect(
        runner.status.value,
        isA<Synced>().having((s) => s.at, 'at', isNotNull),
      );
      async.elapse(const Duration(hours: 1));
      expect(api.pulls, 1);
    });

    run('3 s after the last change', (async) {
      start(async);
      save(async, 'a');
      async.elapse(const Duration(seconds: 2));
      save(async, 'a', name: 'Again');
      async.elapse(const Duration(milliseconds: 2900));
      expect(api.pushes, isEmpty);
      async.elapse(const Duration(milliseconds: 100));
      expect(api.pushes, hasLength(1));
      expect(server.row('tasks', 'a')!['name'], 'Again');
    });

    run('after a change made while it was syncing', (async) {
      final network = Completer<void>();
      start(async);
      save(async, 'a');
      api.afterPush = () => network.future;
      async.elapse(const Duration(seconds: 3));
      save(async, 'b');
      async.elapse(const Duration(seconds: 10));
      expect(api.pushes, hasLength(1));
      api.afterPush = null;
      network.complete();
      async.elapse(const Duration(seconds: 4));
      expect(server.row('tasks', 'b'), isNotNull);
      expect(runner.status.value, isA<Synced>());
    });

    run('after a change that came too late for a slow sync', (async) {
      api.silent = true;
      final network = Completer<void>();
      api.afterPull = () => network.future;
      start(async);
      save(async, 'a');
      async.elapse(const Duration(seconds: 10));
      // The first sync takes it; this one comes when it no longer sends.
      api.afterPull = () async {
        api.afterPull = null;
        await tasks.save(task('late'));
        await Future<void>.delayed(const Duration(seconds: 10));
      };
      network.complete();
      async.elapse(const Duration(seconds: 10));
      expect(server.row('tasks', 'a'), isNotNull);
      expect(server.row('tasks', 'late'), isNull);
      async.elapse(const Duration(seconds: 3));
      expect(server.row('tasks', 'late'), isNotNull);
    });

    run('when something moves on the server', (async) {
      start(async);
      otherDevicePushes('theirs');
      settle(async);
      expect(api.pulls, 2);
      late int count;
      unawaited(db.select(db.tasks).get().then((rows) => count = rows.length));
      settle(async);
      expect(count, 1);
    });

    run('again when something moves while it was syncing', (async) {
      final network = Completer<void>();
      api.afterPull = () => network.future;
      start(async);
      otherDevicePushes('theirs');
      settle(async);
      expect(api.pulls, 1);
      api.afterPull = null;
      network.complete();
      settle(async);
      expect(api.pulls, 2);
      expect(shown, [const Syncing(), isA<Synced>()]);
    });

    run('when the app returns to the foreground', (async) {
      start(async);
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      settle(async);
      expect(api.pulls, 1);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      settle(async);
      expect(api.pulls, 2);
    });

    run('when it is asked, and tells when it ended', (async) {
      start(async);
      var ended = false;
      final network = Completer<void>();
      api.afterPull = () => network.future;
      unawaited(runner.syncNow().then((_) => ended = true));
      settle(async);
      expect(ended, isFalse);
      network.complete();
      settle(async);
      expect(ended, isTrue);
      expect(api.pulls, 2);
    });

    run('what was saved before asking, also during another sync', (async) {
      final network = Completer<void>();
      api.afterPull = () => network.future;
      start(async);
      save(async, 'a');
      var ended = false;
      unawaited(runner.syncNow().then((_) => ended = true));
      api.afterPull = null;
      network.complete();
      settle(async);
      expect(ended, isTrue);
      expect(server.row('tasks', 'a'), isNotNull);
    });
  });

  group('after a failure', () {
    run('it waits 5 s, then twice as long, up to 5 minutes', (async) {
      api.failure = const Offline();
      start(async);
      var tries = 1;
      expect(api.pulls, tries);
      for (final seconds in const [5, 10, 20, 40, 80, 160, 300, 300]) {
        async.elapse(Duration(seconds: seconds - 1));
        expect(api.pulls, tries, reason: 'before $seconds s');
        async.elapse(const Duration(seconds: 1));
        expect(api.pulls, ++tries, reason: 'at $seconds s');
      }
      api.failure = null;
      async.elapse(const Duration(minutes: 5));
      expect(runner.status.value, isA<Synced>());

      // The next failure begins again at 5 s.
      api.failure = const Offline();
      unawaited(runner.syncNow());
      settle(async);
      final before = api.pulls;
      async.elapse(const Duration(seconds: 5));
      expect(api.pulls, before + 1);
    });

    run('changes that already waited do not shorten the wait', (async) {
      save(async, 'a');
      api.failure = const Offline();
      start(async);
      async.elapse(const Duration(milliseconds: 4900));
      expect(api.pulls, 1);
      async.elapse(const Duration(milliseconds: 100));
      expect(api.pulls, 2);
    });

    run('without internet it follows how many changes wait', (async) {
      save(async, 'a');
      api.failure = const Offline();
      start(async);
      expect(runner.status.value, const WaitingForInternet(1));
      save(async, 'b');
      expect(runner.status.value, const WaitingForInternet(2));
      save(async, 'c');
      expect(runner.status.value, const WaitingForInternet(3));
    });

    run('of the server, it says so and tries again', (async) {
      api.failure = const ServerFailure('broken');
      start(async);
      expect(runner.status.value, const SyncFailed());
      api.failure = null;
      async.elapse(const Duration(seconds: 5));
      expect(runner.status.value, isA<Synced>());
    });

    for (final (failure, status) in const [
      (SessionEnded(), SignInAgain()),
      (AccountDeleted(), SignInAgain(accountDeleted: true)),
      (AppTooOld(), UpdateApp()),
    ]) {
      run('$status waits for start or syncNow', (async) {
        api.failure = failure;
        start(async);
        expect(runner.status.value, status);
        save(async, 'a');
        otherDevicePushes('theirs');
        binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        async.elapse(const Duration(hours: 1));
        expect(api.pulls, 1);
        expect(runner.status.value, status);

        unawaited(runner.syncNow());
        settle(async);
        expect(api.pulls, 2);
        expect(runner.status.value, status);

        api.failure = null;
        start(async);
        expect(api.pulls, greaterThan(2));
        expect(runner.status.value, isA<Synced>());
        // And the other triggers work again.
        final before = api.pulls;
        otherDevicePushes('more');
        settle(async);
        expect(api.pulls, greaterThan(before));
      });
    }
  });

  for (final (failure, status) in const [
    (SessionEnded(), SignInAgain()),
    (AccountDeleted(), SignInAgain(accountDeleted: true)),
    (AppTooOld(), UpdateApp()),
  ]) {
    for (final (name, ask) in <(String, void Function())>[
      ('start', () => runner.start()),
      ('syncNow', () => unawaited(runner.syncNow())),
    ]) {
      run('$name during a run that ends in $status is not lost', (async) {
        final network = Completer<void>();
        api
          ..failure = failure
          ..beforePull = () => network.future;
        start(async);
        ask();
        // The answer to the first is already on its way.
        api.beforePull = () async => api.failure = null;
        network.complete();
        settle(async);
        expect(api.pulls, 2);
        expect(runner.status.value, isA<Synced>());
      });
    }

    run('a server event during a run that ends in $status changes nothing', (
      async,
    ) {
      final network = Completer<void>();
      api
        ..failure = failure
        ..beforePull = () => network.future;
      start(async);
      otherDevicePushes('theirs');
      network.complete();
      async.elapse(const Duration(hours: 1));
      expect(api.pulls, 1);
      expect(runner.status.value, status);
    });

    run('asking as soon as it says $status is not lost', (async) {
      api.failure = failure;
      void ask() {
        if (runner.status.value != status) return;
        runner.status.removeListener(ask);
        api.failure = null;
        runner.start();
      }

      runner.status.addListener(ask);
      start(async);
      expect(api.pulls, 2);
      expect(runner.status.value, isA<Synced>());
    });
  }

  group('an error of the database', () {
    run('after a sync is a failure that is tried again', (async) {
      store.broken = true;
      start(async);
      expect(runner.status.value, const SyncFailed());
      async.elapse(const Duration(seconds: 5));
      expect(api.pulls, 2);
      store.broken = false;
      async.elapse(const Duration(seconds: 10));
      expect(runner.status.value, isA<Synced>());
    });

    run('without internet too', (async) {
      store.broken = true;
      api.failure = const Offline();
      start(async);
      expect(runner.status.value, const SyncFailed());
      store.broken = false;
      async.elapse(const Duration(seconds: 5));
      expect(runner.status.value, const WaitingForInternet(0));
    });
  });

  var repairs = 0;
  run(
    'repairs that never settle wait longer each time',
    (async) {
      start(async);
      expect(runner.status.value, const SyncFailed());
      var before = repairs;
      for (final seconds in const [5, 10, 20, 40, 80, 160, 300, 300]) {
        // What it sent itself is told late, and is no reason to hurry.
        otherDevicePushes('echo $seconds');
        async.elapse(Duration(seconds: seconds - 1));
        expect(repairs, before, reason: 'before $seconds s');
        async.elapse(const Duration(seconds: 1));
        expect(repairs, before += 5, reason: 'at $seconds s');
      }
      // The person can always ask.
      unawaited(runner.syncNow());
      settle(async);
      expect(repairs, before + 5);
    },
    repair: () async {
      await tasks.save(task('t', name: 'Repair ${++repairs}'));
      return true;
    },
  );

  group('stop', () {
    run('ends without waiting for the network, and nothing follows', (async) {
      otherDevicePushes('theirs');
      final network = Completer<void>();
      api.afterPull = () => network.future;
      start(async);
      var stopped = false;
      unawaited(runner.stop().then((_) => stopped = true));
      settle(async);
      expect(stopped, isTrue);
      final last = runner.status.value;

      network.complete();
      save(async, 'a');
      otherDevicePushes('more');
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      unawaited(runner.syncNow());
      async.elapse(const Duration(hours: 1));
      expect(api.pulls, 1);
      expect(runner.status.value, last);
      late List<TaskRow> rows;
      unawaited(db.select(db.tasks).get().then((all) => rows = all));
      settle(async);
      expect([for (final row in rows) row.id], ['a']);
    });

    run('leaves no retry waiting', (async) {
      api.failure = const Offline();
      start(async);
      unawaited(runner.stop());
      async.elapse(const Duration(hours: 1));
      expect(api.pulls, 1);
      expect(runner.status.value, const Synced(null));
    });

    run('can be followed by another start', (async) {
      start(async);
      unawaited(runner.stop());
      start(async);
      expect(api.pulls, 2);
      expect(runner.status.value, isA<Synced>());
    });
  });
}

/// Its reads of the runner fail while it is [broken].
class _FaultyStore extends SyncStore {
  _FaultyStore(super.db);

  bool broken = false;

  @override
  Future<DateTime?> lastSync() async =>
      broken ? throw StateError('broken') : super.lastSync();

  @override
  Future<int> pending() async =>
      broken ? throw StateError('broken') : super.pending();
}
