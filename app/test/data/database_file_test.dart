import 'dart:io';

import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/activation.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const gym = Task(
  id: 'gym',
  name: 'Gym',
  type: TaskType.exercise,
  closing: Closing.quantity,
  goal: Minutes(45),
  steps: ['Squats', 'Lunges'],
  usualSchedule: Schedule(
    weekdays: {1, 3, 5},
    frequency: ExactTimes([ClockTime(6, 30)]),
  ),
);
const week = Routine(
  id: 'week',
  name: 'Work week',
  entries: [
    RoutineEntry(id: 'e-gym', task: gym),
    RoutineEntry(
      id: 'e-late',
      task: gym,
      ownSchedule: Schedule(
        weekdays: {2},
        frequency: Every(90, window: Window(ClockTime(9, 0), ClockTime(18, 0))),
      ),
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;

  /// Puts the folders the system gives to apps inside [folder].
  void mockFolders() => TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async {
          final name = switch (call.method) {
            'getApplicationSupportDirectory' => 'support',
            'getApplicationDocumentsDirectory' => 'documents',
            _ => 'other',
          };
          final path = Directory('${folder.path}/$name');
          return (await path.create()).path;
        },
      );

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('el_patron_test');
    mockFolders();
  });
  tearDown(() => folder.delete(recursive: true));

  test('everything is there after closing the app and opening it', () async {
    final playedAt = DateTime(2026, 12, 15, 11, 5);
    final until = DateTime(2026, 12, 18);

    final first = AppDatabase();
    await TaskRepository(first).save(gym);
    final routines = RoutineRepository(first, now: () => playedAt);
    await routines.save(week);
    await routines.play('week', until: until);
    await first.close();

    final second = AppDatabase();
    addTearDown(second.close);
    expect(await TaskRepository(second).watchAll().first, [gym]);
    final reopened = RoutineRepository(second);
    expect(await reopened.watchAll().first, [week]);
    final active = activeAt(await reopened.watchActivations().first, playedAt)!;
    expect(active.routineId, 'week');
    expect(active.startedAt, playedAt);
    expect(active.until, until);
  });

  test('the file is in the private folder of the app', () async {
    final db = AppDatabase();
    addTearDown(db.close);
    await TaskRepository(db).save(gym);
    expect(
      File('${folder.path}/support/el_patron.sqlite').existsSync(),
      isTrue,
    );
    expect(Directory('${folder.path}/documents').existsSync(), isFalse);
  });

  test('a file that is no database is an error, not an endless wait', () async {
    final file = File('${folder.path}/support/el_patron.sqlite');
    await file.create(recursive: true);
    await file.writeAsString('Not a database. ' * 100);
    final db = AppDatabase();
    addTearDown(db.close);
    await expectLater(
      TaskRepository(db).watchAll().first,
      throwsA(isA<Exception>()),
    );
  });

  test(
    'a file of a newer version is an error, and keeps its version',
    () async {
      final path = '${folder.path}/support/el_patron.sqlite';
      final first = AppDatabase();
      await TaskRepository(first).save(gym);
      await first.customStatement('ALTER TABLE tasks ADD COLUMN color TEXT');
      await first.customStatement('PRAGMA user_version = 3');
      await first.close();
      final before = await File(path).readAsBytes();

      final db = AppDatabase();
      await expectLater(
        TaskRepository(db).watchAll().first,
        throwsA(isA<Exception>()),
      );
      await db.close();
      expect(await File(path).readAsBytes(), before);
    },
  );
}
