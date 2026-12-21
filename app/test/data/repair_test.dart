import 'dart:math';

import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/repair.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import '../sync/device.dart';
import '../sync/fake_sync_api.dart';

const workHours = Window(ClockTime(8, 0), ClockTime(16, 0));
const atWork = Schedule(weekdays: {1, 2}, frequency: Block(workHours));
const inTheGym = Schedule(
  weekdays: {6},
  frequency: Block(Window(ClockTime(18, 0), ClockTime(20, 0))),
);
const hourly = Schedule(weekdays: {}, frequency: Every(60));
const hourlyAtWork = Schedule(
  weekdays: {1, 2},
  frequency: Every(60, window: workHours),
);

/// When every stored row changed last.
final stored = DateTime.utc(2026, 12, 21, 8);
final repaired = stored.add(const Duration(microseconds: 1));

String ownScheduleId(String entryId, [String suffix = '']) => const Uuid().v5(
  Namespace.url.value,
  'el-patron:own-schedule:$entryId$suffix',
);

/// Work with a task that borrows its days and hours, one that has its own, and
/// one that does not need them.
final plan = Routine(
  id: 'r',
  name: 'Plan',
  entries: [
    RoutineEntry(
      id: 'e-work',
      task: task('work', usual: atWork),
    ),
    RoutineEntry(
      id: 'e-stretch',
      task: task('stretch', usual: hourly),
      blockEntryId: 'e-work',
    ),
    RoutineEntry(
      id: 'e-water',
      task: task('water'),
      blockEntryId: 'e-work',
      ownSchedule: hourly,
    ),
    RoutineEntry(
      id: 'e-english',
      task: task('english', usual: evenings),
      blockEntryId: 'e-work',
    ),
  ],
);

void main() {
  late FakeServer server;
  setUp(() => server = FakeServer());

  Device<FakeSyncApi> device() => Device(FakeSyncApi(server));

  /// Changes a row as a download does, without telling anyone.
  Future<void> change(
    Device device,
    String table,
    String id,
    Map<String, Object?> columns,
  ) => device.db.customStatement(
    'UPDATE $table SET ${columns.keys.map((c) => '$c = ?').join(', ')} '
    'WHERE id = ?',
    [...columns.values, id],
  );

  Future<void> delete(Device device, String table, String id) =>
      change(device, table, id, {'deleted_at': stored.toIso8601String()});

  /// A device where all is stored since [stored] and nothing waits.
  Future<Device<FakeSyncApi>> withPlan([Routine? routine]) async {
    final it = device();
    for (final entry in (routine ?? plan).entries) {
      await it.tasks.save(entry.task);
    }
    await it.routines.save(routine ?? plan);
    for (final table in const [
      'tasks',
      'schedules',
      'routines',
      'routine_entries',
    ]) {
      await it.db.customStatement('UPDATE $table SET updated_at = ?', [
        stored.toIso8601String(),
      ]);
    }
    await it.db.delete(it.db.pendingChanges).go();
    return it;
  }

  Future<RoutineEntryRow> entry(Device device, String id) => (device.db.select(
    device.db.routineEntries,
  )..where((e) => e.id.equals(id))).getSingle();

  Future<ScheduleRow> schedule(Device device, String id) => (device.db.select(
    device.db.schedules,
  )..where((s) => s.id.equals(id))).getSingle();

  Future<String> usualScheduleId(Device device, String taskId) async =>
      (await (device.db.select(
        device.db.tasks,
      )..where((t) => t.id.equals(taskId))).getSingle()).usualScheduleId!;

  Future<bool> repair(Device device) => Repair(device.db).run();

  /// Repairs, and checks that it is one batch and that a second run has nothing
  /// to do.
  Future<void> repairOnce(Device device) async {
    expect(await repair(device), isTrue);
    final batches = await device.db.select(device.db.pendingChanges).get();
    expect({for (final row in batches) row.batch}, hasLength(1));
    final rows = await device.rows();
    expect(await repair(device), isFalse);
    expect(await device.rows(), rows);
  }

  Future<void> expectNothingToRepair(Device device) async {
    final rows = await device.rows();
    expect(await repair(device), isFalse);
    expect(await device.rows(), rows);
    expect(await device.pending(), 0);
  }

  /// The entries inside Work are out, with the days and hours of [borrowed].
  Future<void> expectReleased(
    Device device, {
    required Schedule borrowed,
  }) async {
    final stretch = await entry(device, 'e-stretch');
    expect(stretch.blockEntryId, isNull);
    expect(stretch.ownScheduleId, ownScheduleId('e-stretch'));
    expect(stretch.updatedAt, repaired);
    final created = await schedule(device, stretch.ownScheduleId!);
    expect(created.toDomain(), borrowed);
    expect(created.updatedAt, repaired);

    final water = await entry(device, 'e-water');
    expect(water.blockEntryId, isNull);
    expect(water.updatedAt, repaired);
    final own = await schedule(device, water.ownScheduleId!);
    expect(own.toDomain(), borrowed);
    expect(own.updatedAt, repaired);

    final english = await entry(device, 'e-english');
    expect(english.blockEntryId, isNull);
    expect(english.ownScheduleId, isNull, reason: 'it goes on inheriting');
    expect(english.updatedAt, repaired);
  }

  group('an entry is deleted with its own schedule', () {
    test('when its task is deleted', () async {
      final it = await withPlan();
      await delete(it, 'tasks', 'water');
      await repairOnce(it);
      final water = await entry(it, 'e-water');
      expect(water.deletedAt, repaired);
      expect(water.updatedAt, repaired);
      final own = await schedule(it, water.ownScheduleId!);
      expect(own.deletedAt, repaired);
      expect(own.updatedAt, repaired);
      expect(await it.pending(), 2);
    });

    test('when its routine is deleted', () async {
      final it = await withPlan();
      await delete(it, 'routines', 'r');
      await repairOnce(it);
      for (final e in plan.entries) {
        expect((await entry(it, e.id)).deletedAt, repaired);
      }
      final own = (await entry(it, 'e-water')).ownScheduleId!;
      expect((await schedule(it, own)).deletedAt, repaired);
      expect(await it.pending(), 5, reason: 'the usual schedules stay');
    });
  });

  group('an entry leaves its block with what it borrowed', () {
    test('when the block is deleted', () async {
      final it = await withPlan();
      await delete(it, 'routine_entries', 'e-work');
      await repairOnce(it);
      await expectReleased(it, borrowed: hourlyAtWork);
    });

    test('when the schedule of the deleted block is deleted too', () async {
      final it = await withPlan(
        plan.copyWith(
          entries: [
            RoutineEntry(id: 'e-work', task: task('work'), ownSchedule: atWork),
            ...plan.entries.skip(1),
          ],
        ),
      );
      final own = (await entry(it, 'e-work')).ownScheduleId!;
      await delete(it, 'routine_entries', 'e-work');
      await delete(it, 'schedules', own);
      await repairOnce(it);
      await expectReleased(it, borrowed: hourlyAtWork);
    });

    test('when the task of the block is deleted, in the same run', () async {
      final it = await withPlan();
      final usual = await usualScheduleId(it, 'work');
      await delete(it, 'tasks', 'work');
      await delete(it, 'schedules', usual);
      await repairOnce(it);
      expect((await entry(it, 'e-work')).deletedAt, repaired);
      await expectReleased(it, borrowed: hourlyAtWork);
    });

    test('when it is no longer a block, which still has days', () async {
      final it = await withPlan();
      await change(it, 'schedules', await usualScheduleId(it, 'work'), {
        'frequency': '{"type":"exactTimes","times":[540]}',
      });
      await repairOnce(it);
      await expectReleased(
        it,
        borrowed: const Schedule(weekdays: {1, 2}, frequency: Every(60)),
      );
    });

    test('when it has no schedule any more', () async {
      final it = await withPlan();
      await change(it, 'tasks', 'work', {'usual_schedule_id': null});
      await repairOnce(it);
      for (final id in ['e-stretch', 'e-water', 'e-english']) {
        expect((await entry(it, id)).blockEntryId, isNull);
      }
      expect((await entry(it, 'e-stretch')).ownScheduleId, isNull);
    });

    test('and with a new schedule when its own is deleted', () async {
      final it = await withPlan();
      final own = (await entry(it, 'e-water')).ownScheduleId!;
      await delete(it, 'schedules', own);
      await delete(it, 'routine_entries', 'e-work');
      await repairOnce(it);
      final water = await entry(it, 'e-water');
      expect(water.ownScheduleId, ownScheduleId('e-water'));
      expect(
        (await schedule(it, water.ownScheduleId!)).toDomain(),
        hourlyAtWork,
      );
    });
  });

  group('the schedule that a repair creates', () {
    /// Stores it as an earlier repair left it, since [at].
    Future<void> leave(
      Device device,
      DateTime at, {
      String suffix = '',
      bool deleted = false,
    }) async {
      await device.db.customStatement(
        'INSERT INTO schedules (id, updated_at, deleted_at, weekdays, '
        'frequency) VALUES (?, ?, ?, 127, ?)',
        [
          ownScheduleId('e-stretch', suffix),
          at.toIso8601String(),
          deleted ? at.toIso8601String() : null,
          '{"type":"exactTimes","times":[540]}',
        ],
      );
    }

    test('takes the next id when it was deleted before', () async {
      final it = await withPlan();
      await leave(it, stored, deleted: true);
      await leave(it, stored, suffix: ':2', deleted: true);
      await delete(it, 'routine_entries', 'e-work');
      await repairOnce(it);
      final id = (await entry(it, 'e-stretch')).ownScheduleId!;
      expect(id, ownScheduleId('e-stretch', ':3'));
      expect((await schedule(it, id)).toDomain(), hourlyAtWork);
    });

    test('replaces one that is older than the entry', () async {
      final it = await withPlan();
      await leave(it, stored.subtract(const Duration(hours: 1)));
      await delete(it, 'routine_entries', 'e-work');
      await repairOnce(it);
      await expectReleased(it, borrowed: hourlyAtWork);
    });

    test('gives way to one that a person changed after the entry', () async {
      final it = await withPlan();
      final later = stored.add(const Duration(hours: 1));
      await leave(it, later);
      await delete(it, 'routine_entries', 'e-work');
      await repairOnce(it);
      final id = (await entry(it, 'e-stretch')).ownScheduleId!;
      expect(id, ownScheduleId('e-stretch'));
      final kept = await schedule(it, id);
      expect(kept.weekdays, hasLength(7));
      expect(kept.updatedAt, later);
    });
  });

  group('blocks', () {
    test('a block inside a block leaves it, and keeps what it has', () async {
      final it = await withPlan(
        plan.copyWith(
          entries: [
            ...plan.entries,
            RoutineEntry(
              id: 'e-gym',
              task: task('gym', usual: inTheGym),
            ),
          ],
        ),
      );
      await change(it, 'routine_entries', 'e-work', {
        'block_entry_id': 'e-gym',
      });
      await repairOnce(it);
      final work = await entry(it, 'e-work');
      expect(work.blockEntryId, isNull);
      expect(work.ownScheduleId, isNull);
      expect(work.updatedAt, repaired);
      expect((await entry(it, 'e-stretch')).blockEntryId, 'e-work');
      expect(await it.pending(), 1);
    });

    test('two blocks inside each other both come out', () async {
      final it = await withPlan(
        Routine(
          id: 'r',
          name: 'Plan',
          entries: [
            RoutineEntry(
              id: 'one',
              task: task('work', usual: atWork),
              blockEntryId: 'two',
            ),
            RoutineEntry(
              id: 'two',
              task: task('gym'),
              blockEntryId: 'one',
              // Without days, so it borrows them.
              ownSchedule: const Schedule(
                weekdays: {},
                frequency: Block(workHours),
              ),
            ),
          ],
        ),
      );
      await repairOnce(it);
      expect((await entry(it, 'one')).blockEntryId, isNull);
      final two = await entry(it, 'two');
      expect(two.blockEntryId, isNull);
      expect((await schedule(it, two.ownScheduleId!)).toDomain(), atWork);
    });

    test('an entry inside itself comes out', () async {
      final it = await withPlan();
      await change(it, 'routine_entries', 'e-work', {
        'block_entry_id': 'e-work',
      });
      await repairOnce(it);
      expect((await entry(it, 'e-work')).blockEntryId, isNull);
      expect((await entry(it, 'e-stretch')).blockEntryId, 'e-work');
    });
  });

  test('an entry that inherits from a task without a usual schedule stays as '
      'it is', () async {
    final it = await withPlan();
    await change(it, 'tasks', 'stretch', {'usual_schedule_id': null});
    await expectNothingToRepair(it);
  });

  test('a healthy routine needs nothing', () async {
    await expectNothingToRepair(await withPlan());
    await expectNothingToRepair(device());
  });

  group('a missing row is not repaired', () {
    Future<void> lose(Device device, String table, String id) =>
        device.db.customStatement('DELETE FROM $table WHERE id = ?', [id]);

    for (final (table, id) in [
      ('tasks', 'water'),
      ('tasks', 'work'),
      ('routines', 'r'),
      ('routine_entries', 'e-work'),
    ]) {
      test('$id of $table', () async {
        final it = await withPlan();
        await lose(it, table, id);
        await expectNothingToRepair(it);
      });
    }

    test('the schedule of a live block', () async {
      final it = await withPlan();
      await lose(it, 'schedules', await usualScheduleId(it, 'work'));
      await expectNothingToRepair(it);
    });

    test('who needs the missing schedule of a deleted block waits for it, and '
        'the others leave', () async {
      final it = await withPlan();
      await delete(it, 'routine_entries', 'e-work');
      final usual = await usualScheduleId(it, 'work');
      await change(it, 'tasks', 'work', {'usual_schedule_id': 'on its way'});
      await repairOnce(it);
      expect((await entry(it, 'e-english')).blockEntryId, isNull);
      expect((await entry(it, 'e-stretch')).blockEntryId, 'e-work');
      expect((await entry(it, 'e-water')).blockEntryId, 'e-work');

      await it.db.delete(it.db.pendingChanges).go();
      await change(it, 'tasks', 'work', {'usual_schedule_id': usual});
      await repairOnce(it);
      await expectReleased(it, borrowed: hourlyAtWork);
    });

    test('an entry whose own schedule is missing waits for it', () async {
      final it = await withPlan();
      await delete(it, 'routine_entries', 'e-work');
      await lose(it, 'schedules', (await entry(it, 'e-water')).ownScheduleId!);
      expect(await repair(it), isTrue);
      expect((await entry(it, 'e-water')).blockEntryId, 'e-work');
      expect(await repair(it), isFalse);
    });
  });

  test('two databases with the same rows end with the same rows, times '
      'included', () async {
    final a = await withPlan();
    await delete(a, 'tasks', 'work');
    await delete(a, 'tasks', 'english');
    final b = device();
    // The same rows, stored in another order and at another moment.
    for (final MapEntry(key: table, value: ofTable)
        in (await a.rows()).entries) {
      for (final row in ofTable.reversed) {
        await b.store.applyDownloaded({
          table: [
            {
              for (final MapEntry(:key, :value) in row.entries)
                key: value is DateTime ? value.toIso8601String() : value,
            },
          ],
        });
      }
    }
    expect(await b.rows(), await a.rows());
    expect(await repair(a), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(await repair(b), isTrue);
    expect(await b.rows(), await a.rows());
  });

  test('a second run changes nothing', () async {
    final it = await withPlan();
    await delete(it, 'tasks', 'work');
    await delete(it, 'tasks', 'english');
    await repairOnce(it);
  });

  mixesAreRepaired(() async => (device(), device()));

  test('an edit made with a slow clock beats the repair', () async {
    final a = device();
    final b = device();
    // The clock of this PC, which stamps, is an hour behind the other rows.
    server.now = () => DateTime.now().add(const Duration(hours: 2));
    await savePlan(a);
    for (final table in ['routine_entries', 'schedules']) {
      await a.db.customStatement('UPDATE $table SET updated_at = ?', [
        DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
      ]);
    }
    await a.sync();
    await b.sync();

    await b.tasks.save(task('other', usual: evenings));
    await b.routines.update(
      'r',
      (latest) => latest.copyWith(
        entries: [
          for (final e in latest.entries)
            e.id == 'inside'
                ? RoutineEntry(
                    id: e.id,
                    task: task('other', usual: evenings),
                    blockEntryId: e.blockEntryId,
                  )
                : e,
        ],
      ),
    );
    // The repair of the other one arrives first.
    await change(a, 'routine_entries', 'block', {
      'deleted_at': stored.toIso8601String(),
    });
    expect(await repair(a), isTrue);
    await a.sync();
    await b.sync();
    expect((await entry(b, 'inside')).taskId, 'other');
    await a.sync();
    expect((await entry(a, 'inside')).taskId, 'other');
  });

  for (var seed = 0; seed < 40; seed++) {
    test('three devices that do anything end the same, $seed', () async {
      final random = Random(seed);
      T any<T>(List<T> from) => from[random.nextInt(from.length)];
      final devices = [for (var i = 0; i < 3; i++) device()];
      for (final d in devices) {
        d.repair = () => Repair(d.db).run();
      }
      const taskIds = ['t0', 't1', 't2', 't3'];
      const entryIds = ['e0', 'e1', 'e2', 'e3', 'e4'];
      const schedules = [null, atWork, inTheGym, hourly, evenings];
      for (final id in taskIds) {
        await devices.first.tasks.save(task(id, usual: any(schedules)));
      }
      for (final id in const ['r0', 'r1']) {
        await devices.first.routines.save(
          Routine(id: id, name: id, entries: const []),
        );
      }
      for (final d in devices) {
        await d.sync();
      }

      Future<void> act(Device<FakeSyncApi> d, int i) async {
        final all = await d.tasks.watchAll().first;
        final routines = await d.routines.watchAll().first;
        switch (random.nextInt(14)) {
          case 0 when all.isNotEmpty && random.nextInt(3) == 0:
            await d.tasks.delete(any(all).id);
          case 1 when routines.isNotEmpty && random.nextInt(4) == 0:
            await d.routines.delete(any(routines).id);
          case 2 || 3 when all.isNotEmpty:
            try {
              // Often without a usual schedule, or with another name.
              final old = any(all);
              await d.tasks.save(
                task(
                  old.id,
                  name: random.nextBool() ? old.name : 'Name $i',
                  usual: random.nextInt(3) == 0 ? null : any(schedules),
                ),
              );
            } on Exception {
              // Refused: a block with tasks inside.
            }
          case 4 || 5 when routines.isNotEmpty:
            // Back to the usual schedule.
            final routine = any(routines);
            final own = [
              for (final e in routine.entries)
                if (!e.inherits) e.id,
            ];
            if (own.isEmpty) return;
            final id = any(own);
            await d.routines.save(
              routine.copyWith(
                entries: [
                  for (final e in routine.entries)
                    e.id == id
                        ? RoutineEntry(
                            id: e.id,
                            task: e.task,
                            blockEntryId: e.blockEntryId,
                          )
                        : e,
                ],
              ),
            );
          case _ when all.isNotEmpty && routines.isNotEmpty:
            final routine = any(routines);
            final id = '${routine.id}-${any(entryIds)}';
            final others = [
              for (final e in routine.entries)
                if (e.id != id) e,
            ];
            await d.routines.save(
              routine.copyWith(
                entries: [
                  ...others,
                  if (random.nextInt(5) > 0)
                    RoutineEntry(
                      id: id,
                      task: any(all),
                      blockEntryId: others.isEmpty || random.nextInt(4) == 0
                          ? null
                          : any(others).id,
                      ownSchedule: any(schedules),
                    ),
                ]..shuffle(random),
              ),
            );
        }
      }

      for (var i = 0; i < 40; i++) {
        final d = any(devices);
        if (random.nextInt(3) == 0) {
          // Another one syncs between its steps.
          final other = any(devices);
          d.api.afterPull = other == d || random.nextBool()
              ? null
              : () async {
                  d.api.afterPull = null;
                  await other.sync();
                };
          await d.sync();
          d.api.afterPull = null;
        } else {
          await act(d, i);
        }
      }
      for (var i = 0; i < 3; i++) {
        for (final d in devices) {
          await d.sync();
        }
      }
      final revision = server.revision;
      for (final d in devices) {
        await d.sync();
        expect(await d.pending(), 0);
        expect(await d.rows(), await devices.first.rows());
        expect(await repair(d), isFalse);
      }
      final rows = await devices.first.rows();
      final deleted = {
        for (final s in rows['schedules']!)
          if (s['deleted_at'] != null) s['id'],
      };
      for (final e in rows['routine_entries']!) {
        if (e['deleted_at'] != null) continue;
        expect(deleted, isNot(contains(e['own_schedule_id'])));
      }
      for (final t in rows['tasks']!) {
        if (t['deleted_at'] != null) continue;
        expect(deleted, isNot(contains(t['usual_schedule_id'])));
      }
      for (final routine in await devices.first.routines.watchAll().first) {
        for (final e in routine.entries) {
          if (e.blockEntryId == null) continue;
          expect(routine.blockOf(e)?.isBlock, isTrue, reason: e.id);
          expect(e.isBlock, isFalse, reason: e.id);
        }
      }
      expect(server.revision, revision, reason: 'nobody answers any more');
    });
  }
}
