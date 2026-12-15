import 'package:el_patron/domain/day.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

const workdays = {1, 2, 3, 4, 5};

RoutineEntry entry(String id, Schedule? schedule, {String? block}) =>
    RoutineEntry(
      id: id,
      task: Task(
        id: 'task $id',
        name: id,
        type: TaskType.other,
        closing: Closing.optionalNote,
      ),
      ownSchedule: schedule,
      blockEntryId: block,
    );

Schedule exactly(List<ClockTime> times, {Set<int> on = workdays}) =>
    Schedule(weekdays: on, frequency: ExactTimes(times));

final work = entry(
  'work',
  const Schedule(
    weekdays: workdays,
    frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 30))),
  ),
);
final pushUps = entry(
  'push-ups',
  const Schedule(weekdays: {}, frequency: Every(60)),
  block: 'work',
);
final gym = entry('gym', exactly(const [ClockTime(6, 30)]));
final english = entry('english', exactly(const [ClockTime(17, 30)]));

Routine routine(List<RoutineEntry> entries) =>
    Routine(id: 'week', name: 'Work week', entries: entries);

/// Tuesday, December 15.
DateTime tuesday(int hour, [int minute = 0]) =>
    DateTime(2026, 12, 15, hour, minute);

void main() {
  final week = routine([english, work, gym, pushUps]);
  List<String> ids(List<DayTask> tasks) => [for (final t in tasks) t.entry.id];

  test('one item per task, with those of a block inside it', () {
    final day = dayOf(week, tuesday(11, 5));
    expect(ids(day), ['gym', 'work', 'english']);
    final inside = day[1].inside.single;
    expect(inside.entry, pushUps);
    expect(inside.alerts, [for (var h = 8; h <= 16; h++) tuesday(h)]);
    expect(inside.alertToShow(tuesday(11, 5)), tuesday(12));
    expect(day[1].blockEnd, tuesday(16, 30));
  });

  test('an alert has passed from its own moment on', () {
    final item = dayOf(week, tuesday(11)).first;
    expect(item.nextAlert(tuesday(6, 29)), tuesday(6, 30));
    expect(item.isOver(tuesday(6, 29)), isFalse);
    expect(item.nextAlert(tuesday(6, 30)), isNull);
    expect(item.alertToShow(tuesday(6, 30)), tuesday(6, 30));
    expect(item.isOver(tuesday(6, 30)), isTrue);
  });

  test('a block is over when it ends, not when it starts', () {
    final block = dayOf(week, tuesday(11))[1];
    expect(block.nextAlert(tuesday(11)), isNull);
    expect(block.isOver(tuesday(11)), isFalse);
    expect(block.isOver(tuesday(16, 30)), isTrue);
  });

  test('items follow the alert they show', () {
    final water = entry(
      'water',
      exactly(const [ClockTime(6, 0), ClockTime(12, 30), ClockTime(20, 0)]),
    );
    final busy = routine([...week.entries, water]);
    expect(ids(dayOf(busy, tuesday(5))), ['water', 'gym', 'work', 'english']);
    expect(ids(dayOf(busy, tuesday(11))), ['gym', 'work', 'water', 'english']);
    expect(ids(dayOf(busy, tuesday(13))), ['gym', 'work', 'english', 'water']);
  });

  test('a task stands alone on a day its block is not due', () {
    final saturday = entry(
      'stretch',
      exactly(const [ClockTime(9, 0)], on: {2, 6}),
      block: 'work',
    );
    final plan = routine([work, saturday]);
    expect(ids(dayOf(plan, tuesday(7))), ['work']);
    expect(ids(dayOf(plan, DateTime(2026, 12, 19, 7))), ['stretch']);
  });

  test('a block inside another one stands alone, with its tasks', () {
    final errands = entry(
      'errands',
      const Schedule(
        weekdays: workdays,
        frequency: Block(Window(ClockTime(12, 0), ClockTime(13, 0))),
      ),
      block: 'work',
    );
    final bank = entry(
      'bank',
      exactly(const [ClockTime(12, 15)]),
      block: 'errands',
    );
    final day = dayOf(routine([work, errands, bank]), tuesday(7));
    expect(ids(day), ['work', 'errands']);
    expect(ids(day.last.inside), ['bank']);
  });

  test('what has a schedule problem or another day is left out', () {
    final plan = routine([
      entry('none', null),
      entry('lost', const Schedule(weekdays: {2}, frequency: Every(60))),
      entry('monday', exactly(const [ClockTime(9, 0)], on: {1})),
    ]);
    expect(dayOf(plan, tuesday(7)), isEmpty);
  });

  test('the next change is an alert, the end of a block or midnight', () {
    expect(nextChange(week, tuesday(5)), tuesday(6, 30));
    expect(nextChange(week, tuesday(6, 30)), tuesday(8));
    expect(nextChange(week, tuesday(16)), tuesday(16, 30));
    expect(nextChange(week, tuesday(16, 30)), tuesday(17, 30));
    expect(nextChange(week, tuesday(17, 30)), DateTime(2026, 12, 16));
    expect(nextChange(null, tuesday(5)), DateTime(2026, 12, 16));
  });
}
