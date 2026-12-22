import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/refusals.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/activation.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/routine_format.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/names_test.dart' show namesInOrder, shuffledNames;
import '../domain/routine_format_test.dart' show guideExamples;

const workdays = {1, 2, 3, 4, 5};
const workHours = Window(ClockTime(8, 0), ClockTime(16, 0));

const evenings = Schedule(
  weekdays: {1, 3},
  frequency: ExactTimes([ClockTime(19, 0)]),
);
const mornings = Schedule(
  weekdays: {6},
  frequency: ExactTimes([ClockTime(7, 0)]),
);
const hourlyInBlock = Schedule(weekdays: {}, frequency: Every(60));
const hourlyAtWork = Schedule(
  weekdays: workdays,
  frequency: Every(60, window: workHours),
);

Task task(String id, {Schedule? usual}) => Task(
  id: id,
  name: id,
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: usual,
);

final work = task(
  'work',
  usual: const Schedule(weekdays: workdays, frequency: Block(workHours)),
);
final pushUps = task('pushups');
final english = task('english', usual: evenings);

/// Inherits a schedule that needs the block's days and window.
final stretch = task('stretch', usual: hourlyInBlock);

/// Work with push-ups (own schedule), stretching and English (inherited).
final weekdayPlan = Routine(
  id: 'r',
  name: 'Weekdays',
  entries: [
    RoutineEntry(id: 'e-work', task: work),
    RoutineEntry(
      id: 'e-pushups',
      task: pushUps,
      blockEntryId: 'e-work',
      ownSchedule: hourlyInBlock,
    ),
    RoutineEntry(id: 'e-stretch', task: stretch, blockEntryId: 'e-work'),
    RoutineEntry(id: 'e-english', task: english, blockEntryId: 'e-work'),
  ],
);

/// What [weekdayPlan] becomes once Work is gone.
final withoutWork = Routine(
  id: 'r',
  name: 'Weekdays',
  entries: [
    RoutineEntry(id: 'e-pushups', task: pushUps, ownSchedule: hourlyAtWork),
    RoutineEntry(id: 'e-stretch', task: stretch, ownSchedule: hourlyAtWork),
    RoutineEntry(id: 'e-english', task: english),
  ],
);

/// The routine of an example of the format page, new at every read.
Routine example(int i) =>
    (readRoutine(guideExamples[i]) as ReadRoutine).routine;

/// The one with supervision, and the one with a week with a block.
Routine supervised() => example(1);
Routine week() => example(2);

void main() {
  late AppDatabase db;
  late TaskRepository tasks;
  late RoutineRepository routines;
  late DateTime now;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 12, 15, 9);
    tasks = TaskRepository(db);
    routines = RoutineRepository(db, now: () => now);
    for (final t in [work, pushUps, english, stretch]) {
      await tasks.save(t);
    }
  });
  tearDown(() => db.close());

  Future<Routine?> read(String id) => routines.watch(id).first;
  Future<String?> activeRoutine() async =>
      activeAt(await routines.watchActivations().first, now)?.routineId;

  test('names are in alphabetical order, also those with accents', () async {
    for (final name in shuffledNames) {
      await routines.save(
        Routine(
          id: 'id of $name',
          name: name,
          entries: [
            for (final task in [work, stretch])
              RoutineEntry(id: '${task.id} in $name', task: task),
          ],
        ),
      );
    }
    final all = await routines.watchAll().first;
    expect([for (final routine in all) routine.name], namesInOrder);
    for (final routine in all) {
      expect([for (final e in routine.entries) e.task], [work, stretch]);
    }
  });

  test('a message that names routines has them in the same order', () async {
    for (final name in shuffledNames) {
      await routines.save(
        Routine(
          id: 'id of $name',
          name: name,
          entries: [
            RoutineEntry(id: 'block in $name', task: work),
            RoutineEntry(
              id: 'inside in $name',
              task: stretch,
              blockEntryId: 'block in $name',
            ),
          ],
        ),
      );
    }
    expect(await routines.routinesNeedingBlock('work'), namesInOrder);

    // The draft counts with its own name.
    final last = (await routines.watchAll().first).last;
    expect(
      await routines.routinesNeedingBlock(
        'work',
        draft: last.copyWith(name: 'Árbol'),
      ),
      [namesInOrder.first, 'Árbol', ...namesInOrder.sublist(1, 7)],
    );
  });

  group('saving', () {
    test('reads back what was saved', () async {
      await routines.save(weekdayPlan);
      await routines.save(const Routine(id: 'x', name: 'Empty', entries: []));
      expect(await read('r'), weekdayPlan);
      expect(await read('missing'), isNull);
      expect(await routines.watchAll().first, [
        const Routine(id: 'x', name: 'Empty', entries: []),
        weekdayPlan,
      ]);
    });

    test('keeps the order of entries', () async {
      await routines.save(weekdayPlan);
      final reversed = Routine(
        id: 'r',
        name: 'Weekdays',
        entries: weekdayPlan.entries.reversed.toList(),
      );
      await routines.save(reversed);
      expect(await read('r'), reversed);
    });

    test('an inherited entry stores no schedule of its own', () async {
      await routines.save(weekdayPlan);
      final rows = await db.select(db.routineEntries).get();
      expect(
        {for (final row in rows) row.id: row.ownScheduleId != null},
        {
          'e-work': false,
          'e-pushups': true,
          'e-stretch': false,
          'e-english': false,
        },
      );
      await tasks.save(english.copyWith(usualSchedule: mornings));
      final entry = (await read('r'))!.entries.last;
      expect(entry.inherits, isTrue);
      expect(entry.task.usualSchedule, mornings);
    });

    test('going back to inheriting unlinks the own schedule, which goes on as '
        'it was', () async {
      Routine plan({Schedule? own}) => Routine(
        id: 'r',
        name: 'R',
        entries: [RoutineEntry(id: 'e', task: english, ownSchedule: own)],
      );
      await routines.save(plan(own: mornings));
      final row = await db.select(db.routineEntries).getSingle();
      Future<Map<String, Object?>> old() async =>
          (await db
                  .customSelect(
                    "SELECT * FROM schedules WHERE id = '${row.ownScheduleId}'",
                  )
                  .getSingle())
              .data;
      final before = await old();
      await routines.save(plan());
      expect(await read('r'), plan());
      final unlinked = await db.select(db.routineEntries).getSingle();
      expect(unlinked.ownScheduleId, isNull);
      expect(await old(), before);

      // Hours of its own again are a new schedule.
      await routines.save(plan(own: evenings));
      expect(await read('r'), plan(own: evenings));
      final again = await db.select(db.routineEntries).getSingle();
      expect(again.ownScheduleId, isNot(row.ownScheduleId));
      expect(await old(), before);
    });

    test('never writes to the tasks', () async {
      final stale = Routine(
        id: 'r',
        name: 'R',
        entries: [RoutineEntry(id: 'e', task: english)],
      );
      final renamed = english.copyWith(name: 'French', usualSchedule: mornings);
      await tasks.save(renamed);
      await routines.save(stale);
      expect(await tasks.watchAll().first, contains(renamed));
      expect((await read('r'))!.entries.single.task, renamed);
    });

    test('a task that was never saved is an error', () async {
      final routine = Routine(
        id: 'r',
        name: 'R',
        entries: [RoutineEntry(id: 'e', task: task('unknown'))],
      );
      await expectLater(routines.save(routine), throwsArgumentError);
      expect(await read('r'), isNull);
    });

    test('only touches the rows that changed', () async {
      await routines.save(weekdayPlan);
      final before = await db.select(db.routineEntries).get();
      await routines.save(
        Routine(id: 'r', name: 'Renamed', entries: weekdayPlan.entries),
      );
      expect((await read('r'))!.name, 'Renamed');
      expect(await db.select(db.routineEntries).get(), before);
    });
  });

  group('adding', () {
    test('adds a new routine with its tasks', () async {
      for (final r in [week(), supervised()]) {
        await routines.add(r);
        expect(await read(r.id), r);
      }
    });

    test('keeps the tasks of a block inside it', () async {
      final r = week();
      await routines.add(r);
      final entries = (await read(r.id))!.entries;
      final block = entries.singleWhere((e) => e.task.name == 'Work');
      expect(
        {
          for (final e in entries)
            if (e.blockEntryId == block.id) e.task.name,
        },
        {'Stretch', 'Send the report'},
      );
    });

    test('adds the same file twice as two routines', () async {
      final before = await tasks.watchAll().first;
      final first = week();
      final second = week();
      await routines.add(first);
      await routines.add(second);
      expect(await routines.watchAll().first, hasLength(2));
      expect(await tasks.watchAll().first, hasLength(before.length + 8));
      Set<String> taskIds(Routine r) => {for (final e in r.entries) e.task.id};
      expect(taskIds(first).intersection(taskIds(second)), isEmpty);
    });

    test('adds nothing when it fails halfway', () async {
      final before = await tasks.watchAll().first;
      await db.customStatement(
        'CREATE TRIGGER fail BEFORE INSERT ON routine_entries '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      await expectLater(
        routines.add(week()),
        throwsA(predicate((error) => '$error'.contains('disk full'))),
      );
      expect(await tasks.watchAll().first, before);
      expect(await routines.watchAll().first, isEmpty);
    });

    test('changes nothing that was there', () async {
      final old = task('Work');
      final plan = Routine(
        id: 'old',
        name: 'My week',
        entries: [RoutineEntry(id: 'e-old', task: old)],
      );
      await tasks.save(old);
      await routines.save(plan);
      await routines.add(week());
      expect(await tasks.watchAll().first, contains(old));
      expect(await read('old'), plan);
    });
  });

  group('positions', () {
    Future<Map<String, RoutineEntryRow>> stored() async => {
      for (final row in await db.select(db.routineEntries).get()) row.id: row,
    };

    /// Three entries that need no block.
    final simple = Routine(
      id: 'r',
      name: 'Plan',
      entries: [
        for (final id in ['a', 'b', 'c']) RoutineEntry(id: id, task: english),
      ],
    );
    setUp(() => routines.save(simple));

    test('removing an entry writes no other', () async {
      final before = await stored();
      await routines.removeEntry('a');
      final after = await stored();
      expect(after['a']!.deletedAt, isNotNull);
      expect(after['b'], before['b']);
      expect(after['c'], before['c']);
    });

    test('adding one at the end writes no other, also after a gap', () async {
      await routines.removeEntry('b');
      final before = await stored();
      await routines.update(
        'r',
        (latest) => latest.copyWith(
          entries: [
            ...latest.entries,
            RoutineEntry(id: 'new', task: english),
          ],
        ),
      );
      final after = await stored();
      expect({...after}..remove('new'), before);
      expect(after['new']!.position, 3);
    });

    test('a new order moves only what it needs', () async {
      await routines.removeEntry('a');
      final before = await stored();
      final [b, c] = (await read('r'))!.entries;
      await routines.save(simple.copyWith(entries: [c, b]));
      final after = await stored();
      expect(after['c'], before['c']);
      expect(after['b']!.position, 3);
      expect([for (final e in (await read('r'))!.entries) e.id], ['c', 'b']);
    });

    test('one added in between moves those after it', () async {
      final [a, b, c] = simple.entries;
      final before = await stored();
      await routines.save(
        simple.copyWith(
          entries: [
            a,
            RoutineEntry(id: 'new', task: english),
            b,
            c,
          ],
        ),
      );
      final after = await stored();
      expect(after['a'], before['a']);
      expect(
        [for (final e in (await read('r'))!.entries) e.id],
        ['a', 'new', 'b', 'c'],
      );
    });

    group('that are equal', () {
      /// All in the same place, as when several devices add one at the end.
      Future<void> saveTied(List<String> ids) async {
        await routines.save(
          simple.copyWith(
            entries: [
              for (final id in ids) RoutineEntry(id: id, task: english),
            ],
          ),
        );
        await db.customStatement('UPDATE routine_entries SET position = 5');
      }

      Future<List<String>> shown() async => [
        for (final e in (await read('r'))!.entries) e.id,
      ];

      test('stay while the id gives the order', () async {
        // The database orders by code point: Dart would put the last first.
        await saveTied(['x', 'y', '\u{FF5E}', '\u{1F600}']);
        final before = await stored();
        expect(await shown(), ['x', 'y', '\u{FF5E}', '\u{1F600}']);
        await routines.update('r', (latest) => latest.copyWith(name: 'New'));
        expect((await read('r'))!.name, 'New');
        expect(await stored(), before);
      });

      for (final order in [
        ['x', 'z', 'y'],
        ['y', 'x', 'z'],
        ['z', 'y', 'x'],
        ['x', 'a new one', 'y', 'z'],
        ['x', 'zz new', 'y', 'z'],
      ]) {
        test('end in the order that was saved: $order', () async {
          await saveTied(['x', 'y', 'z']);
          await routines.save(
            simple.copyWith(
              entries: [
                for (final id in order) RoutineEntry(id: id, task: english),
              ],
            ),
          );
          expect(await shown(), order);
        });
      }
    });

    test('an entry whose task has not arrived is not written when the one '
        'before it goes', () async {
      await routines.save(
        simple.copyWith(
          entries: [
            simple.entries.first,
            RoutineEntry(id: 'unseen', task: pushUps),
          ],
        ),
      );
      await db.customStatement("DELETE FROM tasks WHERE id = 'pushups'");
      final before = await stored();
      await routines.removeEntry('a');
      expect((await stored())['unseen'], before['unseen']);
    });
  });

  group('the block and the own schedule of an entry count as one', () {
    /// When all was stored: ahead, as for a clock that is slow. The schedules
    /// a bit later, to see that both rows take the same time.
    const entriesAt = '2100-01-01T00:00:00.000Z';
    const schedulesAt = '2100-01-01T00:00:00.500Z';

    setUp(() async {
      await routines.save(weekdayPlan);
      await db.customStatement('UPDATE routine_entries SET updated_at = ?', [
        entriesAt,
      ]);
      await db.customStatement('UPDATE schedules SET updated_at = ?', [
        schedulesAt,
      ]);
    });

    Future<(DateTime, DateTime)> times() async {
      final entry = await (db.select(
        db.routineEntries,
      )..where((e) => e.id.equals('e-pushups'))).getSingle();
      final own = await (db.select(
        db.schedules,
      )..where((s) => s.id.equals(entry.ownScheduleId!))).getSingle();
      return (entry.updatedAt, own.updatedAt);
    }

    Future<void> replace({String? block, Schedule? own}) => routines.update(
      'r',
      (latest) => latest.copyWith(
        entries: [
          for (final e in latest.entries)
            e.id == 'e-pushups'
                ? RoutineEntry(
                    id: e.id,
                    task: e.task,
                    blockEntryId: block,
                    ownSchedule: own,
                  )
                : e,
        ],
      ),
    );

    final both = DateTime.parse(schedulesAt)
        .add(const Duration(milliseconds: 1));

    test('a new block stamps both', () async {
      await replace(own: hourlyInBlock);
      expect(await times(), (both, both));
    });

    test('new hours stamp both', () async {
      await replace(block: 'e-work', own: evenings);
      expect(await times(), (both, both));
    });

    test('the release from a removed block stamps both', () async {
      await routines.removeEntry('e-work');
      expect(await times(), (both, both));
    });

    test('a new position stamps only the entry', () async {
      await routines.update(
        'r',
        (latest) => latest.copyWith(entries: [...latest.entries.reversed]),
      );
      expect(await times(), (
        DateTime.parse(entriesAt).add(const Duration(milliseconds: 1)),
        DateTime.parse(schedulesAt),
      ));
    });

    test('keeping the usual schedule stamps only who inherited it', () async {
      final before = await times();
      await routines.keepUsualSchedule('stretch');
      expect((await read('r'))!.entries[2].ownSchedule, hourlyInBlock);
      expect((await read('r'))!.entries[2].blockEntryId, 'e-work');
      expect(await times(), before);
    });
  });

  group('while a row of a deleted block has not arrived', () {
    for (final (table, id) in [
      ('tasks', "'work'"),
      ('schedules', "(SELECT usual_schedule_id FROM tasks WHERE id = 'work')"),
      ('routine_entries', "'e-work'"),
    ]) {
      test('its entries stay in it: $table', () async {
        await routines.save(weekdayPlan);
        await db.customStatement(
          "UPDATE routine_entries SET deleted_at = '2026-12-15T09:00:00.000Z' "
          "WHERE id = 'e-work'",
        );
        await db.customStatement('DELETE FROM $table WHERE id = $id');
        final before = await db.select(db.routineEntries).get();
        await routines.update('r', (latest) => latest.copyWith(name: 'New'));
        expect((await read('r'))!.name, 'New');
        final after = await db.select(db.routineEntries).get();
        expect(
          [for (final e in after) (e.id, e.blockEntryId, e.ownScheduleId)],
          [for (final e in before) (e.id, e.blockEntryId, e.ownScheduleId)],
        );
      });
    }

    test('they take the hours of the block when its own are known', () async {
      await routines.save(
        weekdayPlan.copyWith(
          entries: [
            RoutineEntry(
              id: 'e-work',
              task: work,
              ownSchedule: work.usualSchedule,
            ),
            ...weekdayPlan.entries.skip(1),
          ],
        ),
      );
      await db.customStatement(
        "UPDATE routine_entries SET deleted_at = '2026-12-15T09:00:00.000Z' "
        "WHERE id = 'e-work'",
      );
      await db.customStatement("DELETE FROM tasks WHERE id = 'work'");
      await routines.update('r', (latest) => latest);
      expect(await read('r'), withoutWork);
    });

    /// The own schedule of `e-pushups` has not arrived.
    Future<RoutineEntryRow> loseOwn() async {
      await routines.save(weekdayPlan);
      final row = await (db.select(
        db.routineEntries,
      )..where((e) => e.id.equals('e-pushups'))).getSingle();
      await db.customStatement('DELETE FROM schedules WHERE id = ?', [
        row.ownScheduleId,
      ]);
      return row;
    }

    Future<void> expectWaits(RoutineEntryRow row) async {
      final after = await (db.select(
        db.routineEntries,
      )..where((e) => e.id.equals('e-pushups'))).getSingle();
      expect(after, row);
      expect(
        await (db.select(
          db.schedules,
        )..where((s) => s.id.equals(row.ownScheduleId!))).get(),
        isEmpty,
      );
    }

    test('an entry whose own schedule has not arrived stays in a removed '
        'block', () async {
      // It has a usual schedule that would borrow, which is not the one it has.
      await tasks.save(pushUps.copyWith(usualSchedule: hourlyInBlock));
      final row = await loseOwn();
      await routines.removeEntry('e-work');
      await expectWaits(row);
    });

    test('keeping the usual schedule leaves who waits for its own', () async {
      await tasks.save(pushUps.copyWith(usualSchedule: evenings));
      final row = await loseOwn();
      await routines.keepUsualSchedule('pushups');
      await expectWaits(row);
    });

    test('an own schedule that has not arrived stays linked', () async {
      await routines.save(weekdayPlan);
      final row = await (db.select(
        db.routineEntries,
      )..where((e) => e.id.equals('e-pushups'))).getSingle();
      await db.customStatement('DELETE FROM schedules WHERE id = ?', [
        row.ownScheduleId,
      ]);
      await routines.update('r', (latest) => latest.copyWith(name: 'New'));
      final after = await (db.select(
        db.routineEntries,
      )..where((e) => e.id.equals('e-pushups'))).getSingle();
      expect(after, row);
    });
  });

  group('an entry whose task has not arrived', () {
    /// [weekdayPlan] where the task of [id] is not here yet.
    Future<RoutineEntryRow> hide(String id, String taskId) async {
      await routines.save(weekdayPlan);
      await db.customStatement('DELETE FROM tasks WHERE id = ?', [taskId]);
      return (db.select(
        db.routineEntries,
      )..where((e) => e.id.equals(id))).getSingle();
    }

    Future<List<String>> order() async {
      final rows =
          await (db.select(db.routineEntries)
                ..where((e) => e.deletedAt.isNull())
                ..orderBy([
                  (e) => OrderingTerm(expression: e.position),
                  (e) => OrderingTerm(expression: e.id),
                ]))
              .get();
      // There may be gaps, but no two in the same place.
      final positions = [for (final row in rows) row.position];
      expect(positions.toSet(), hasLength(rows.length));
      return [for (final row in rows) row.id];
    }

    test('is not shown, and saving leaves it as it was', () async {
      final hidden = await hide('e-pushups', 'pushups');
      final before = await db.select(db.routineEntries).get();
      final shown = (await read('r'))!;
      expect(
        [for (final e in shown.entries) e.id],
        ['e-work', 'e-stretch', 'e-english'],
      );
      await routines.save(shown.copyWith(name: 'Renamed'));
      expect(await db.select(db.routineEntries).get(), before);
      final own = await (db.select(
        db.schedules,
      )..where((s) => s.id.equals(hidden.ownScheduleId!))).getSingle();
      expect(own.deletedAt, isNull);

      await tasks.save(pushUps);
      expect(await read('r'), weekdayPlan.copyWith(name: 'Renamed'));
    });

    test('stays after the one it followed', () async {
      await hide('e-pushups', 'pushups');
      final shown = (await read('r'))!;
      final [block, stretching, english] = shown.entries;
      await routines.save(
        shown.copyWith(entries: [english, block, stretching]),
      );
      expect(await order(), ['e-english', 'e-work', 'e-pushups', 'e-stretch']);
      await routines.removeEntry('e-english');
      expect(await order(), ['e-work', 'e-pushups', 'e-stretch']);
    });

    test('stays before the next one when the one it followed goes', () async {
      await hide('e-stretch', 'stretch');
      await routines.removeEntry('e-pushups');
      expect(await order(), ['e-work', 'e-stretch', 'e-english']);
      await routines.removeEntry('e-work');
      expect(await order(), ['e-stretch', 'e-english']);
    });

    test('keeps the entries inside it, when it is a block', () async {
      await hide('e-work', 'work');
      final shown = (await read('r'))!;
      expect(shown.entries, hasLength(3));
      await routines.save(shown.copyWith(name: 'Renamed'));
      await tasks.save(work);
      expect(await read('r'), weekdayPlan.copyWith(name: 'Renamed'));
    });

    test('goes with its routine', () async {
      await hide('e-pushups', 'pushups');
      await routines.delete('r');
      expect(await order(), isEmpty);
    });
  });

  group('watching', () {
    test('emits when a task inside is renamed', () async {
      await routines.save(weekdayPlan);
      final renamed = english.copyWith(name: 'French');
      final expectations = [
        for (final stream in [
          routines.watch('r').map((r) => r!),
          routines.watchAll().map((all) => all.single),
        ])
          expectLater(
            stream.map((r) => r.entries.last.task),
            emitsInOrder([english, emitsThrough(renamed)]),
          ),
      ];
      await pumpEventQueue();
      await tasks.save(renamed);
      await Future.wait(expectations);
    });

    test('emits when an inherited or own schedule changes', () async {
      await routines.save(weekdayPlan);
      final schedules = routines
          .watch('r')
          .map((r) => [r!.entries[1].ownSchedule, r.scheduleOf(r.entries[3])]);
      final expectation = expectLater(
        schedules,
        emitsInOrder([
          [hourlyInBlock, evenings],
          emitsThrough([hourlyInBlock, mornings]),
          emitsThrough([evenings, mornings]),
        ]),
      );
      await pumpEventQueue();
      await tasks.save(english.copyWith(usualSchedule: mornings));
      await pumpEventQueue();
      await routines.save(
        Routine(
          id: 'r',
          name: 'Weekdays',
          entries: [
            for (final e in weekdayPlan.entries)
              e.id == 'e-pushups'
                  ? RoutineEntry(
                      id: e.id,
                      task: e.task,
                      blockEntryId: e.blockEntryId,
                      ownSchedule: evenings,
                    )
                  : e,
          ],
        ),
      );
      await expectation;
    });
  });

  group('updating', () {
    Routine renamed(Routine latest) => latest.copyWith(name: 'Renamed');

    test('changes the stored routine, not an old copy', () async {
      await routines.save(weekdayPlan);
      await routines.removeEntry('e-work');
      await routines.update('r', renamed);
      expect(await read('r'), withoutWork.copyWith(name: 'Renamed'));
    });

    test('a failure afterwards undoes everything', () async {
      await routines.save(weekdayPlan);
      await expectLater(
        routines.update(
          'r',
          renamed,
          afterwards: () async {
            await tasks.saveUsualSchedule('english', mornings);
            throw Exception('disk full');
          },
        ),
        throwsException,
      );
      expect(await read('r'), weekdayPlan);
    });

    test('a routine that is gone stays gone', () async {
      await routines.save(weekdayPlan);
      await routines.delete('r');
      await expectLater(
        routines.update('r', renamed),
        throwsA(isA<RoutineGone>()),
      );
      expect(await read('r'), isNull);
    });
  });

  group('a block with tasks inside', () {
    const longer = Schedule(
      weekdays: workdays,
      frequency: Block(Window(ClockTime(8, 0), ClockTime(18, 0))),
    );
    final refused = throwsA(
      isA<BlockInUse>().having((e) => e.routines, 'routines', ['Weekdays']),
    );

    test('keeps its task a block', () async {
      await routines.save(weekdayPlan);
      expect(await routines.routinesNeedingBlock('work'), ['Weekdays']);
      expect(await routines.routinesNeedingBlock('pushups'), isEmpty);
      await expectLater(tasks.saveUsualSchedule('work', evenings), refused);
      await expectLater(
        tasks.save(work.copyWith(name: 'Job', usualSchedule: evenings)),
        refused,
      );
      await expectLater(
        tasks.save(work.copyWith(clearUsualSchedule: true)),
        refused,
      );
      expect(await read('r'), weekdayPlan);

      final job = work.copyWith(name: 'Job', usualSchedule: longer);
      await tasks.save(job);
      expect((await read('r'))!.entries.first.task, job);
    });

    test('does not when the block is its own, not the usual one', () async {
      await routines.save(
        weekdayPlan.copyWith(
          entries: [
            RoutineEntry(
              id: 'e-work',
              task: work,
              ownSchedule: work.usualSchedule,
            ),
            ...weekdayPlan.entries.skip(1),
          ],
        ),
      );
      expect(await routines.routinesNeedingBlock('work'), isEmpty);
      await tasks.saveUsualSchedule('work', evenings);
    });

    test('stops counting once the tasks or the routine are gone', () async {
      await routines.save(weekdayPlan);
      await routines.duplicate('r', name: 'Copy');
      expect(await routines.routinesNeedingBlock('work'), ['Copy', 'Weekdays']);
      final copy = (await routines.watchAll().first).first;
      await routines.delete(copy.id);
      expect(await routines.routinesNeedingBlock('work'), ['Weekdays']);
      for (final id in ['e-pushups', 'e-stretch', 'e-english']) {
        await routines.removeEntry(id);
      }
      await tasks.saveUsualSchedule('work', evenings);
    });

    test('a task already broken can change in other ways', () async {
      await routines.save(weekdayPlan);
      final row = await (db.select(
        db.tasks,
      )..where((t) => t.id.equals('work'))).getSingle();
      await db.putSchedule(row.usualScheduleId, evenings);
      final job = work.copyWith(name: 'Job', usualSchedule: evenings);
      await tasks.save(job);
      expect((await read('r'))!.entries.first.task, job);
    });
  });

  group('duplicating', () {
    test('a duplicate shares tasks but not entries or own schedules', () async {
      await routines.save(weekdayPlan);
      final copyId = await routines.duplicate('r', name: 'Copy');
      final copy = (await read(copyId))!;

      expect(copyId, isNot('r'));
      expect(copy.name, 'Copy');
      expect(
        [for (final e in copy.entries) e.task],
        [for (final e in weekdayPlan.entries) e.task],
      );
      expect(
        {for (final e in copy.entries) e.id}
            .intersection({for (final e in weekdayPlan.entries) e.id}),
        isEmpty,
      );
      expect(
        [for (final e in copy.entries) e.blockEntryId],
        [null, for (var i = 0; i < 3; i++) copy.entries.first.id],
      );
      expect(copy.entries[1].ownSchedule, hourlyInBlock);

      await routines.save(
        Routine(
          id: copy.id,
          name: copy.name,
          entries: [
            for (final e in copy.entries)
              RoutineEntry(
                id: e.id,
                task: e.task,
                blockEntryId: e.blockEntryId,
                ownSchedule: e.inherits ? null : evenings,
              ),
          ],
        ),
      );
      expect((await read(copyId))!.entries[1].ownSchedule, evenings);
      expect(await read('r'), weekdayPlan);
      expect(await tasks.watchAll().first, hasLength(4));
    });

    test('does not activate the copy', () async {
      await routines.save(weekdayPlan);
      await routines.play('r');
      await routines.duplicate('r', name: 'Copy');
      expect(await activeRoutine(), 'r');
    });

    test('a routine that does not exist is an error', () async {
      await expectLater(
        routines.duplicate('missing', name: 'Copy'),
        throwsA(isA<RoutineGone>()),
      );
    });
  });

  group('removing a block', () {
    setUp(() => routines.save(weekdayPlan));

    Future<int> pushUpsOnTuesday() async => planFor(
      (await read('r'))!,
      DateTime(2026, 12, 15),
    ).where((p) => p.entry.id == 'e-pushups').length;

    test('keeps the days and hours of the tasks inside', () async {
      await routines.removeEntry('e-work');
      expect(await read('r'), withoutWork);
      final row = await (db.select(
        db.routineEntries,
      )..where((e) => e.id.equals('e-work'))).getSingle();
      expect(row.deletedAt, isNotNull);
    });

    test('saving the routine without it does the same', () async {
      await routines.save(
        Routine(
          id: 'r',
          name: 'Weekdays',
          entries: weekdayPlan.entries.sublist(1),
        ),
      );
      expect(await read('r'), withoutWork);
    });

    test('deleting a task used as a block does the same', () async {
      await tasks.delete('work');
      expect(await read('r'), withoutWork);
    });

    test(
      'saving the same draft without it twice changes nothing more',
      () async {
        final draft = Routine(
          id: 'r',
          name: 'Weekdays',
          entries: weekdayPlan.entries.sublist(1),
        );
        await routines.save(draft);
        final entries = await db.select(db.routineEntries).get();
        final schedules = await db.select(db.schedules).get();

        await routines.save(draft);
        expect(await pushUpsOnTuesday(), 9);
        expect(await read('r'), withoutWork);
        expect(await db.select(db.routineEntries).get(), entries);
        expect(
          [for (final s in await db.select(db.schedules).get()) s.updatedAt],
          [for (final s in schedules) s.updatedAt],
        );
      },
    );

    test(
      'saving the draft again after its task was deleted does too',
      () async {
        final draft = Routine(
          id: 'r',
          name: 'Weekdays',
          entries: weekdayPlan.entries.sublist(1),
        );
        await routines.save(draft);
        await tasks.delete('work');
        await routines.save(draft);
        expect(await pushUpsOnTuesday(), 9);
        expect(await read('r'), withoutWork);
      },
    );

    test(
      'saving an old copy after its task was deleted does the same',
      () async {
        await tasks.delete('work');
        await routines.save(weekdayPlan);
        expect(await read('r'), withoutWork);
      },
    );

    test(
      'uses the block schedule of this routine, not the usual one',
      () async {
        const ownHours = Window(ClockTime(10, 0), ClockTime(12, 0));
        await routines.save(
          Routine(
            id: 'r',
            name: 'Weekdays',
            entries: [
              RoutineEntry(
                id: 'e-work',
                task: work,
                ownSchedule: const Schedule(
                  weekdays: {6},
                  frequency: Block(ownHours),
                ),
              ),
              ...weekdayPlan.entries.sublist(1),
            ],
          ),
        );
        await routines.removeEntry('e-work');
        expect(
          (await read('r'))!.entries.first.ownSchedule,
          const Schedule(
            weekdays: {6},
            frequency: Every(60, window: ownHours),
          ),
        );
      },
    );

    test('uses the stored task when the routine holds an old copy', () async {
      await tasks.save(
        stretch.copyWith(
          usualSchedule: const Schedule(weekdays: {}, frequency: Every(30)),
        ),
      );
      await routines.save(
        Routine(
          id: 'r',
          name: 'Weekdays',
          entries: weekdayPlan.entries.sublist(1),
        ),
      );
      expect(
        (await read('r'))!.entries[1].ownSchedule,
        const Schedule(
          weekdays: workdays,
          frequency: Every(30, window: workHours),
        ),
      );
    });
  });

  test('removing an entry leaves the others alone', () async {
    await routines.save(weekdayPlan);
    await routines.removeEntry('e-pushups');
    expect((await read('r'))!.entries, [
      weekdayPlan.entries[0],
      weekdayPlan.entries[2],
      weekdayPlan.entries[3],
    ]);
    await routines.removeEntry('missing');
    expect((await read('r'))!.entries, hasLength(3));
  });

  test('deleting a routine marks it, its entries and own schedules', () async {
    await routines.save(weekdayPlan);
    await routines.delete('r');
    expect(await read('r'), isNull);
    expect(await routines.watchAll().first, isEmpty);

    final routine = await db.select(db.routines).getSingle();
    expect(routine.deletedAt, isNotNull);
    final entries = await db.select(db.routineEntries).get();
    expect(entries, hasLength(4));
    expect(entries.map((e) => e.deletedAt), everyElement(isNotNull));
    final ownId = entries.firstWhere((e) => e.id == 'e-pushups').ownScheduleId!;
    final deletedSchedules = await (db.select(
      db.schedules,
    )..where((s) => s.deletedAt.isNotNull())).get();
    expect([for (final s in deletedSchedules) s.id], [ownId]);
    expect(await tasks.watchAll().first, hasLength(4));
  });

  group('activations', () {
    setUp(() async {
      await routines.save(weekdayPlan);
      await routines.save(const Routine(id: 'x', name: 'Trip', entries: []));
    });

    test('deleting the active routine leaves none active', () async {
      await routines.play('x');
      now = now.add(const Duration(hours: 1));
      await routines.play('r');
      expect(await activeRoutine(), 'r');

      final expectation = expectLater(
        routines.watchActivations().map((all) => all.last.routineId),
        emitsInOrder(['r', emitsThrough(isNull)]),
      );
      await pumpEventQueue();
      await routines.delete('r');
      await expectation;
      expect(await activeRoutine(), isNull);
      final rows = await db.select(db.activations).get();
      expect([for (final a in rows) a.routineId], ['x', 'r']);
      expect([for (final a in rows) a.deletedAt], [null, null]);
    });

    test('a deleted earlier routine never comes back', () async {
      await routines.play('r');
      now = now.add(const Duration(hours: 1));
      await routines.play('x', until: DateTime(2026, 12, 16));
      await routines.delete('r');
      expect(await activeRoutine(), 'x');
      now = DateTime(2026, 12, 17);
      expect(await activeRoutine(), isNull);
    });

    test('play then pause are both kept in the history', () async {
      final played = now;
      await routines.play('r', until: DateTime(2026, 12, 20, 18, 30));
      now = now.add(const Duration(milliseconds: 1));
      await routines.pause();

      final history = await routines.watchActivations().first;
      expect(
        [for (final a in history) (a.routineId, a.startedAt, a.until)],
        [('r', played, DateTime(2026, 12, 20)), (null, now, null)],
      );
      expect(await activeRoutine(), isNull);
    });

    test('the start is stored in UTC and read in local time', () async {
      await routines.play('r');
      final raw = await db
          .customSelect('SELECT started_at FROM activations')
          .getSingle();
      final text = raw.read<String>('started_at');
      expect(text, endsWith('Z'));
      expect(DateTime.parse(text), now.toUtc());

      final activation = (await routines.watchActivations().first).single;
      expect(activation.startedAt, now);
      expect(activation.startedAt.isUtc, isFalse);
    });

    test('a start stored with an offset still reads and sorts', () async {
      // Their text sorts the other way round than their moments.
      now = DateTime.utc(2026, 12, 15, 9).toLocal();
      await routines.play('x');
      now = DateTime.utc(2026, 12, 15, 11).toLocal();
      await routines.play('r');
      final rows = await db.select(db.activations).get();
      final earlier = rows.firstWhere((a) => a.routineId == 'x').id;
      await db.customStatement(
        'UPDATE activations SET started_at = ? WHERE id = ?',
        ['2026-12-15T15:30:00.000 +05:00', earlier],
      );

      final history = await routines.watchActivations().first;
      expect(
        [for (final a in history) (a.routineId, a.startedAt)],
        [
          ('x', DateTime.utc(2026, 12, 15, 10, 30).toLocal()),
          ('r', DateTime.utc(2026, 12, 15, 11).toLocal()),
        ],
      );
      expect(await activeRoutine(), 'r');
    });

    test('playing one that is unknown or deleted is refused', () async {
      await routines.play('x');
      await routines.delete('r');
      for (final id in ['r', 'never saved']) {
        await expectLater(routines.play(id), throwsA(isA<RoutineGone>()));
      }
      expect(await activeRoutine(), 'x');
      expect(await routines.watchActivations().first, hasLength(1));
    });

    test('the last one wins when two start at the same moment', () async {
      await routines.play('r');
      await routines.pause();
      await routines.play('x');
      expect(await activeRoutine(), 'x');
    });
  });
}
