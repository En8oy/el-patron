import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/refusals.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

const evenings = Schedule(
  weekdays: {1, 3},
  frequency: ExactTimes([ClockTime(19, 0)]),
);

/// Without a usual schedule, so saving it writes one row.
Task task(String id, {String? name, Schedule? usual}) => Task(
  id: id,
  name: name ?? id,
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: usual,
);

Routine routine(String id, List<RoutineEntry> entries) =>
    Routine(id: id, name: id, entries: entries);

/// A task as the server sends it.
SyncRow serverTask(
  String id, {
  String name = 'From the server',
  required String updatedAt,
  String? deletedAt,
}) => {
  'id': id,
  'updated_at': updatedAt,
  'deleted_at': deletedAt,
  'name': name,
  'type': 'other',
  'closing': 'optionalNote',
  'goal': null,
  'messages': '[]',
  'steps': '[]',
  'usual_schedule_id': null,
  'supervision': null,
  'alert': null,
};

const past = '2020-01-01T00:00:00+00:00';
const future = '2100-01-01T00:00:00+00:00';

void main() {
  late AppDatabase db;
  late SyncStore store;
  late TaskRepository tasks;
  late RoutineRepository routines;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = SyncStore(db);
    tasks = TaskRepository(db);
    routines = RoutineRepository(db);
  });
  tearDown(() => db.close());

  /// The names of the waiting rows as `table/id`, batch by batch.
  Future<List<Set<String>>> batches() async {
    final found = <int, Set<String>>{};
    for (final row
        in await db
            .customSelect('SELECT * FROM pending_changes ORDER BY batch')
            .get()) {
      found
          .putIfAbsent(row.read('batch'), () => {})
          .add(
            '${row.read<String>('table_name')}/${row.read<String>('row_id')}',
          );
    }
    return found.values.toList();
  }

  Future<Map<String, Object?>> raw(String table, String id) async =>
      (await db
              .customSelect("SELECT * FROM $table WHERE id = '$id'")
              .getSingle())
          .data;

  Future<void> setTime(String table, String id, String updatedAt) =>
      db.customStatement('UPDATE $table SET updated_at = ? WHERE id = ?', [
        updatedAt,
        id,
      ]);

  /// Leaves nothing waiting, as after a sync.
  Future<void> sendAll() async {
    for (;;) {
      final sent = await store.nextToSend();
      if (sent.isEmpty) return;
      await store.markSent(sent);
    }
  }

  Set<String> ids(SyncRows rows, String table) => {
    for (final row in rows[table] ?? const <SyncRow>[]) row['id']! as String,
  };

  group('listing', () {
    test('a save is one batch, also when a row was already waiting', () async {
      await tasks.save(task('a', usual: evenings));
      await tasks.save(task('b'));
      final usual = (await raw('tasks', 'a'))['usual_schedule_id'];
      expect(await batches(), [
        {'tasks/a', 'schedules/$usual'},
        {'tasks/b'},
      ]);

      // Changes only the task, and its schedule goes along.
      await tasks.save(task('a', name: 'A', usual: evenings));
      expect(await batches(), [
        {'tasks/b'},
        {'tasks/a', 'schedules/$usual'},
      ]);
    });

    test('a save that touches several batches joins them all', () async {
      await tasks.save(task('a'));
      await tasks.save(task('b'));
      await tasks.save(task('c'));
      await db.saving(() async {
        await tasks.save(task('a', name: 'A'));
        await tasks.save(task('b', name: 'B'));
      });
      expect(await batches(), [
        {'tasks/c'},
        {'tasks/a', 'tasks/b'},
      ]);
    });

    test('a routine and its entries are one batch', () async {
      await tasks.save(task('a'));
      await sendAll();
      await routines.save(
        routine('r', [
          RoutineEntry(id: 'e1', task: task('a')),
          RoutineEntry(id: 'e2', task: task('a'), ownSchedule: evenings),
        ]),
      );
      final own = (await raw('routine_entries', 'e2'))['own_schedule_id'];
      expect(await batches(), [
        {
          'routines/r',
          'routine_entries/e1',
          'routine_entries/e2',
          'schedules/$own',
        },
      ]);
    });

    test('deleting a task is one batch with what it changes', () async {
      await tasks.save(task('a', usual: evenings));
      await routines.save(
        routine('r', [RoutineEntry(id: 'e', task: task('a'))]),
      );
      final usual = (await raw('tasks', 'a'))['usual_schedule_id'];
      await sendAll();
      await tasks.delete('a');
      expect(await batches(), [
        {'routine_entries/e', 'schedules/$usual', 'tasks/a'},
      ]);
    });

    test('each put outside of a save is a batch of its own', () async {
      const row = RoutinesCompanion(name: Value('R'));
      await db.put(db.routines, 'a', row);
      await db.put(db.routines, 'b', row);
      await db.softDelete(db.routines, ['b']);
      await routines.pause();
      expect(await batches(), [
        {'routines/a'},
        {'routines/b'},
        {startsWith('activations/')},
      ]);
    });

    test('a save that changes nothing lists nothing', () async {
      await tasks.save(task('a', usual: evenings));
      await sendAll();
      await tasks.save(task('a', usual: evenings));
      await tasks.delete('unknown');
      expect(await batches(), isEmpty);
    });

    test('a save that fails lists nothing', () async {
      await expectLater(
        db.saving(() async {
          await tasks.save(task('a'));
          throw Exception('disk full');
        }),
        throwsException,
      );
      expect(await batches(), isEmpty);
      expect(await tasks.watchAll().first, isEmpty);
    });

    test('a part that fails inside a save leaves the rest', () async {
      await db.saving(() async {
        await expectLater(
          db.saving(() async {
            await tasks.save(task('a'));
            throw Exception('refused');
          }),
          throwsException,
        );
        await tasks.save(task('b'));
        await tasks.save(task('c'));
      });
      expect(await batches(), [
        {'tasks/b', 'tasks/c'},
      ]);
    });

    test('the settings of the device are not listed', () async {
      await SettingsRepository(db).setLanguage(AppLanguage.spanish);
      expect(await batches(), isEmpty);
    });
  });

  group('the time of a change', () {
    test('a slow clock does not go back in time', () async {
      const later = '2100-01-01T00:00:00.000Z';
      await tasks.save(task('a'));
      await setTime('tasks', 'a', later);
      await tasks.save(task('a', name: 'A'));
      final edited = await raw('tasks', 'a');
      expect(edited['updated_at'], '2100-01-01T00:00:00.001Z');
      expect(edited['name'], 'A');

      await tasks.delete('a');
      final deleted = await raw('tasks', 'a');
      expect(deleted['updated_at'], '2100-01-01T00:00:00.002Z');
      expect(deleted['deleted_at'], '2100-01-01T00:00:00.002Z');
    });

    test('is now when the stored one is earlier', () async {
      await tasks.save(task('a'));
      await setTime('tasks', 'a', '2020-01-01T02:00:00.000 +02:00');
      final before = DateTime.now().toUtc();
      await tasks.save(task('a', name: 'A'));
      final row = await db.select(db.tasks).getSingle();
      expect(row.updatedAt.isBefore(before), isFalse);
      expect(row.updatedAt.isAfter(DateTime.now()), isFalse);
    });

    test('can be given, and the rows wait in one batch', () async {
      await tasks.save(task('a'));
      await tasks.save(task('b'));
      await sendAll();
      final row = await (db.select(
        db.tasks,
      )..where((t) => t.id.equals('a'))).getSingle();
      final at = DateTime.utc(2026, 1, 2, 3, 4, 5, 6, 7);
      await db.saving(() async {
        await db.put(db.tasks, 'a', row.copyWith(name: 'Repaired'), at: at);
        await db.softDelete(db.tasks, ['b'], at: at);
      });
      const text = '2026-01-02T03:04:05.006007Z';
      expect((await raw('tasks', 'a'))['updated_at'], text);
      expect((await raw('tasks', 'a'))['name'], 'Repaired');
      expect((await raw('tasks', 'b'))['updated_at'], text);
      expect((await raw('tasks', 'b'))['deleted_at'], text);
      expect(await batches(), [
        {'tasks/a', 'tasks/b'},
      ]);
    });
  });

  group('a deletion is final', () {
    test('for a row', () async {
      const row = RoutinesCompanion(name: Value('R'));
      await db.put(db.routines, 'r', row);
      await db.softDelete(db.routines, ['r']);
      final deleted = await raw('routines', 'r');
      await expectLater(db.put(db.routines, 'r', row), throwsStateError);
      await db.softDelete(db.routines, ['r']);
      expect(await raw('routines', 'r'), deleted);
    });

    test('for a task', () async {
      await tasks.save(task('a', usual: evenings));
      await tasks.delete('a');
      await sendAll();
      await expectLater(
        tasks.save(task('a', name: 'A', usual: evenings)),
        throwsA(isA<TaskGone>()),
      );
      expect(await tasks.watchAll().first, isEmpty);
      expect(await batches(), isEmpty);
    });

    test('for a routine', () async {
      await routines.save(routine('r', []));
      await routines.delete('r');
      await expectLater(
        routines.save(routine('r', [])),
        throwsA(isA<RoutineGone>()),
      );
      expect(await routines.watchAll().first, isEmpty);
    });

    test('for an entry, which is left out of its routine', () async {
      await tasks.save(task('a'));
      final before = routine('r', [
        RoutineEntry(id: 'e1', task: task('a')),
        RoutineEntry(id: 'e2', task: task('a')),
      ]);
      await routines.save(before);
      await routines.removeEntry('e1');
      await routines.save(before);
      final stored = await routines.watch('r').first;
      expect([for (final e in stored!.entries) e.id], ['e2']);
      expect((await raw('routine_entries', 'e1'))['deleted_at'], isNotNull);
    });

    test('for a schedule, which gets a new id', () async {
      final id = await db.putSchedule(null, evenings);
      await db.softDelete(db.schedules, [id]);
      final next = await db.putSchedule(id, evenings);
      expect(next, isNot(id));
      expect((await raw('schedules', id))['deleted_at'], isNotNull);
      expect((await raw('schedules', next))['deleted_at'], isNull);
    });
  });

  group('sending', () {
    test('nothing waits at first', () async {
      expect(await store.nextToSend(), isEmpty);
      expect(await store.watchPending().first, 0);
    });

    test('gives whole batches, oldest first', () async {
      for (final id in ['a', 'b', 'c']) {
        await tasks.save(task(id, usual: evenings));
      }
      final first = await store.nextToSend(atLeast: 3);
      expect(ids(first, 'tasks'), {'a', 'b'});
      expect(first['schedules'], hasLength(2));
      await store.markSent(first);

      final second = await store.nextToSend(atLeast: 3);
      expect(ids(second, 'tasks'), {'c'});
      await store.markSent(second);
      expect(await store.nextToSend(), isEmpty);
    });

    test('never gives more rows than the server takes', () async {
      for (final id in ['a', 'b', 'c']) {
        await tasks.save(task(id));
      }
      final first = await store.nextToSend(atLeast: 10, atMost: 2);
      expect(ids(first, 'tasks'), {'a', 'b'});
      await store.markSent(first);
      expect(ids(await store.nextToSend(atMost: 2), 'tasks'), {'c'});
    });

    test(
      'leaves for the next request a save that would pass the limit',
      () async {
        await tasks.save(task('a'));
        await tasks.save(task('b', usual: evenings));
        final first = await store.nextToSend(atLeast: 10, atMost: 2);
        expect(ids(first, 'tasks'), {'a'});
        expect(first.containsKey('schedules'), isFalse);
        await store.markSent(first);
        final second = await store.nextToSend(atLeast: 10, atMost: 2);
        expect(ids(second, 'tasks'), {'b'});
        expect(second['schedules'], hasLength(1));
      },
    );

    test('splits only a save that alone passes the limit', () async {
      await tasks.save(task('a', usual: evenings));
      final first = await store.nextToSend(atMost: 1);
      expect(first.values.expand((rows) => rows), hasLength(1));
      await store.markSent(first);
      final second = await store.nextToSend(atMost: 1);
      expect(second.values.expand((rows) => rows), hasLength(1));
      await store.markSent(second);
      expect(await store.pending(), 0);
    });

    test(
      'keeps waiting a row with a field larger than the server takes',
      () async {
        await tasks.save(task('long', name: 'é' * 30));
        await tasks.save(task('short', name: 'short'));
        // Thirty characters, but sixty bytes. No other field takes 50.
        final sent = await store.nextToSend(maxFieldBytes: 50);
        expect(ids(sent, 'tasks'), {'short'});
        await store.markSent(sent);
        expect(await store.nextToSend(maxFieldBytes: 50), isEmpty);
        expect(await store.pending(), 1);
        expect(ids(await store.nextToSend(), 'tasks'), {'long'});
      },
    );

    test('has the limits of the server', () {
      final server = File(
        '../supabase/migrations/20261222000003_write_limits.sql',
      ).readAsStringSync();
      expect(server, contains('if v_rows > $maxRowsPerPush then'));
      expect(server, contains(') > $maxFieldBytes'));
    });

    test('gives every column as the server takes it', () async {
      const supervised = Task(
        id: 'a',
        name: 'A',
        type: TaskType.exercise,
        closing: Closing.quantity,
        goal: Minutes(45),
        messages: ['Move'],
        supervision: Supervision(parts: [Part(name: 'Squats', reps: 3)]),
      );
      await tasks.save(supervised);
      final sent = await store.nextToSend();
      expect(sent.keys, ['tasks']);
      final row = sent['tasks']!.single;
      expect(row, await raw('tasks', 'a'));
      expect(row['goal'], '{"type":"minutes","value":45}');
      expect(row['messages'], '["Move"]');
      expect(row['updated_at'], endsWith('Z'));
      expect(row.containsKey('deleted_at'), isTrue);
    });

    test('gives times of old versions in UTC, and forgets them', () async {
      await routines.pause();
      await db.customStatement('UPDATE activations SET started_at = ?', [
        '2026-12-15T15:30:00.000 +05:00',
      ]);
      final sent = await store.nextToSend();
      expect(
        sent['activations']!.single['started_at'],
        '2026-12-15T10:30:00.000Z',
      );
      await store.markSent(sent);
      expect(await batches(), isEmpty);
    });

    test('a change made while sending keeps waiting', () async {
      await tasks.save(task('a', usual: evenings));
      final sent = await store.nextToSend();
      await tasks.save(task('a', name: 'A', usual: evenings));
      await store.markSent(sent);
      expect(await batches(), [
        {'tasks/a'},
      ]);
      expect((await store.nextToSend())['tasks']!.single['name'], 'A');
    });

    test('times are compared as moments', () async {
      await tasks.save(task('a'));
      await setTime('tasks', 'a', '2026-01-01T00:00:00.120Z');
      final row = (await store.nextToSend())['tasks']!.single;
      await store.markSent({
        'tasks': [
          {...row, 'updated_at': '2026-01-01T00:00:00.12+00:00'},
        ],
      });
      expect(await batches(), isEmpty);
    });

    test('tells how many rows wait, also when one changes again', () async {
      final counts = <int>[];
      final listening = store.watchPending().listen(counts.add);
      addTearDown(listening.cancel);
      await pumpEventQueue();
      await tasks.save(task('a', usual: evenings));
      await pumpEventQueue();
      await tasks.save(task('a', name: 'A', usual: evenings));
      await pumpEventQueue();
      await sendAll();
      await pumpEventQueue();
      expect(counts, [0, 2, 2, 0]);
    });

    test('the answer and what was sent go in one transaction', () async {
      await tasks.save(task('a'));
      await tasks.save(task('b'));
      final sent = await store.nextToSend();
      final answer = {
        'tasks': [serverTask('a', updatedAt: future)],
      };
      await expectLater(
        db.transaction(() async {
          await store.applyDownloaded(answer);
          await store.markSent(sent);
          throw Exception('closed');
        }),
        throwsException,
      );
      expect(await batches(), hasLength(2));
      expect((await raw('tasks', 'a'))['name'], 'a');

      await db.transaction(() async {
        await store.applyDownloaded(answer);
        await store.markSent(sent);
      });
      expect(await batches(), isEmpty);
      expect((await raw('tasks', 'a'))['name'], 'From the server');
    });
  });

  group('downloading', () {
    test('stores new rows of every table, without listing them', () async {
      const at = '2026-12-21T10:00:00.12+00:00';
      const common = {'updated_at': at, 'deleted_at': null};
      await store.applyDownloaded({
        // Out of order: nothing depends on it.
        'activations': [
          {
            'id': 'act',
            ...common,
            'routine_id': 'r',
            'started_at': '2026-12-21T09:00:00+00:00',
            'until': '2026-12-24',
          },
        ],
        'routine_entries': [
          {
            'id': 'e',
            ...common,
            'routine_id': 'r',
            'task_id': 'a',
            'block_entry_id': null,
            'own_schedule_id': 's',
            'position': 0,
          },
        ],
        'routines': [
          {'id': 'r', ...common, 'name': 'r'},
        ],
        'schedules': [
          {
            'id': 's',
            ...common,
            'weekdays': 5,
            'frequency': '{"type":"exactTimes","times":[1140]}',
            'reminder_minutes': null,
          },
        ],
        'tasks': [serverTask('a', name: 'a', updatedAt: at)],
      }, revision: 7);

      expect(await routines.watchAll().first, [
        routine('r', [
          RoutineEntry(id: 'e', task: task('a'), ownSchedule: evenings),
        ]),
      ]);
      expect(
        (await raw('tasks', 'a'))['updated_at'],
        '2026-12-21T10:00:00.120Z',
      );
      final activation = await raw('activations', 'act');
      expect(activation['started_at'], '2026-12-21T09:00:00.000Z');
      expect(activation['until'], '2026-12-24');
      expect(await store.revision(), 7);
      expect(await batches(), isEmpty);
    });

    test('a row that does not wait takes the one of the server', () async {
      await tasks.save(task('a'));
      await sendAll();
      // Even an earlier one: the server knows better.
      await store.applyDownloaded({
        'tasks': [serverTask('a', updatedAt: past)],
      });
      final row = await raw('tasks', 'a');
      expect(row['name'], 'From the server');
      expect(row['updated_at'], '2020-01-01T00:00:00.000Z');
    });

    test('a downloaded deletion beats a waiting edit', () async {
      await tasks.save(task('a'));
      await store.applyDownloaded({
        'tasks': [serverTask('a', updatedAt: past, deletedAt: past)],
      });
      expect(await tasks.watchAll().first, isEmpty);
      expect(
        (await raw('tasks', 'a'))['updated_at'],
        '2020-01-01T00:00:00.000Z',
      );
      expect(await batches(), isEmpty);
    });

    test('a waiting deletion beats a downloaded edit', () async {
      await tasks.save(task('a'));
      await tasks.delete('a');
      final deleted = await raw('tasks', 'a');
      await store.applyDownloaded({
        'tasks': [serverTask('a', updatedAt: future)],
      });
      expect(await raw('tasks', 'a'), deleted);
      expect(await batches(), [
        {'tasks/a'},
      ]);
    });

    test('the newer of two edits wins', () async {
      for (final id in ['old', 'new']) {
        await tasks.save(task(id));
      }
      await store.applyDownloaded({
        'tasks': [
          serverTask('old', updatedAt: past),
          serverTask('new', updatedAt: future),
        ],
      });
      expect((await raw('tasks', 'old'))['name'], 'old');
      expect((await raw('tasks', 'new'))['name'], 'From the server');
      expect(await batches(), [
        {'tasks/old'},
      ]);
    });

    test('moments decide, not texts, and a tie goes to the server', () async {
      for (final id in ['tie', 'later', 'earlier']) {
        await tasks.save(task(id));
      }
      await setTime('tasks', 'tie', '2026-01-01T05:00:00.120 +05:00');
      // Their texts sort the other way round.
      await setTime('tasks', 'later', '2026-01-01T00:30:00.000 -05:00');
      await setTime('tasks', 'earlier', '2026-01-01T04:00:00.000 +05:00');
      await store.applyDownloaded({
        'tasks': [
          serverTask('tie', updatedAt: '2026-01-01T00:00:00.12+00:00'),
          serverTask('later', updatedAt: '2026-01-01T01:00:00+00:00'),
          serverTask('earlier', updatedAt: '2026-01-01T00:00:00+00:00'),
        ],
      });
      expect((await raw('tasks', 'tie'))['name'], 'From the server');
      expect((await raw('tasks', 'later'))['name'], 'later');
      expect((await raw('tasks', 'earlier'))['name'], 'From the server');
      expect(await batches(), [
        {'tasks/later'},
      ]);
    });

    test('keeps how a task alerts when the row does not say it', () async {
      await store.applyDownloaded({
        'tasks': [
          {...serverTask('a', updatedAt: past), 'alert': 'fullScreen'},
        ],
      });
      await store.applyDownloaded({
        'tasks': [
          serverTask('a', name: 'Renamed', updatedAt: future)..remove('alert'),
        ],
      });
      final stored = await raw('tasks', 'a');
      expect(stored['name'], 'Renamed');
      expect(stored['alert'], 'fullScreen');
    });

    test('ignores what this version does not know', () async {
      await store.applyDownloaded({
        'tasks': [
          {...serverTask('a', updatedAt: past), 'color': 'red'},
        ],
        'notes': [
          {'id': 'n'},
        ],
      });
      expect((await raw('tasks', 'a'))['name'], 'From the server');
    });

    test('is stored whole or not at all, with its revision', () async {
      await store.applyDownloaded({}, revision: 3);
      await expectLater(
        store.applyDownloaded({
          'tasks': [
            serverTask('a', updatedAt: past),
            {'id': 'b', 'updated_at': past},
          ],
        }, revision: 4),
        throwsA(anything),
      );
      expect(await tasks.watchAll().first, isEmpty);
      expect(await store.revision(), 3);
      await store.applyDownloaded({});
      expect(await store.revision(), 3);
    });

    test('the screens see it', () async {
      final expectation = expectLater(
        tasks.watchAll().map((all) => [for (final t in all) t.name]),
        emitsInOrder([
          isEmpty,
          emitsThrough(['From the server']),
        ]),
      );
      await pumpEventQueue();
      await store.applyDownloaded({
        'tasks': [serverTask('a', updatedAt: past)],
      });
      await expectation;
    });
  });

  group('a fast clock', () {
    final now = DateTime.utc(2026, 12, 21, 10);
    const ahead = Duration(hours: 1);

    test('moves back only the waiting times after now', () async {
      for (final id in ['sent', 'fast', 'right']) {
        await tasks.save(task(id));
        if (id == 'sent') await sendAll();
      }
      await setTime('tasks', 'sent', '2026-12-21T10:59:00.000Z');
      await setTime('tasks', 'fast', '2026-12-21T10:59:00.000Z');
      // Before now, though its text is later.
      await setTime('tasks', 'right', '2026-12-21T14:00:00.000 +05:00');
      await store.correctClock(ahead: ahead, now: now);
      expect(
        {
          for (final id in ['sent', 'fast', 'right'])
            id: (await raw('tasks', id))['updated_at'],
        },
        {
          'sent': '2026-12-21T10:59:00.000Z',
          'fast': '2026-12-21T09:59:00.000Z',
          'right': '2026-12-21T14:00:00.000 +05:00',
        },
      );
      expect(await batches(), [
        {'tasks/fast'},
        {'tasks/right'},
      ]);
    });

    for (final (name, ahead) in [
      ('a clock that is right again', Duration.zero),
      ('one still a little ahead', const Duration(minutes: 5)),
    ]) {
      test('leaves no waiting time after now, with $name', () async {
        await tasks.save(task('edited'));
        await tasks.save(task('deleted'));
        await tasks.delete('deleted');
        await tasks.save(task('earlier'));
        // Saved while the clock was days ahead.
        await setTime('tasks', 'edited', '2026-12-25T10:00:00.000Z');
        await db.customStatement(
          'UPDATE tasks SET updated_at = ?1, deleted_at = ?1 WHERE id = ?2',
          ['2026-12-25T10:00:00.000Z', 'deleted'],
        );
        await setTime('tasks', 'earlier', '2026-12-21T09:00:00.000Z');
        await store.correctClock(ahead: ahead, now: now);
        const atNow = '2026-12-21T10:00:00.000Z';
        expect((await raw('tasks', 'edited'))['updated_at'], atNow);
        expect((await raw('tasks', 'deleted'))['updated_at'], atNow);
        expect((await raw('tasks', 'deleted'))['deleted_at'], atNow);
        expect(
          (await raw('tasks', 'earlier'))['updated_at'],
          '2026-12-21T09:00:00.000Z',
        );
        expect(await batches(), hasLength(3));

        // Called before every send: what was corrected stays.
        final sent = await store.nextToSend();
        await store.correctClock(
          ahead: ahead,
          now: now.add(const Duration(seconds: 1)),
        );
        expect(await store.nextToSend(), sent);
      });
    }

    test('moves back a deletion too, and keeps the batch', () async {
      await db.saving(() async {
        await tasks.save(task('a'));
        await tasks.save(task('b'));
      });
      await tasks.delete('a');
      await db.customStatement(
        'UPDATE tasks SET updated_at = ?1, deleted_at = ?1 WHERE id = ?2',
        ['2026-12-21T10:30:00.000001Z', 'a'],
      );
      await setTime('tasks', 'b', '2026-12-21T09:00:00.000Z');
      await store.correctClock(ahead: ahead, now: now);
      final row = await raw('tasks', 'a');
      expect(row['updated_at'], '2026-12-21T09:30:00.000001Z');
      expect(row['deleted_at'], '2026-12-21T09:30:00.000001Z');
      expect(await batches(), [
        {'tasks/a', 'tasks/b'},
      ]);
      // Repeating sends the same.
      expect(await store.nextToSend(), await store.nextToSend());
    });
  });

  group('the account', () {
    test('is remembered', () async {
      expect(await store.revision(), 0);
      expect(await store.owner(), isNull);
      expect(await store.ownerEmail(), isNull);
      expect(await store.lastSync(), isNull);

      await store.setOwner('person', 'ana@example.com');
      await store.setOwner('other', 'eva@example.com');
      final at = DateTime(2026, 12, 21, 10, 30);
      await store.setLastSync(at);
      expect(await store.owner(), 'other');
      expect(await store.ownerEmail(), 'eva@example.com');
      expect((await store.lastSync())!.isAtSameMomentAs(at), isTrue);
    });

    test('clearing the account keeps the language', () async {
      await tasks.save(task('a', usual: evenings));
      await routines.save(
        routine('r', [RoutineEntry(id: 'e', task: task('a'))]),
      );
      await routines.play('r');
      await store.setOwner('person', 'ana@example.com');
      await store.setLastSync(DateTime.now());
      await store.applyDownloaded({}, revision: 9);
      final settings = SettingsRepository(db);
      await settings.setLanguage(AppLanguage.spanish);

      final cleared = expectLater(
        tasks.watchAll().map((all) => all.length),
        emitsInOrder([1, emitsThrough(0)]),
      );
      await pumpEventQueue();
      await store.clearAccount();
      await cleared;
      for (final table in SyncStore.syncedTables) {
        expect(
          await db.customSelect('SELECT * FROM $table').get(),
          isEmpty,
          reason: table,
        );
      }
      expect(await batches(), isEmpty);
      expect(await store.revision(), 0);
      expect(await store.owner(), isNull);
      expect(await store.ownerEmail(), isNull);
      expect(await store.lastSync(), isNull);
      expect(await settings.watchLanguage().first, AppLanguage.spanish);
    });

    test('the first owner takes what was made without an account', () async {
      await tasks.save(task('a'));
      await store.setOwner('person', 'ana@example.com');
      expect(await store.pending(), 1);
    });

    test('the next owner never takes what was left behind', () async {
      await store.setOwner('person', 'ana@example.com');
      await store.clearAccount(leaving: 'person');
      expect(await store.leaving(), 'person');
      await tasks.save(task('late'));
      await store.setOwner('other', 'eva@example.com');
      expect(await store.pending(), 0);
      expect(await tasks.watchAll().first, isEmpty);
      expect(await store.leaving(), isNull);

      // Only once: what follows is theirs, also with another email.
      await tasks.save(task('theirs'));
      await store.setOwner('other', 'eva@example.org');
      expect(await store.pending(), 1);
    });
  });
}
