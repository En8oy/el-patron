import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('clearing the usual schedule deletes its row', () async {
    await tasks.save(gym);
    await tasks.save(gym.copyWith(clearUsualSchedule: true));
    expect((await tasks.watchAll().first).single.usualSchedule, isNull);
    final schedule = await db.select(db.schedules).getSingle();
    expect(schedule.deletedAt, isNotNull);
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
}
