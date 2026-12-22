import 'dart:io';

import 'package:drift/drift.dart' show GeneratedDatabase;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/activation.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

import 'schemas/schema.dart';

/// Rows as version 1 of the app wrote them.
const _stored = [
  "INSERT INTO tasks VALUES ('gym', '2026-12-15T22:29:32.050164Z', NULL, "
      "'Gym', 'exercise', 'quantity', '{\"type\":\"minutes\",\"value\":45}', "
      "'[\"Move!\"]', '[\"Squats\",\"Lunges\"]', 's-usual')",
  "INSERT INTO schedules VALUES ('s-usual', '2026-12-15T22:29:32.039098Z', "
      "NULL, 21, '{\"type\":\"exactTimes\",\"times\":[390]}', 10)",
  "INSERT INTO schedules VALUES ('s-own', '2026-12-15T22:29:32.076804Z', "
      "NULL, 2, '{\"type\":\"every\",\"minutes\":90,"
      "\"window\":{\"from\":540,\"to\":1080}}', NULL)",
  "INSERT INTO routines VALUES ('week', '2026-12-15T22:29:32.069968Z', NULL, "
      "'Work week')",
  "INSERT INTO routine_entries VALUES ('e-gym', "
      "'2026-12-15T22:29:32.077653Z', NULL, 'week', 'gym', NULL, 's-own', 0)",
  "INSERT INTO activations VALUES ('a-week', '2026-12-15T22:29:32.090271Z', "
      "NULL, 'week', '2026-12-15T17:05:00.000Z', '2026-12-18')",
];

const _gym = Task(
  id: 'gym',
  name: 'Gym',
  type: TaskType.exercise,
  closing: Closing.quantity,
  goal: Minutes(45),
  messages: ['Move!'],
  steps: ['Squats', 'Lunges'],
  usualSchedule: Schedule(
    weekdays: {1, 3, 5},
    frequency: ExactTimes([ClockTime(6, 30)]),
    reminderMinutes: 10,
  ),
);
const _week = Routine(
  id: 'week',
  name: 'Work week',
  entries: [
    RoutineEntry(
      id: 'e-gym',
      task: _gym,
      ownSchedule: Schedule(
        weekdays: {2},
        frequency: Every(90, window: Window(ClockTime(9, 0), ClockTime(18, 0))),
      ),
    ),
  ],
);

/// Every row of the tables of version 1, as stored. [tasks] rows from
/// version 3 on also have a `supervision`, which this leaves out.
Future<Map<String, List<Map<String, Object?>>>> _rows(
  GeneratedDatabase db,
) async => {
  for (final table in [
    'tasks',
    'schedules',
    'routines',
    'routine_entries',
    'activations',
  ])
    table: [
      for (final row in await db.customSelect('SELECT * FROM $table').get())
        row.data,
    ],
};

/// The same rows, with the columns that the tasks got after version [from].
Map<String, List<Map<String, Object?>>> _upgraded(
  Map<String, List<Map<String, Object?>>> rows, {
  required int from,
}) => {
  ...rows,
  'tasks': [
    for (final row in rows['tasks']!)
      {...row, if (from < 3) 'supervision': null, 'alert': null},
  ],
};

void main() {
  late Directory folder;
  late File file;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('el_patron_test');
    file = File('${folder.path}/el_patron.sqlite');
  });
  tearDown(() => folder.delete(recursive: true));

  test('keeps everything from version 1', () async {
    final old = GeneratedHelper().databaseForVersion(NativeDatabase(file), 1);
    for (final row in _stored) {
      await old.customStatement(row);
    }
    final before = await _rows(old);
    await old.close();

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await _rows(db), _upgraded(before, from: 1));
    expect(await TaskRepository(db).watchAll().first, [_gym]);
    final routines = RoutineRepository(db);
    expect(await routines.watchAll().first, [_week]);
    final now = DateTime.utc(2026, 12, 16).toLocal();
    final active = activeAt(await routines.watchActivations().first, now)!;
    expect(active.routineId, 'week');
    expect(active.startedAt.toUtc(), DateTime.utc(2026, 12, 15, 17, 5));
    expect(active.until, DateTime(2026, 12, 18));

    expect(await SettingsRepository(db).watchLanguage().first, isNull);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 5);
  });

  test('keeps everything from version 2, and the language', () async {
    final old = GeneratedHelper().databaseForVersion(NativeDatabase(file), 2);
    for (final row in [
      ..._stored,
      "INSERT INTO device_settings VALUES ('language', 'es')",
    ]) {
      await old.customStatement(row);
    }
    final before = await _rows(old);
    await old.close();

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect(await _rows(db), _upgraded(before, from: 2));
    expect(await TaskRepository(db).watchAll().first, [_gym]);
    expect(await RoutineRepository(db).watchAll().first, [_week]);
    expect(
      await SettingsRepository(db).watchLanguage().first,
      AppLanguage.spanish,
    );
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 5);
  });

  test('a database of version 1 gets the schema of version 5', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = AppDatabase(await verifier.startAt(1));
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 5);
  });

  test('a database of version 2 gets the schema of version 5', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = AppDatabase(await verifier.startAt(2));
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 5);
  });

  test('a database of version 3 gets the schema of version 5', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = AppDatabase(await verifier.startAt(3));
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 5);
  });

  test('a database of version 4 gets the schema of version 5', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = AppDatabase(await verifier.startAt(4));
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 5);
  });

  test('migrating from 4 keeps every task, without a choice', () async {
    final old = GeneratedHelper().databaseForVersion(NativeDatabase(file), 4);
    for (final row in [
      // The rows of version 1, with the column of version 3.
      _stored.first.replaceFirst(RegExp(r'\)$'), ', NULL)'),
      ..._stored.skip(1),
    ]) {
      await old.customStatement(row);
    }
    final before = await _rows(old);
    await old.close();

    // Twice: the app can be closed before the new version is stored.
    for (var i = 0; i < 2; i++) {
      final db = AppDatabase(NativeDatabase(file));
      expect(await _rows(db), _upgraded(before, from: 4));
      expect(await TaskRepository(db).watchAll().first, [_gym]);
      await db.customStatement('PRAGMA user_version = 4');
      await db.close();
    }
  });

  test(
    'migrating from 4 forgets the revision, to download all again',
    () async {
      final old = GeneratedHelper().databaseForVersion(NativeDatabase(file), 4);
      for (final row in [
        "INSERT INTO sync_state VALUES ('revision', '7')",
        "INSERT INTO sync_state VALUES ('owner', 'ana')",
        "INSERT INTO sync_state VALUES ('last_sync', "
            "'2026-12-15T22:29:32.000Z')",
        "INSERT INTO pending_changes VALUES ('tasks', 'gym', 1)",
      ]) {
        await old.customStatement(row);
      }
      await old.close();

      // Twice: the app can be closed before the new version is stored.
      for (var i = 0; i < 2; i++) {
        final db = AppDatabase(NativeDatabase(file));
        final kept = await db.select(db.syncState).get();
        expect({for (final row in kept) row.key}, {'owner', 'last_sync'});
        final waiting = await db.select(db.pendingChanges).get();
        expect([for (final row in waiting) row.rowId], ['gym']);
        await db.customStatement('PRAGMA user_version = 4');
        await db.close();
      }
    },
  );

  test('migrating from 3 lists what was stored', () async {
    final old = GeneratedHelper().databaseForVersion(NativeDatabase(file), 3);
    const at = "'2026-12-15T22:29:32.000Z'";
    for (final row in [
      // The rows of version 1, with the column that came later.
      _stored.first.replaceFirst(RegExp(r'\)$'), ', NULL)'),
      ..._stored.skip(1),
      "INSERT INTO tasks VALUES ('nap', $at, $at, 'Nap', 'other', "
          "'optionalNote', NULL, '[]', '[]', NULL, NULL)",
      "INSERT INTO routine_entries VALUES ('e-nap', $at, $at, 'week', 'nap', "
          "'e-gym', NULL, 1)",
      "INSERT INTO routines VALUES ('trip', $at, NULL, 'Trip')",
      "INSERT INTO activations VALUES ('a-pause', $at, NULL, NULL, $at, NULL)",
      // Of a routine that is not here.
      "INSERT INTO schedules VALUES ('s-lost', $at, NULL, 1, "
          "'{\"type\":\"exactTimes\",\"times\":[390]}', NULL)",
      "INSERT INTO routine_entries VALUES ('e-lost', $at, NULL, 'gone', "
          "'gym', NULL, 's-lost', 0)",
      // Left behind by a task that lost it.
      "INSERT INTO schedules VALUES ('s-left', $at, $at, 1, "
          "'{\"type\":\"exactTimes\",\"times\":[390]}', NULL)",
    ]) {
      await old.customStatement(row);
    }
    final before = await _rows(old);
    await old.close();

    // Twice: the app can be closed before the new version is stored.
    for (var i = 0; i < 2; i++) {
      final db = AppDatabase(NativeDatabase(file));
      final batches = <int, Set<String>>{};
      for (final row in await db.select(db.pendingChanges).get()) {
        batches.putIfAbsent(row.batch, () => {}).add(row.rowId);
      }
      expect(
        batches.values,
        unorderedEquals([
          {'gym', 's-usual'},
          {'nap'},
          {'week', 'e-gym', 'e-nap', 's-own'},
          {'trip'},
          {'e-lost', 's-lost'},
          {'a-week'},
          {'a-pause'},
          {'s-left'},
        ]),
      );
      final sent = await SyncStore(db).nextToSend();
      expect(
        {for (final MapEntry(:key, :value) in sent.entries) key: value.length},
        {
          for (final MapEntry(:key, :value) in before.entries)
            key: value.length,
        },
      );
      expect(await _rows(db), _upgraded(before, from: 3));
      await db.customStatement('PRAGMA user_version = 3');
      await db.close();
    }
  });

  for (final version in [1, 2]) {
    test('migrating from $version can be repeated', () async {
      final old = GeneratedHelper().databaseForVersion(
        NativeDatabase(file),
        version,
      );
      for (final row in _stored) {
        await old.customStatement(row);
      }
      await old.close();
      for (var i = 0; i < 2; i++) {
        final db = AppDatabase(NativeDatabase(file));
        expect(await TaskRepository(db).watchAll().first, [_gym]);
        expect(await RoutineRepository(db).watchAll().first, [_week]);
        expect(await SyncStore(db).watchPending().first, _stored.length);
        await db.customStatement('PRAGMA user_version = $version');
        await db.close();
      }
    });
  }

  test('a file of a newer version is refused, and stays as it was', () async {
    final newer = GeneratedHelper().databaseForVersion(NativeDatabase(file), 2);
    for (final statement in [
      ..._stored,
      "INSERT INTO device_settings VALUES ('language', 'es')",
      'ALTER TABLE tasks ADD COLUMN color TEXT',
      "UPDATE tasks SET color = 'red'",
      'PRAGMA user_version = 6',
    ]) {
      await newer.customStatement(statement);
    }
    await newer.close();
    final before = await file.readAsBytes();

    // Two tries: the app can be opened again.
    for (var i = 0; i < 2; i++) {
      final db = AppDatabase(NativeDatabase(file));
      final tasks = TaskRepository(db);
      for (final use in [
        () => tasks.watchAll().first,
        () => RoutineRepository(db).watchAll().first,
        () => tasks.save(_gym),
      ]) {
        await expectLater(use(), throwsA(isA<Exception>()));
      }
      await db.close();
    }
    expect(await file.readAsBytes(), before);
  });
}
