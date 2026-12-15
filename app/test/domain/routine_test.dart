import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

const workdays = {1, 2, 3, 4, 5};

Task task(String id, {Schedule? usual, Goal? goal}) => Task(
  id: id,
  name: id,
  type: TaskType.other,
  closing: Closing.optionalNote,
  goal: goal,
  usualSchedule: usual,
);

Schedule at(int hour, [int minute = 0, Set<int> days = workdays]) =>
    Schedule(weekdays: days, frequency: ExactTimes([ClockTime(hour, minute)]));

// 2026-12-15 is a Tuesday, 2026-12-19 a Saturday.
final tuesday = DateTime(2026, 12, 15);
final saturday = DateTime(2026, 12, 19);

List<String> plan(Routine routine, DateTime day) => [
  for (final p in planFor(routine, day))
    '${p.entry.id}@${p.at.hour.toString().padLeft(2, '0')}:'
        '${p.at.minute.toString().padLeft(2, '0')}',
];

void main() {
  group('task basics', () {
    test('each type has a default closing', () {
      expect(defaultClosing(TaskType.study), Closing.requiredNote);
      expect(defaultClosing(TaskType.exercise), Closing.quantity);
      expect(defaultClosing(TaskType.other), Closing.optionalNote);
    });

    test('tasks with equal contents are equal', () {
      Task make() => Task(
        id: 'gym',
        name: 'Gym',
        type: TaskType.exercise,
        closing: Closing.quantity,
        goal: const Repetitions(9),
        messages: const ['Move'],
        steps: const ['Warm up'],
        usualSchedule: at(7),
      );
      expect(make(), make());
      expect(make().hashCode, make().hashCode);
      expect(make().copyWith(name: 'Run'), isNot(make()));
    });

    test('copyWith can clear the goal and the usual schedule', () {
      final t = task('gym', usual: at(7), goal: const Minutes(30));
      final cleared = t.copyWith(clearGoal: true, clearUsualSchedule: true);
      expect(cleared.goal, isNull);
      expect(cleared.usualSchedule, isNull);
      expect(t.copyWith(name: 'x').goal, const Minutes(30));
    });

    test('goals compare by value', () {
      expect(const Minutes(5), const Minutes(5));
      expect(const Minutes(5), isNot(const Repetitions(5)));
    });
  });

  group('planFor', () {
    test('the same task has a different schedule in each routine', () {
      final english = task('english', usual: at(19));
      final inherits = Routine(
        id: 'a',
        name: 'A',
        entries: [RoutineEntry(id: 'e1', task: english)],
      );
      final own = Routine(
        id: 'b',
        name: 'B',
        entries: [RoutineEntry(id: 'e2', task: english, ownSchedule: at(11))],
      );
      expect(plan(inherits, tuesday), ['e1@19:00']);
      expect(plan(own, tuesday), ['e2@11:00']);
      expect(inherits.entries.single.inherits, isTrue);
      expect(own.entries.single.inherits, isFalse);
    });

    test('an inherited schedule follows the task', () {
      final before = task('english', usual: at(19));
      final after = before.copyWith(usualSchedule: at(20, 30));
      Routine with_(Task t) => Routine(
        id: 'a',
        name: 'A',
        entries: [RoutineEntry(id: 'e1', task: t)],
      );
      expect(plan(with_(before), tuesday), ['e1@19:00']);
      expect(plan(with_(after), tuesday), ['e1@20:30']);
    });

    test('push-ups every hour inside Work', () {
      final work = RoutineEntry(
        id: 'work',
        task: task('work'),
        ownSchedule: const Schedule(
          weekdays: workdays,
          frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
        ),
      );
      final pushUps = RoutineEntry(
        id: 'pushups',
        task: task('pushups', goal: const Repetitions(9)),
        blockEntryId: 'work',
        ownSchedule: const Schedule(weekdays: {}, frequency: Every(60)),
      );
      final routine = Routine(id: 'r', name: 'R', entries: [work, pushUps]);

      final planned = planFor(routine, tuesday);
      expect(planned.first.entry.id, 'work');
      expect(planned.first.at, DateTime(2026, 12, 15, 8));
      final reps = planned.where((p) => p.entry.id == 'pushups').toList();
      expect(reps, hasLength(9));
      expect(reps.first.at, DateTime(2026, 12, 15, 8));
      expect(reps.last.at, DateTime(2026, 12, 15, 16));
      expect(reps.first.entry.task.goal, const Repetitions(9));
      expect(planFor(routine, saturday), isEmpty);
    });

    test('the plan is sorted by time across tasks', () {
      final routine = Routine(
        id: 'r',
        name: 'R',
        entries: [
          RoutineEntry(
            id: 'late',
            task: task('late', usual: at(21)),
          ),
          RoutineEntry(
            id: 'two',
            task: task('two'),
            ownSchedule: const Schedule(
              weekdays: workdays,
              frequency: ExactTimes([ClockTime(6, 0), ClockTime(22, 0)]),
            ),
          ),
          RoutineEntry(
            id: 'mid',
            task: task('mid', usual: at(12)),
          ),
        ],
      );
      expect(plan(routine, tuesday), [
        'two@06:00',
        'mid@12:00',
        'late@21:00',
        'two@22:00',
      ]);
    });

    test('an entry without any schedule is never due', () {
      final routine = Routine(
        id: 'r',
        name: 'R',
        entries: [RoutineEntry(id: 'e', task: task('t'))],
      );
      expect(routine.scheduleOf(routine.entries.single), isNull);
      expect(planFor(routine, tuesday), isEmpty);
    });

    test('a block that points to no entry is treated as no block', () {
      final routine = Routine(
        id: 'r',
        name: 'R',
        entries: [
          RoutineEntry(
            id: 'e',
            task: task('t', usual: at(9)),
            blockEntryId: 'missing',
          ),
        ],
      );
      expect(plan(routine, tuesday), ['e@09:00']);
    });

    test('an entry with no window is skipped, not thrown', () {
      final routine = Routine(
        id: 'r',
        name: 'R',
        entries: [
          RoutineEntry(
            id: 'e',
            task: task('t'),
            ownSchedule: const Schedule(
              weekdays: workdays,
              frequency: Every(60),
            ),
          ),
          RoutineEntry(
            id: 'nodays',
            task: task('n'),
            ownSchedule: const Schedule(
              weekdays: {},
              frequency: ExactTimes([ClockTime(9, 0)]),
            ),
          ),
        ],
      );
      expect(planFor(routine, tuesday), isEmpty);
    });

    test('a block inside a block resolves one level only', () {
      const blockWindow = Window(ClockTime(8, 0), ClockTime(10, 0));
      final routine = Routine(
        id: 'r',
        name: 'R',
        entries: [
          const RoutineEntry(
            id: 'outer',
            task: Task(
              id: 'o',
              name: 'o',
              type: TaskType.other,
              closing: Closing.optionalNote,
            ),
            ownSchedule: Schedule(
              weekdays: workdays,
              frequency: Block(Window(ClockTime(6, 0), ClockTime(20, 0))),
            ),
          ),
          const RoutineEntry(
            id: 'inner',
            task: Task(
              id: 'i',
              name: 'i',
              type: TaskType.other,
              closing: Closing.optionalNote,
            ),
            blockEntryId: 'outer',
            ownSchedule: Schedule(weekdays: {}, frequency: Block(blockWindow)),
          ),
          const RoutineEntry(
            id: 'leaf',
            task: Task(
              id: 'l',
              name: 'l',
              type: TaskType.other,
              closing: Closing.optionalNote,
            ),
            blockEntryId: 'inner',
            ownSchedule: Schedule(weekdays: {}, frequency: Every(60)),
          ),
        ],
      );
      // The leaf's block has no days of its own and is not resolved further,
      // so the leaf has no days and is never due.
      expect(
        plan(routine, tuesday).where((s) => s.startsWith('leaf')),
        isEmpty,
      );
    });
  });
}
