import 'dart:async';

import 'package:drift_dev/api/migrations_native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/sync/sync_api.dart';
import 'package:el_patron/sync/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../data/schemas/schema.dart';
import 'device.dart';
import 'fake_sync_api.dart';

void main() {
  late FakeServer server;
  setUp(() => server = FakeServer());

  Device<FakeSyncApi> device({
    DateTime Function() now = DateTime.now,
    Future<bool> Function(Device<FakeSyncApi> device)? repair,
  }) => Device(FakeSyncApi(server), now: now, repair: repair);

  Set<String> ids(SyncRows rows, String table) => {
    for (final row in rows[table] ?? const <SyncRow>[]) row['id']! as String,
  };

  test('the version of the data is the one of the database', () {
    expect(dataVersion, device().db.schemaVersion);
  });

  sameRowsOnBothDevices(() async => (device(), device()));
  firstSignInKeepsBoth(() async => (device(), device()));

  group('sending', () {
    test('a push whose answer was lost is repeated without harm', () async {
      final a = device();
      final b = device();
      await a.tasks.save(task('t', usual: evenings));
      a.api.answersToLose = 1;
      await expectLater(a.sync(), throwsA(isA<Offline>()));
      expect(await a.pending(), 2);
      expect(server.revision, 1);

      await a.sync();
      expect(a.api.pushes, hasLength(1), reason: 'the download brought them');
      await b.sync();
      expect(server.revision, 1);
      expect(await a.pending(), 0);
      expect(await a.rows(), await b.rows());

      // Also when it does arrive twice.
      expect(server.push(a.api.pushes.single), isEmpty);
      expect(server.revision, 1);
    });

    test('a change made while sending is sent next', () async {
      final a = device();
      await a.tasks.save(task('t', name: 'First'));
      a.api.beforePush = () async {
        a.api.beforePush = null;
        await a.tasks.save(task('t', name: 'Second'));
      };
      await a.sync();
      expect(
        [for (final push in a.api.pushes) push['tasks']!.single['name']],
        ['First', 'Second'],
      );
      expect(await a.name('t'), 'Second');
      expect(await a.pending(), 0);
      expect(server.row('tasks', 't')!['name'], 'Second');
    });

    test(
      '2,000 tasks and a routine of 200 entries go in parts, no save split',
      () async {
        final a = device();
        final b = device();
        await a.db.transaction(() async {
          for (var i = 0; i < 2000; i++) {
            await a.tasks.save(task('t$i', usual: i.isEven ? evenings : null));
          }
          await a.routines.save(
            Routine(
              id: 'r',
              name: 'Plan',
              entries: [
                for (var i = 0; i < 200; i++)
                  RoutineEntry(
                    id: 'e$i',
                    task: task('t1'),
                    ownSchedule: evenings,
                  ),
              ],
            ),
          );
        });
        await a.sync();
        expect(a.api.pushes.length, greaterThan(3));
        for (final push in a.api.pushes) {
          final tasks = push['tasks'] ?? const [];
          final schedules = ids(push, 'schedules');
          for (final row in tasks) {
            final usual = row['usual_schedule_id'];
            if (usual != null) expect(schedules, contains(usual));
          }
          if (ids(push, 'routines').isNotEmpty) {
            expect(push['routine_entries'], hasLength(200));
          }
        }
        expect(await a.pending(), 0);

        await b.sync();
        expect(b.api.pulls, greaterThan(3));
        expect(await b.count('tasks'), 2000);
        expect(await a.rows(), await b.rows());
      },
    );

    test('with nothing waiting it only asks what is new', () async {
      final a = device();
      await a.sync();
      expect(a.api.pulls, 1);
      expect(a.api.pushes, isEmpty);
      expect(await a.store.lastSync(), isNotNull);
    });
  });

  group('downloading', () {
    test('a download that is cut leaves nothing', () async {
      server.pageSize = 1;
      final a = device();
      final b = device();
      for (final id in ['1', '2', '3']) {
        await a.tasks.save(task(id));
        await a.sync();
      }
      b.api.beforePull = () async {
        if (b.api.pulls == 3) throw const Offline();
      };
      await expectLater(b.sync(), throwsA(isA<Offline>()));
      expect(await b.count('tasks'), 0);
      expect(await b.store.revision(), 0);
      expect(await b.store.lastSync(), isNull);

      await b.sync();
      expect(await b.count('tasks'), 3);
    });

    test('the pages of a download appear together', () async {
      server.pageSize = 1;
      final a = device();
      final b = device();
      for (final id in ['1', '2', '3']) {
        await a.tasks.save(task(id));
        await a.sync();
      }
      final seen = <int>[];
      final watching = b.tasks.watchAll().listen((all) => seen.add(all.length));
      await pumpEventQueue();
      await b.sync();
      await pumpEventQueue();
      await watching.cancel();
      expect(seen.toSet(), {0, 3});
    });

    test('a server that says there is more and gives nothing fails', () async {
      final a = device();
      final broken = Device(_EndlessApi());
      await a.sync();
      await expectLater(broken.sync(), throwsA(isA<ServerFailure>()));
    });
  });

  test('a device upgraded from version 4 gets the choices made '
      'meanwhile', () async {
    final a = device();
    await a.tasks.save(task('t').copyWith(alert: AlertStyle.fullScreen));
    await a.sync();
    // It downloaded the task before it had the column, and is up to date.
    final old = await SchemaVerifier(GeneratedHelper()).schemaAt(4);
    old.rawDatabase
      ..execute(
        "INSERT INTO tasks VALUES ('t', '2026-12-15T22:29:32.000Z', NULL, "
        "'t', 'other', 'optionalNote', NULL, '[]', '[]', NULL, NULL)",
      )
      ..execute(
        "INSERT INTO sync_state VALUES ('revision', '${server.revision}')",
      );
    final b = Device(FakeSyncApi(server), db: AppDatabase(old.newConnection()));

    await b.sync();

    final stored = (await b.tasks.watchAll().first).single;
    expect(stored.alert, AlertStyle.fullScreen);
  });

  group('the clock', () {
    final start = DateTime.utc(2026, 12, 21, 10);
    late DateTime time;
    setUp(() {
      time = start;
      server.now = () => time;
    });
    DateTime right() => time;
    DateTime hourAhead() => time.add(const Duration(hours: 1));

    test('a device an hour ahead that repeats a push does not beat a later '
        'edit', () async {
      final a = device(now: hourAhead);
      final b = device(now: right);
      await b.saveAt(time, task('t', name: 'Original'));
      await b.sync();
      await a.sync();

      time = start.add(const Duration(seconds: 10));
      await a.saveAt(hourAhead(), task('t', name: 'Of the fast clock'));
      a.api.answersToLose = 1;
      await expectLater(a.sync(), throwsA(isA<Offline>()));

      time = start.add(const Duration(seconds: 20));
      await b.saveAt(time, task('t', name: 'Later'));
      await b.sync();

      time = start.add(const Duration(seconds: 30));
      await a.sync();
      await b.sync();
      expect(await a.name('t'), 'Later');
      expect(await b.name('t'), 'Later');
    });

    test('a push repeated after a slower and a faster request sends the same '
        'times', () async {
      final a = device(now: hourAhead);
      // Never reaches the server, so the download does not bring it.
      a.api.beforePush = () async => throw const Offline();
      // The way there takes 20 s, so the clock looks less ahead than it is.
      a.api.beforePull = () async {
        time = time.add(const Duration(seconds: 20));
        await a.saveAt(hourAhead(), task('t'));
      };
      await expectLater(a.sync(), throwsA(isA<Offline>()));
      a.api.beforePull = null;
      time = time.add(const Duration(seconds: 5));
      await expectLater(a.sync(), throwsA(isA<Offline>()));
      final [first, second] = a.api.pushes;
      expect(second, first);
    });

    test('a slow network is not a clock that is ahead', () async {
      final a = device(now: right);
      final saved = time;
      await a.saveAt(saved, task('t'));
      Future<void> slow() async => time = time.add(const Duration(seconds: 20));
      a.api
        ..beforePull = slow
        ..afterPull = slow;
      // Saved while the answer is on its way.
      late DateTime meanwhile;
      a.api.beforePush = () async {
        a.api.beforePush = null;
        time = time.add(const Duration(seconds: 5));
        meanwhile = time;
        await a.saveAt(meanwhile, task('u'));
      };
      await a.sync();
      expect(await a.updatedAt('t'), saved);
      expect(await a.updatedAt('u'), meanwhile);
      expect(await a.pending(), 0);
    });

    test('a slow clock moves nothing', () async {
      final a = device(now: () => time.subtract(const Duration(hours: 1)));
      final saved = time.subtract(const Duration(hours: 1));
      await a.saveAt(saved, task('t'));
      await a.sync();
      expect(await a.updatedAt('t'), saved);
    });

    for (final behind in const [Duration(seconds: 30), Duration(hours: 1)]) {
      test('a clock ${behind.inSeconds} s behind does not lose an edit of a '
          'downloaded row', () async {
        // The database stamps with the clock of this PC, so the others are the
        // ones ahead.
        DateTime ofServer() => DateTime.now().add(behind);
        server.now = ofServer;
        final a = device(now: ofServer);
        final b = device();
        await a.saveAt(ofServer(), task('t', name: 'Of A'));
        await a.sync();
        await b.sync();
        await b.tasks.save(task('t', name: 'Of B'));
        final stamped = await b.updatedAt('t');
        await b.sync();
        await a.sync();
        expect(await a.name('t'), 'Of B');
        expect(await b.name('t'), 'Of B');
        expect(await b.updatedAt('t'), stamped);
      });
    }

    test('a clock that jumps during a sync spoils only that one', () async {
      var ahead = Duration.zero;
      final a = device(now: () => time.add(ahead));
      a.api.afterPull = () async => ahead = const Duration(hours: 1);
      await a.saveAt(time, task('t'));
      await a.sync();
      a.api.afterPull = null;

      time = time.add(const Duration(minutes: 1));
      await a.saveAt(time.add(const Duration(minutes: 30)), task('u'));
      await a.sync();
      final sent = a.api.pushes.last['tasks']!.single;
      expect(sent['id'], 'u');
      expect(
        DateTime.parse(sent['updated_at']! as String).isAfter(time),
        isFalse,
      );
    });

    test('a clock that is put right during a sync is measured again', () async {
      var ahead = const Duration(hours: 1);
      var repaired = false;
      final a = device(
        now: () => time.add(ahead),
        repair: (device) async {
          if (repaired) return false;
          repaired = true;
          time = time.add(const Duration(minutes: 1));
          await device.saveAt(time, task('u'));
          return true;
        },
      );
      await a.saveAt(time, task('t'));
      a.api.afterPush = () async => ahead = Duration.zero;
      await a.sync();
      expect(await a.updatedAt('u'), time);
    });

    test('each send corrects with the time of that moment', () async {
      final a = device(now: hourAhead);
      await a.saveAt(hourAhead(), task('t'));
      DateTime? second;
      a.api.beforePush = () async {
        a.api.beforePush = null;
        time = time.add(const Duration(minutes: 1));
        second = time;
        await a.saveAt(hourAhead(), task('u'));
      };
      await a.sync();
      expect(await a.updatedAt('t'), start);
      expect(await a.updatedAt('u'), second);
    });
  });

  group('repairing', () {
    test('what the repair changes is sent and downloaded too', () async {
      final a = device(
        repair: (device) async {
          if (await device.name('t') == 'Repaired') return false;
          await device.tasks.save(task('t', name: 'Repaired'));
          return true;
        },
      );
      await a.tasks.save(task('t'));
      await a.sync();
      expect(server.row('tasks', 't')!['name'], 'Repaired');
      expect(await a.pending(), 0);
      expect(await a.store.revision(), server.revision);
    });

    test('there are 5 rounds at most', () async {
      var repairs = 0;
      final a = device(
        repair: (device) async {
          await device.tasks.save(task('t', name: 'Repair ${++repairs}'));
          return true;
        },
      );
      // What still waits is a failure, to be tried again later.
      await expectLater(
        a.sync(),
        throwsA(
          isA<ServerFailure>().having(
            (f) => f.cause,
            'cause',
            isA<RepairsUnsettled>(),
          ),
        ),
      );
      expect(repairs, 5);
      expect(a.api.pushes, hasLength(4));
      expect(await a.store.lastSync(), isNull);
    });

    test('a person who saves during each round sees no failure', () async {
      var saves = 0;
      final a = device(repair: (_) async => false);
      Future<void> save() => a.tasks.save(task('t', name: 'Edit ${++saves}'));
      await save();
      a.api.afterPull = save;
      await a.sync();
      expect(await a.pending(), 1);
      expect(await a.store.lastSync(), isNotNull);

      a.api.afterPull = null;
      await a.sync();
      expect(server.row('tasks', 't')!['name'], 'Edit $saves');
    });

    test('a repair that fails leaves nothing half done', () async {
      final a = device(
        repair: (device) async {
          await device.tasks.save(task('half'));
          throw StateError('broken');
        },
      );
      await expectLater(
        a.sync(),
        throwsA(
          isA<ServerFailure>().having((f) => f.cause, 'cause', isStateError),
        ),
      );
      expect(await a.count('tasks'), 0);
    });
  });

  test('two calls at once share one run', () async {
    final a = device();
    await Future.wait([a.sync(), a.sync()]);
    expect(a.api.pulls, 1);
    await a.sync();
    expect(a.api.pulls, 2);
  });

  test('a failure of the server is passed on', () async {
    final a = device();
    for (final failure in const [SessionEnded(), AppTooOld()]) {
      a.api.failure = failure;
      await expectLater(a.sync(), throwsA(same(failure)));
    }
  });

  group('after stop nothing is written', () {
    late Device<FakeSyncApi> a;
    late Completer<void> network;

    setUp(() async {
      final other = device();
      await other.tasks.save(task('theirs'));
      await other.sync();
      a = device();
      network = Completer();
    });

    Future<void> stopWhileWaiting(Future<void> asked) async {
      final running = a.sync();
      await asked;
      final before = await a.rows();
      final pending = await a.pending();
      a.engine.stop();
      // Ends without the network.
      await running.timeout(const Duration(seconds: 5));
      network.complete();
      await pumpEventQueue();
      expect(await a.rows(), before);
      expect(await a.pending(), pending);
      expect(await a.store.lastSync(), isNull);
    }

    test('while it downloads', () async {
      final asked = Completer<void>();
      a.api.afterPull = () {
        asked.complete();
        return network.future;
      };
      await stopWhileWaiting(asked.future);
      expect(await a.count('tasks'), 0);
      expect(await a.store.revision(), 0);
    });

    test('while it sends', () async {
      await a.tasks.save(task('ours'));
      final asked = Completer<void>();
      a.api.afterPush = () {
        asked.complete();
        return network.future;
      };
      await stopWhileWaiting(asked.future);
      expect(await a.pending(), 1);
    });

    test('when the request fails late', () async {
      final asked = Completer<void>();
      a.api.afterPull = () async {
        asked.complete();
        await network.future;
        throw const Offline();
      };
      await stopWhileWaiting(asked.future);
    });

    test('while it repairs', () async {
      late Device<FakeSyncApi> repairing;
      repairing = device(
        repair: (device) async {
          await device.tasks.save(task('repair'));
          device.engine.stop();
          return true;
        },
      );
      await repairing.sync();
      expect(await repairing.count('tasks'), 1);
      expect(await repairing.store.lastSync(), isNull);
    });

    test('when it is asked again', () async {
      a.engine.stop();
      await a.sync();
      expect(a.api.pulls, 0);
      expect(await a.count('tasks'), 0);
    });
  });
}

class _EndlessApi implements SyncApi {
  @override
  Future<Pulled> pull(int since) async =>
      Pulled(rows: {}, revision: since, more: true, now: DateTime.now());

  @override
  Future<SyncRows> push(SyncRows changes) async => {};

  @override
  Stream<void> get changes => const Stream.empty();
}
