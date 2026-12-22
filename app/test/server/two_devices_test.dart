@Tags(['server'])
library;

import 'dart:async';

import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/sync/supabase_sync_api.dart';
import 'package:el_patron/sync/sync_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../sync/device.dart';
import 'local_server.dart';

/// Task [i] as the app sends it.
Map<String, Object?> serverRow(int i) => {
  'id': 't$i',
  'updated_at': '2026-01-01T10:00:00.000Z',
  'deleted_at': null,
  'name': 't$i',
  'type': 'other',
  'closing': 'optionalNote',
  'goal': null,
  'messages': '[]',
  'steps': '[]',
  'usual_schedule_id': null,
  'supervision': null,
};

void main() {
  late LocalServer server;
  setUpAll(() async => server = await LocalServer.find());

  Future<(Device, Device)> twoDevices() async {
    final person = await server.newPerson();
    return (
      Device(SupabaseSyncApi(await person.signIn())),
      Device(SupabaseSyncApi(await person.signIn())),
    );
  }

  sameRowsOnBothDevices(twoDevices);
  mixesAreRepaired(twoDevices);
  firstSignInKeepsBoth(twoDevices);

  group('the limits of a push', () {
    test('a request over them is refused, and storing nothing', () async {
      final person = await server.newPerson();
      final api = SupabaseSyncApi(await person.signIn());
      final rows = [for (var i = 0; i <= maxRowsPerPush; i++) serverRow(i)];
      await expectLater(
        api.push({'tasks': rows}),
        throwsA(
          isA<ServerFailure>().having(
            (failure) => (failure.cause as PostgrestException).code,
            'code',
            '22023',
          ),
        ),
      );
      final long = {...serverRow(0), 'name': 'x' * (maxFieldBytes + 1)};
      await expectLater(
        api.push({
          'tasks': [long],
        }),
        throwsA(isA<ServerFailure>()),
      );
      expect((await api.pull(0)).revision, 0);
    });

    test('a device sends more rows than one request takes', () async {
      final (a, b) = await twoDevices();
      await a.db.transaction(() async {
        for (var i = 0; i <= maxRowsPerPush; i++) {
          await a.tasks.save(task('t$i'));
        }
      });
      await a.sync();
      expect(await a.pending(), 0);
      await b.sync();
      expect(await b.count('tasks'), maxRowsPerPush + 1);
    });

    test(
      'a row with a field over the limit waits, and the rest goes',
      () async {
        final (a, b) = await twoDevices();
        await a.tasks.save(task('long', name: 'x' * (maxFieldBytes + 1)));
        await a.tasks.save(task('short'));
        await a.sync();
        await b.sync();
        expect(await a.pending(), 1);
        expect(await b.count('tasks'), 1);
        expect(await b.name('short'), 'short');
      },
    );
  });

  test('a push whose answer was lost is repeated without harm', () async {
    final person = await server.newPerson();
    final api = _LosesAnswers(SupabaseSyncApi(await person.signIn()));
    final a = Device<SyncApi>(api);
    final b = Device<SyncApi>(SupabaseSyncApi(await person.signIn()));
    await a.tasks.save(task('t', usual: evenings));
    await expectLater(a.sync(), throwsA(isA<Offline>()));
    expect(await a.pending(), 2);

    expect(await api.push(api.lost!), isEmpty);
    await a.sync();
    await b.sync();
    expect(await a.pending(), 0);
    expect(await a.store.revision(), 1);
    expect(await a.rows(), await b.rows());
  });

  for (final behind in const [Duration(seconds: 30), Duration(hours: 1)]) {
    test('a clock ${behind.inSeconds} s behind does not lose an edit of a '
        'downloaded row', () async {
      final person = await server.newPerson();
      final a = Device(SupabaseSyncApi(await person.signIn()));
      final b = Device(
        SupabaseSyncApi(await person.signIn()),
        now: () => DateTime.now().subtract(behind),
      );
      await a.tasks.save(task('t', name: 'Of A'));
      await a.sync();
      await b.sync();
      // As the database stamps it when the clock is behind the row.
      await b.saveAt(
        (await b.updatedAt('t')).add(const Duration(milliseconds: 1)),
        task('t', name: 'Of B'),
      );
      await b.sync();
      await a.sync();
      expect(await a.name('t'), 'Of B');
      expect(await b.name('t'), 'Of B');
    });
  }

  test('several pages arrive whole', () async {
    final (a, b) = await twoDevices();
    await a.db.transaction(() async {
      for (var i = 0; i < 1200; i++) {
        await a.tasks.save(task('t$i'));
      }
    });
    await a.sync();
    await b.sync();
    expect(await b.count('tasks'), 1200);
    expect(await a.rows(), await b.rows());
  });

  test('a deleted account is told apart from an ended session', () async {
    final person = await server.newPerson();
    final a = Device(SupabaseSyncApi(await person.signIn()));
    await a.sync();
    await person.delete();
    await expectLater(a.sync(), throwsA(isA<AccountDeleted>()));
  });

  group('changes', () {
    late Device a, b;
    late SupabaseClient client;
    late StreamIterator<void> told;

    /// Waits until B is told that something may have moved.
    Future<void> next() async => expect(
      await told.moveNext().timeout(const Duration(seconds: 25)),
      isTrue,
    );

    /// A pushes, and B downloads it once told, more than once at times: each
    /// connection tells too.
    Future<void> reaches(String id) async {
      await a.tasks.save(task(id));
      await a.sync();
      Future<bool> has() async =>
          [for (final row in (await b.rows())['tasks']!) row['id']]
              .contains(id);
      while (!await has()) {
        await next();
        await b.sync();
      }
    }

    setUp(() async {
      final person = await server.newPerson();
      client = await person.signIn();
      a = Device(SupabaseSyncApi(await person.signIn()));
      final api = SupabaseSyncApi(client);
      b = Device(api);
      told = StreamIterator(api.changes);
      addTearDown(told.cancel);
      // When it begins to listen.
      await next();
    });

    test('emits on device B after A pushes', () => reaches('t'));

    test('does not emit for another person', () async {
      final other = Device(
        SupabaseSyncApi(await (await server.newPerson()).signIn()),
      );
      await other.tasks.save(task('t'));
      await other.sync();
      await expectLater(
        told.moveNext().timeout(const Duration(seconds: 2)),
        throwsA(isA<TimeoutException>()),
      );
    });

    test('goes on after losing the connection', () async {
      await client.realtime.conn!.sink.close();
      // It connects again and tells it.
      await next();
      await reaches('t');
    });

    test('goes on after the server closes the channel for its token', () async {
      final before = client.realtime.getChannels().single;
      await client.realtime.setAuth('expired');
      await next();
      expect(client.realtime.getChannels().single, isNot(same(before)));
      await reaches('t');
    });
  });
}

/// Loses the answer of the first push.
class _LosesAnswers implements SyncApi {
  _LosesAnswers(this._api);

  final SyncApi _api;
  SyncRows? lost;

  @override
  Future<SyncRows> push(SyncRows changes) async {
    final kept = await _api.push(changes);
    if (lost != null) return kept;
    lost = changes;
    throw const Offline();
  }

  @override
  Future<Pulled> pull(int since) => _api.pull(since);

  @override
  Stream<void> get changes => _api.changes;
}
