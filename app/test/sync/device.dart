import 'package:drift/drift.dart' show QueryRow, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/repair.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/sync/sync_api.dart';
import 'package:el_patron/sync/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const evenings = Schedule(
  weekdays: {1, 3},
  frequency: ExactTimes([ClockTime(19, 0)]),
);

Task task(String id, {String? name, Schedule? usual}) => Task(
  id: id,
  name: name ?? id,
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: usual,
);

/// A device of a person: its database in memory, and its way to the server.
class Device<A extends SyncApi> {
  Device(
    this.api, {
    DateTime Function() now = DateTime.now,
    Future<bool> Function(Device<A> device)? repair,
    AppDatabase? db,
  }) : db = db ?? AppDatabase(NativeDatabase.memory()) {
    store = SyncStore(this.db);
    tasks = TaskRepository(this.db);
    routines = RoutineRepository(this.db);
    engine = SyncEngine(
      store,
      api,
      now: now,
      repair: () async => await this.repair?.call() ?? false,
    );
    if (repair != null) this.repair = () => repair(this);
    addTearDown(this.db.close);
    // Each device has its own.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  final A api;
  final AppDatabase db;

  /// What the engine runs after each download, if anything.
  Future<bool> Function()? repair;
  late final SyncStore store;
  late final TaskRepository tasks;
  late final RoutineRepository routines;
  late final SyncEngine engine;

  Future<void> sync() => engine.sync();

  Future<int> pending() => store.pending();

  Future<String> name(String id) async =>
      (await _task(id)).read<String>('name');

  Future<DateTime> updatedAt(String id) async =>
      (await _task(id)).read<DateTime>('updated_at').toUtc();

  Future<bool> isDeleted(String id) async =>
      (await _task(id)).data['deleted_at'] != null;

  Future<int> count(String table) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $table').getSingle())
          .read<int>('n');

  /// Saves the task as if the clock of the device said [at].
  Future<void> saveAt(DateTime at, Task task) async {
    await tasks.save(task);
    await db.customStatement('UPDATE tasks SET updated_at = ? WHERE id = ?', [
      at.toUtc().toIso8601String(),
      task.id,
    ]);
  }

  /// Every synced row, with its times as moments.
  Future<Map<String, List<Map<String, Object?>>>> rows() async => {
    for (final table in SyncStore.syncedTables)
      table: [
        for (final row
            in await db.customSelect('SELECT * FROM $table ORDER BY id').get())
          {
            for (final MapEntry(:key, :value) in row.data.entries)
              key: key.endsWith('_at') && value != null
                  ? DateTime.parse(value as String).toUtc()
                  : value,
          },
      ],
  };

  Future<QueryRow> _task(String id) =>
      db.customSelect("SELECT * FROM tasks WHERE id = '$id'").getSingle();
}

/// The cases where [open] gives two devices of the same person, that end with
/// the same rows. They are run against the fake and the real server.
void sameRowsOnBothDevices(Future<(Device, Device)> Function() open) {
  group('each device ends with the same rows', () {
    late Device a, b;

    setUp(() async {
      (a, b) = await open();
      await a.tasks.save(task('shared', usual: evenings));
      await a.sync();
      await b.sync();
      expect(await b.name('shared'), 'shared');
    });

    Future<void> settle() async {
      await a.sync();
      await b.sync();
      await a.sync();
      expect(await a.rows(), await b.rows());
      expect(await a.pending(), 0);
      expect(await b.pending(), 0);
    }

    test('changes to different rows', () async {
      await a.tasks.save(task('of-a', usual: evenings));
      await a.routines.save(
        Routine(
          id: 'r',
          name: 'Plan',
          entries: [
            RoutineEntry(
              id: 'e',
              task: task('of-a', usual: evenings),
            ),
          ],
        ),
      );
      await a.routines.play('r');
      await b.tasks.save(task('of-b'));
      await settle();
      expect(await a.name('of-b'), 'of-b');
      expect(await b.name('of-a'), 'of-a');
      expect(await b.count('routine_entries'), 1);
      expect(await b.count('activations'), 1);
    });

    test('the same row on both', () async {
      await b.tasks.save(task('shared', name: 'Older', usual: evenings));
      await a.tasks.save(task('shared', name: 'Newer', usual: evenings));
      // The older one arrives last.
      await a.sync();
      await settle();
      expect(await a.name('shared'), 'Newer');
      expect(await b.name('shared'), 'Newer');
    });

    test('delete against edit', () async {
      await a.tasks.delete('shared');
      await b.tasks.save(task('shared', name: 'Later', usual: evenings));
      // The edit is newer and arrives first, and still loses.
      await b.sync();
      await settle();
      expect(await a.isDeleted('shared'), isTrue);
      expect(await b.isDeleted('shared'), isTrue);
    });
  });
}

const _hours = Window(ClockTime(8, 0), ClockTime(16, 0));
const _block = Schedule(weekdays: {1, 2}, frequency: Block(_hours));
const _borrowing = Schedule(weekdays: {}, frequency: Every(60));
const _borrowed = Schedule(
  weekdays: {1, 2},
  frequency: Every(60, window: _hours),
);

/// Saves the routine `r`: the entry `block`, of the task `work`, and in it
/// `inside`, of `water`, that borrows its days and hours.
Future<void> savePlan(Device device) async {
  final work = task('work', usual: _block);
  final water = task('water', usual: _borrowing);
  await device.tasks.save(work);
  await device.tasks.save(water);
  await device.routines.save(
    Routine(
      id: 'r',
      name: 'Plan',
      entries: [
        RoutineEntry(id: 'block', task: work),
        RoutineEntry(id: 'inside', task: water, blockEntryId: 'block'),
      ],
    ),
  );
}

/// What two devices can break together, and how it ends on both. [open] gives
/// two devices of the same person. They are run against the fake and the real
/// server.
void mixesAreRepaired(Future<(Device, Device)> Function() open) {
  group('a mix of two devices is repaired on both', () {
    late Device a, b;

    setUp(() async {
      (a, b) = await open();
      for (final device in [a, b]) {
        device.repair = () => Repair(device.db).run();
      }
      await savePlan(a);
      await a.sync();
      await b.sync();
      expect(await a.rows(), await b.rows());
    });

    /// Both sync, the second to do it first, and the routine as both see it.
    Future<Routine?> settle({bool bFirst = false}) async {
      final (first, second) = bFirst ? (b, a) : (a, b);
      for (var i = 0; i < 2; i++) {
        await first.sync();
        await second.sync();
      }
      expect(await a.rows(), await b.rows());
      expect(await a.pending(), 0);
      expect(await b.pending(), 0);
      // Neither answers the other any more.
      final revision = await b.store.revision();
      await a.sync();
      await b.sync();
      expect(await b.store.revision(), revision);
      final routine = await a.routines.watch('r').first;
      expect(await b.routines.watch('r').first, routine);
      return routine;
    }

    Future<void> add(Device device, RoutineEntry entry) =>
        device.routines.update(
          'r',
          (latest) => latest.copyWith(entries: [...latest.entries, entry]),
        );

    Future<int> live(String table) async => [
      for (final row in (await a.rows())[table]!)
        if (row['deleted_at'] == null) row,
    ].length;

    for (final bFirst in [false, true]) {
      final order = bFirst ? 'B first' : 'A first';

      test('an entry of a deleted task, $order', () async {
        await a.tasks.delete('water');
        await add(
          b,
          RoutineEntry(
            id: 'new',
            task: task('water', usual: _borrowing),
            ownSchedule: evenings,
          ),
        );
        final routine = await settle(bFirst: bFirst);
        expect([for (final e in routine!.entries) e.id], ['block']);
        expect(await live('routine_entries'), 1);
        expect(await live('schedules'), 1, reason: 'the one of work');
      });

      test('an entry of a deleted routine, $order', () async {
        await a.routines.delete('r');
        await add(b, RoutineEntry(id: 'new', task: task('water')));
        expect(await settle(bFirst: bFirst), isNull);
        expect(await live('routine_entries'), 0);
      });

      test('an entry whose block was deleted, $order', () async {
        await a.routines.removeEntry('block');
        await add(
          b,
          RoutineEntry(
            id: 'new',
            task: task('water', usual: _borrowing),
            blockEntryId: 'block',
          ),
        );
        final routine = await settle(bFirst: bFirst);
        expect([for (final e in routine!.entries) e.id], ['inside', 'new']);
        for (final e in routine.entries) {
          expect(e.blockEntryId, isNull);
          expect(e.ownSchedule, _borrowed);
        }
      });

      test('an entry whose block is no longer one, $order', () async {
        await a.routines.removeEntry('inside');
        await a.tasks.saveUsualSchedule('work', evenings);
        await add(
          b,
          RoutineEntry(
            id: 'new',
            task: task('water', usual: _borrowing),
            blockEntryId: 'block',
          ),
        );
        final routine = await settle(bFirst: bFirst);
        final entry = routine!.entries.last;
        expect(entry.id, 'new');
        expect(entry.blockEntryId, isNull);
        expect(entry.ownSchedule!.weekdays, evenings.weekdays);
      });

      test('a block inside another block, $order', () async {
        await a.tasks.saveUsualSchedule('water', _block);
        final routine = await settle(bFirst: bFirst);
        expect(routine!.entries, hasLength(2));
        for (final e in routine.entries) {
          expect(e.blockEntryId, isNull);
          expect(e.inherits, isTrue);
        }
      });

      test('an entry that inherits from a task without a usual schedule, '
          '$order', () async {
        await a.routines.removeEntry('inside');
        await a.tasks.save(task('water'));
        await add(
          b,
          RoutineEntry(
            id: 'new',
            task: task('water', usual: _borrowing),
          ),
        );
        final routine = await settle(bFirst: bFirst);
        final entry = routine!.entries.last;
        expect(entry.id, 'new');
        expect(entry.baseSchedule, isNull);
      });
    }

    for (final bFirst in [false, true]) {
      final order = bFirst ? 'B first' : 'A first';
      const gym = Schedule(
        weekdays: {6},
        frequency: Block(Window(ClockTime(18, 0), ClockTime(20, 0))),
      );
      const halfHourly = Schedule(weekdays: {}, frequency: Every(30));

      RoutineEntry tea({String? block = 'block', Schedule own = _borrowing}) =>
          RoutineEntry(
            id: 'tea',
            task: task('tea'),
            blockEntryId: block,
            ownSchedule: own,
          );

      Future<void> replace(Device device, RoutineEntry entry) =>
          device.routines.update(
            'r',
            (latest) => latest.copyWith(
              entries: [
                for (final e in latest.entries) e.id == entry.id ? entry : e,
              ],
            ),
          );

      Future<RoutineEntry> settledTea() async =>
          (await settle(bFirst: bFirst))!.entries
              .firstWhere((e) => e.id == 'tea');

      /// Both have the entries `gym`, a block, and `tea`, inside `block`.
      Future<void> haveTea() async {
        await a.tasks.save(task('gym', usual: gym));
        await a.tasks.save(task('tea'));
        await add(
          a,
          RoutineEntry(
            id: 'gym',
            task: task('gym', usual: gym),
          ),
        );
        await add(a, tea());
        await a.sync();
        await b.sync();
      }

      test('an entry moved to another block takes nothing from the deleted '
          'one, $order', () async {
        await haveTea();
        await a.routines.removeEntry('block');
        await replace(b, tea(block: 'gym'));
        final entry = await settledTea();
        expect(entry.blockEntryId, 'gym');
        expect(entry.ownSchedule, _borrowing);
      });

      test('an entry moved after another device repaired it takes nothing from '
          'the deleted block, $order', () async {
        await b.tasks.save(task('gym', usual: gym));
        await b.tasks.save(task('tea'));
        await add(
          b,
          RoutineEntry(
            id: 'gym',
            task: task('gym', usual: gym),
          ),
        );
        await b.sync();
        await a.routines.removeEntry('block');
        await add(b, tea());
        await b.sync();
        await replace(b, tea(block: 'gym'));
        final entry = await settledTea();
        expect(entry.blockEntryId, 'gym');
        expect(entry.ownSchedule, _borrowing);
      });

      test('an entry whose hours change while its block is deleted keeps those '
          'of the block, $order', () async {
        await haveTea();
        await a.routines.removeEntry('block');
        await replace(b, tea(own: halfHourly));
        final entry = await settledTea();
        expect(entry.blockEntryId, isNull);
        expect(
          entry.ownSchedule,
          const Schedule(
            weekdays: {1, 2},
            frequency: Every(30, window: _hours),
          ),
        );
      });

      for (final (name, change)
          in <(String, List<RoutineEntry> Function(List<RoutineEntry>))>[
            ('removing the task before it', (all) => all.sublist(1)),
            (
              'adding one at the end',
              (all) => [
                ...all,
                RoutineEntry(
                  id: 'new',
                  task: task('gym', usual: gym),
                ),
              ],
            ),
          ]) {
        test('$name does not lose the first hours of its own of an entry, '
            '$order', () async {
          await a.tasks.save(task('gym', usual: gym));
          await add(
            a,
            RoutineEntry(
              id: 'gym',
              task: task('gym', usual: gym),
            ),
          );
          await a.sync();
          await b.sync();
          await replace(
            a,
            RoutineEntry(
              id: 'gym',
              task: task('gym', usual: gym),
              ownSchedule: evenings,
            ),
          );
          await b.routines.update(
            'r',
            (latest) => latest.copyWith(entries: change(latest.entries)),
          );
          final routine = (await settle(bFirst: bFirst))!;
          final entry = routine.entries.firstWhere((e) => e.id == 'gym');
          expect(entry.ownSchedule, evenings);
        });
      }

      test('entries added on both at the end share a place, $order', () async {
        await add(a, RoutineEntry(id: 'of-a', task: task('work')));
        await add(b, RoutineEntry(id: 'of-b', task: task('work')));
        await settle(bFirst: bFirst);
        List<Object?> placed(List<Map<String, Object?>> rows) => [
          for (final row in rows)
            if ((row['id']! as String).startsWith('of-')) row['position'],
        ];
        final before = (await b.rows())['routine_entries']!;
        expect(placed(before), [2, 2]);

        await b.routines.update('r', (latest) => latest.copyWith(name: 'New'));
        expect((await b.rows())['routine_entries'], before);
        expect(await b.pending(), 1, reason: 'only the routine');

        // The first one goes between the two.
        await b.routines.update('r', (latest) {
          final [block, inside, ofA, ofB] = latest.entries;
          return latest.copyWith(entries: [inside, ofA, block, ofB]);
        });
        final routine = (await settle(bFirst: bFirst))!;
        expect(
          [for (final e in routine.entries) e.id],
          ['inside', 'of-a', 'block', 'of-b'],
        );
      });

      test('one removes the usual schedule and the other later edits the name '
          'and the hours, $order', () async {
        const newer = Schedule(
          weekdays: {7},
          frequency: ExactTimes([ClockTime(12, 0)]),
        );
        await a.tasks.save(task('english', usual: evenings));
        await a.sync();
        await b.sync();
        await a.tasks.save(task('english'));
        final edited = task('english', name: 'French', usual: newer);
        await b.tasks.save(edited);
        await settle(bFirst: bFirst);
        for (final device in [a, b]) {
          expect(await device.tasks.watchAll().first, contains(edited));
        }
      });

      for (final bLater in [true, false]) {
        test('one goes back to the usual schedule and the other changes the '
            'hours: the last one wins, ${bLater ? 'the hours' : 'the usual'}, '
            '$order', () async {
          const usual = Schedule(
            weekdays: {5},
            frequency: ExactTimes([ClockTime(9, 0)]),
          );
          const newer = Schedule(
            weekdays: {7},
            frequency: ExactTimes([ClockTime(12, 0)]),
          );
          RoutineEntry entry(Schedule? own) => RoutineEntry(
            id: 'e',
            task: task('english', usual: usual),
            ownSchedule: own,
          );
          await a.tasks.save(task('english', usual: usual));
          await add(a, entry(evenings));
          await a.sync();
          await b.sync();

          if (bLater) {
            await replace(a, entry(null));
            await replace(b, entry(newer));
          } else {
            await replace(b, entry(newer));
            await replace(a, entry(null));
          }
          final routine = (await settle(bFirst: bFirst))!;
          expect(routine.entries.last, entry(bLater ? newer : null));

          // Hours of its own again reach the other one.
          await replace(a, entry(evenings));
          final again = (await settle(bFirst: bFirst))!;
          expect(again.entries.last, entry(evenings));
        });
      }

      test('a new order, after one was removed, is the same on both, '
          '$order', () async {
        await haveTea();
        await a.routines.removeEntry('inside');
        await a.sync();
        await b.sync();
        await b.routines.update(
          'r',
          (latest) => latest.copyWith(
            entries: [latest.entries.last, ...latest.entries.take(2)],
          ),
        );
        final routine = (await settle(bFirst: bFirst))!;
        expect(
          [for (final e in routine.entries) e.id],
          ['tea', 'block', 'gym'],
        );
      });

      test('a later reorder does not beat an edit of the hours, '
          '$order', () async {
        await haveTea();
        await replace(a, tea(own: halfHourly));
        await b.routines.update(
          'r',
          (latest) => latest.copyWith(entries: [...latest.entries.reversed]),
        );
        final entry = await settledTea();
        expect(entry.ownSchedule, halfHourly);
        expect((await a.routines.watch('r').first)!.entries.first.id, 'tea');
      });
    }

    test('an earlier edit that arrives later beats the repair', () async {
      // B edits without internet: another task in the same block.
      await b.tasks.save(task('tea', usual: _borrowing));
      await b.routines.update(
        'r',
        (latest) => latest.copyWith(
          entries: [
            latest.entries.first,
            RoutineEntry(
              id: 'inside',
              task: task('tea', usual: _borrowing),
              blockEntryId: 'block',
            ),
          ],
        ),
      );
      // Later, A takes in that the block is gone and repairs.
      await a.db.softDelete(a.db.routineEntries, ['block']);
      expect(await a.repair!(), isTrue);
      await a.sync();

      final routine = await settle(bFirst: true);
      final entry = routine!.entries.single;
      expect(entry.task.id, 'tea');
      expect(entry.blockEntryId, isNull);
      expect(entry.ownSchedule, _borrowed);
    });

    test('both repair it, each with other hours of the block', () async {
      const longer = Schedule(
        weekdays: {1, 2, 3},
        frequency: Block(Window(ClockTime(7, 0), ClockTime(18, 0))),
      );
      for (final device in [a, b]) {
        await device.db.softDelete(device.db.routineEntries, ['block']);
      }
      await b.tasks.saveUsualSchedule('work', longer);
      expect(await a.repair!(), isTrue);
      expect(await b.repair!(), isTrue);
      final routine = await settle();
      expect(routine!.entries.single.ownSchedule, _borrowed);
    });
  });
}

/// Spec 4.3: a device with data of its own signs in for the first time to an
/// account that another device already filled. [open] gives two devices of the
/// same person, run against the fake and the real server.
void firstSignInKeepsBoth(Future<(Device, Device)> Function() open) {
  test('the first sign-in of a device with data keeps both sets', () async {
    final (a, b) = await open();
    final ofA = task('of-a', name: 'Gym', usual: evenings);
    await a.tasks.save(ofA);
    await a.routines.save(
      Routine(
        id: 'routine-a',
        name: 'Morning',
        entries: [RoutineEntry(id: 'entry-a', task: ofA)],
      ),
    );
    await a.sync();

    // B was used without an account, and has a task with the same name.
    final ofB = task('of-b', name: 'Gym');
    await b.tasks.save(ofB);
    await b.routines.save(
      Routine(
        id: 'routine-b',
        name: 'Morning',
        entries: [RoutineEntry(id: 'entry-b', task: ofB)],
      ),
    );
    expect(await b.store.revision(), 0);
    await b.sync();
    await a.sync();

    for (final device in [a, b]) {
      expect(await device.name('of-a'), 'Gym');
      expect(await device.name('of-b'), 'Gym');
      expect(await device.count('tasks'), 2);
      expect(await device.count('routines'), 2);
      expect(await device.count('routine_entries'), 2);
      expect(await device.pending(), 0);
    }
    expect(await a.rows(), await b.rows());
  });
}
