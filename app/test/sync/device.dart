import 'package:drift/drift.dart' show QueryRow, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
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
    Future<void> Function(Device<A> device)? repair,
  }) : db = AppDatabase(NativeDatabase.memory()) {
    store = SyncStore(db);
    tasks = TaskRepository(db);
    routines = RoutineRepository(db);
    engine = SyncEngine(
      store,
      api,
      now: now,
      repair: repair == null ? null : () => repair(this),
    );
    addTearDown(db.close);
    // Each device has its own.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  final A api;
  final AppDatabase db;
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
