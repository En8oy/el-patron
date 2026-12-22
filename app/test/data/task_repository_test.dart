import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/refusals.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/names_test.dart' show namesInOrder, shuffledNames;

const noon = ClockTime(12, 0);
const evenings = Schedule(
  weekdays: {1, 3, 5},
  frequency: ExactTimes([ClockTime(19, 0)]),
  reminderMinutes: 10,
);

const gym = Task(
  id: 'gym',
  name: 'Gym',
  type: TaskType.exercise,
  closing: Closing.quantity,
  goal: Repetitions(9),
  messages: ['Move', 'Now'],
  steps: ['Warm up', 'Lift'],
  usualSchedule: evenings,
);

const circuit = Supervision(
  parts: [
    Part(name: 'Squats', reps: 12, seconds: 90, restSeconds: 30),
    Part(name: 'Lunges'),
  ],
  totalSeconds: 600,
  restSeconds: 20,
  whenTimeEnds: WhenTimeEnds.wait,
);

const english = Task(
  id: 'english',
  name: 'English',
  type: TaskType.study,
  closing: Closing.requiredNote,
);

void main() {
  late AppDatabase db;
  late TaskRepository tasks;
  late RoutineRepository routines;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tasks = TaskRepository(db);
    routines = RoutineRepository(db);
  });
  tearDown(() => db.close());

  test('saves and reads every field', () async {
    await tasks.save(gym);
    await tasks.save(english);
    expect(await tasks.watchAll().first, [english, gym]);
  });

  test('saves and reads each choice of how it alerts', () async {
    for (final alert in [...AlertStyle.values, null]) {
      final next = gym.copyWith(alert: alert, clearAlert: alert == null);
      await tasks.save(next);
      expect(await tasks.watchAll().first, [next]);
    }
  });

  test('saving again updates the task', () async {
    await tasks.save(gym);
    final edited = gym.copyWith(
      name: 'Run',
      clearGoal: true,
      messages: [],
      usualSchedule: const Schedule(weekdays: {6}, frequency: Every(30)),
    );
    await tasks.save(edited);
    expect(await tasks.watchAll().first, [edited]);
    expect(await db.select(db.schedules).get(), hasLength(1));
  });

  test('a new usual schedule leaves the rest of the task alone', () async {
    const saturdays = Schedule(weekdays: {6}, frequency: Every(30));
    await tasks.save(gym);
    await tasks.saveUsualSchedule('gym', saturdays);
    expect(await tasks.watchAll().first, [
      gym.copyWith(usualSchedule: saturdays),
    ]);

    await tasks.delete('gym');
    await tasks.saveUsualSchedule('gym', evenings);
    expect(await tasks.watchAll().first, isEmpty);
  });

  test(
    'a supervised task is read back equal, and can be simple again',
    () async {
      final supervised = gym.copyWith(supervision: circuit);
      await tasks.save(supervised);
      expect(await tasks.watchAll().first, [supervised]);

      await tasks.save(supervised.copyWith(clearSupervision: true));
      expect((await tasks.watchAll().first).single.supervision, isNull);
    },
  );

  test('a new usual schedule keeps the supervision', () async {
    const saturdays = Schedule(weekdays: {6}, frequency: Every(30));
    await tasks.save(gym.copyWith(supervision: circuit));
    await tasks.saveUsualSchedule('gym', saturdays);
    expect(await tasks.watchAll().first, [
      gym.copyWith(supervision: circuit, usualSchedule: saturdays),
    ]);
  });

  test('clearing the usual schedule unlinks its row, which goes on as it '
      'was', () async {
    Future<Map<String, Object?>> old(String id) async =>
        (await db
                .customSelect("SELECT * FROM schedules WHERE id = '$id'")
                .getSingle())
            .data;
    Future<String?> link() async =>
        (await db.select(db.tasks).getSingle()).usualScheduleId;

    await tasks.save(gym);
    final id = (await link())!;
    final before = await old(id);
    await tasks.save(gym.copyWith(clearUsualSchedule: true));
    expect((await tasks.watchAll().first).single.usualSchedule, isNull);
    expect(await link(), isNull);
    expect(await old(id), before);

    await tasks.save(gym);
    expect((await tasks.watchAll().first).single, gym);
    expect(await link(), isNot(id), reason: 'a new one');
    expect(await old(id), before);
  });

  test('a usual schedule that has not arrived stays linked', () async {
    await tasks.save(gym);
    await db.customStatement('DELETE FROM schedules');
    final before = await db.select(db.tasks).getSingle();
    final shown = (await tasks.watchAll().first).single;
    await tasks.save(shown.copyWith(name: 'New'));
    final after = await db.select(db.tasks).getSingle();
    expect(after.name, 'New');
    expect(after.usualScheduleId, before.usualScheduleId);
  });

  test('names are in alphabetical order, also those with accents', () async {
    for (final name in shuffledNames) {
      await tasks.save(
        Task(
          id: 'id of $name',
          name: name,
          type: TaskType.other,
          closing: Closing.optionalNote,
        ),
      );
    }
    expect([
      for (final task in await tasks.watchAll().first) task.name,
    ], namesInOrder);
  });

  test('watchAll emits after a change', () async {
    final names = tasks.watchAll().map((all) => [for (final t in all) t.name]);
    final expectation = expectLater(
      names,
      emitsInOrder([
        isEmpty,
        emitsThrough(['Gym']),
        emitsThrough(['Run']),
        emitsThrough(isEmpty),
      ]),
    );
    await pumpEventQueue();
    await tasks.save(gym);
    await pumpEventQueue();
    await tasks.save(gym.copyWith(name: 'Run'));
    await pumpEventQueue();
    await tasks.delete('gym');
    await expectation;
  });

  test('watchAll emits when only the usual schedule changes', () async {
    await tasks.save(gym);
    const mornings = Schedule(
      weekdays: {1},
      frequency: ExactTimes([ClockTime(7, 0)]),
    );
    final expectation = expectLater(
      tasks.watchAll().map((all) => all.single.usualSchedule),
      emitsInOrder([evenings, emitsThrough(mornings)]),
    );
    await pumpEventQueue();
    await tasks.save(gym.copyWith(usualSchedule: mornings));
    await expectation;
  });

  test('counts the routines that use a task, not its entries', () async {
    await tasks.save(gym);
    await tasks.save(english);
    for (final id in ['a', 'b', 'c']) {
      await routines.save(
        Routine(
          id: id,
          name: id,
          entries: [
            RoutineEntry(id: '$id-1', task: gym),
            RoutineEntry(id: '$id-2', task: gym),
          ],
        ),
      );
    }
    await routines.delete('c');
    expect(await tasks.routinesUsing('gym'), 2);
    expect(await tasks.routinesUsing('english'), 0);
  });

  test('deleting hides the task and removes it from routines', () async {
    await tasks.save(gym);
    await tasks.save(english);
    for (final id in ['a', 'b']) {
      await routines.save(
        Routine(
          id: id,
          name: id,
          entries: [
            RoutineEntry(id: '$id-gym', task: gym),
            RoutineEntry(id: '$id-english', task: english),
          ],
        ),
      );
    }
    await tasks.delete('gym');
    expect(await tasks.watchAll().first, [english]);
    expect(await tasks.routinesUsing('gym'), 0);
    expect(await routines.watchAll().first, [
      for (final id in ['a', 'b'])
        Routine(
          id: id,
          name: id,
          entries: [RoutineEntry(id: '$id-english', task: english)],
        ),
    ]);
  });

  test('the deleted row stays with deletedAt set', () async {
    await tasks.save(gym);
    await routines.save(
      const Routine(
        id: 'r',
        name: 'R',
        entries: [RoutineEntry(id: 'e', task: gym, ownSchedule: evenings)],
      ),
    );
    final saved = await db.select(db.tasks).getSingle();
    expect(saved.deletedAt, isNull);
    expect(saved.updatedAt.isUtc, isTrue);

    await tasks.delete('gym');
    final deleted = await db.select(db.tasks).getSingle();
    expect(deleted.name, 'Gym');
    expect(deleted.deletedAt!.isUtc, isTrue);
    expect(deleted.updatedAt.isAfter(saved.updatedAt), isTrue);
    expect(
      (await db.select(db.routineEntries).getSingle()).deletedAt,
      isNotNull,
    );
    final schedules = await db.select(db.schedules).get();
    expect(schedules, hasLength(2));
    expect(schedules.map((s) => s.deletedAt), everyElement(isNotNull));
  });

  test('saving only touches the rows that changed', () async {
    await tasks.save(gym);
    final task = await db.select(db.tasks).getSingle();
    final schedule = await db.select(db.schedules).getSingle();
    await tasks.save(gym.copyWith(name: 'Run'));
    final renamed = await db.select(db.tasks).getSingle();
    expect(renamed.updatedAt.isAfter(task.updatedAt), isTrue);
    expect(
      (await db.select(db.schedules).getSingle()).updatedAt,
      schedule.updatedAt,
    );
  });

  group('losing the usual schedule', () {
    const workHours = Window(ClockTime(8, 0), ClockTime(16, 0));
    const atWork = Schedule(weekdays: {1, 2, 3}, frequency: Block(workHours));
    // Takes its days and hours from a block.
    const hourly = Schedule(
      weekdays: {},
      frequency: Every(60),
      reminderMinutes: 5,
    );
    const saturdays = Schedule(weekdays: {6}, frequency: ExactTimes([noon]));
    Task task(String id, Schedule usual) => Task(
      id: id,
      name: id,
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: usual,
    );
    final work = task('work', atWork);
    final read = task('read', evenings);
    final stretch = task('stretch', hourly);

    final week = Routine(
      id: 'week',
      name: 'Week',
      entries: [
        RoutineEntry(id: 'work', task: work),
        RoutineEntry(id: 'alone', task: read),
        RoutineEntry(id: 'inside', task: read, blockEntryId: 'work'),
        RoutineEntry(id: 'borrows', task: stretch, blockEntryId: 'work'),
        RoutineEntry(id: 'own', task: read, ownSchedule: saturdays),
      ],
    );
    final trip = Routine(
      id: 'trip',
      name: 'Trip',
      entries: [RoutineEntry(id: 'trip-read', task: read)],
    );

    setUp(() async {
      for (final task in [work, read, stretch]) {
        await tasks.save(task);
      }
      await routines.save(week);
      await routines.save(trip);
    });

    /// Every alert of a whole week, as routine, entry and moment.
    Future<List<(String, String, DateTime)>> alerts() async => [
      for (final routine in await routines.watchAll().first)
        for (var day = 14; day <= 20; day++)
          for (final planned in planFor(routine, DateTime(2026, 12, day)))
            (routine.id, planned.entry.id, planned.at),
    ];

    Future<Map<String, Schedule?>> ownSchedules() async => {
      for (final routine in await routines.watchAll().first)
        for (final entry in routine.entries) entry.id: entry.ownSchedule,
    };

    test('every routine alerts exactly as before', () async {
      final before = await alerts();
      // 3 starts of Work, 9 alerts of "borrows" on each of 3 days, one of
      // "own", and the evenings of the other three entries.
      expect(before, hasLength(3 + 3 * 9 + 1 + 3 * 3));
      await tasks.save(read.copyWith(clearUsualSchedule: true));
      await tasks.save(stretch.copyWith(clearUsualSchedule: true));
      expect(await alerts(), before);
    });

    test('each entry that inherited it has it as its own', () async {
      await tasks.save(read.copyWith(clearUsualSchedule: true));
      await tasks.save(stretch.copyWith(clearUsualSchedule: true));
      expect(await ownSchedules(), {
        'work': null,
        'alone': evenings,
        'inside': evenings,
        // Still follows the hours of its block.
        'borrows': hourly,
        'own': saturdays,
        'trip-read': evenings,
      });
      final stored = await routines.watch('week').first;
      expect(
        [for (final e in stored!.entries) (e.id, e.blockEntryId)],
        [for (final e in week.entries) (e.id, e.blockEntryId)],
      );
    });

    test('a block with nothing inside keeps its hours too', () async {
      await routines.removeEntry('inside');
      await routines.removeEntry('borrows');
      final before = await alerts();
      await tasks.save(work.copyWith(clearUsualSchedule: true));
      expect(await alerts(), before);
      expect((await ownSchedules())['work'], atWork);
    });

    test(
      'a block with tasks inside still refuses, and nothing changes',
      () async {
        final before = await ownSchedules();
        await expectLater(
          tasks.save(work.copyWith(clearUsualSchedule: true)),
          throwsA(isA<BlockInUse>()),
        );
        expect(await ownSchedules(), before);
      },
    );

    test('a save that fails leaves the routines as they were', () async {
      await db.customStatement(
        'CREATE TRIGGER fail BEFORE UPDATE ON tasks '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      await expectLater(
        tasks.save(read.copyWith(clearUsualSchedule: true)),
        throwsA(anything),
      );
      expect((await ownSchedules())['alone'], isNull);
      expect(await tasks.watchAll().first, contains(read));
    });

    test('removed entries and deleted routines stay gone', () async {
      await routines.removeEntry('alone');
      await routines.delete('trip');
      await tasks.save(read.copyWith(clearUsualSchedule: true));
      expect((await ownSchedules()).keys, ['work', 'inside', 'borrows', 'own']);
      final rows = await db.select(db.routineEntries).get();
      expect(
        {
          for (final row in rows)
            if (row.deletedAt != null) row.id,
        },
        {'alone', 'trip-read'},
      );
    });
  });
}
