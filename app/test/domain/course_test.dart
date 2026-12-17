import 'package:el_patron/domain/course.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:flutter_test/flutter_test.dart';

Duration s(num n) => Duration(milliseconds: (n * 1000).round());

List<TimedPart> parts(int n, {int rest = 15, int seconds = 60}) => [
  for (var i = 0; i < n; i++)
    TimedPart(
      Part(name: 'p$i'),
      seconds: seconds,
      restAfter: i == n - 1 ? 0 : rest,
    ),
];

Course course(
  int n, {
  int rest = 15,
  WhenTimeEnds when = WhenTimeEnds.advance,
}) => Course(
  parts(n, rest: rest),
  whenTimeEnds: when,
  now: Duration.zero,
);

CourseEvent ev(CourseEventKind kind, num at) => (kind: kind, at: s(at));

List<CourseEvent> countdown(num end) => [
  for (final k in [3, 2, 1]) ev(CourseEventKind.countdown, end - k),
];

void main() {
  test('ready lasts 5 s, then the first part, then a rest, then part 1', () {
    final c = course(3);
    expect(c.stage, Stage.ready);
    c.advance(s(5));
    expect(c.stage, Stage.part);
    expect(c.partIndex, 0);
    expect(c.remaining(s(5)), s(60));
    c.advance(s(65));
    expect(c.stage, Stage.rest);
    expect(c.partIndex, 0);
    expect(c.remaining(s(65)), s(15));
    expect(c.next!.part.name, 'p1');
    c.advance(s(80));
    expect(c.stage, Stage.part);
    expect(c.partIndex, 1);
  });

  test('a whole run gives every event in order with its exact moment', () {
    final c = course(3);
    final events = c.advance(s(3600));
    expect(events, [
      ...countdown(5),
      ev(CourseEventKind.partStarted, 5),
      ...countdown(65),
      ev(CourseEventKind.restStarted, 65),
      ...countdown(80),
      ev(CourseEventKind.partStarted, 80),
      ...countdown(140),
      ev(CourseEventKind.restStarted, 140),
      ...countdown(155),
      ev(CourseEventKind.partStarted, 155),
      ...countdown(215),
      ev(CourseEventKind.finished, 215),
    ]);
    expect(c.stage, Stage.finished);
    expect(c.partsDone, 3);
    expect(c.timeSpent(s(3600)), s(210));
    expect(c.remaining(s(3600)), Duration.zero);
    expect(c.partIndex, 2);
    expect(c.next, isNull);
  });

  test('a stage shorter than 3 s only counts down what fits', () {
    final c = Course(
      const [
        TimedPart(Part(name: 'a'), seconds: 5, restAfter: 2),
        TimedPart(Part(name: 'b'), seconds: 5, restAfter: 0),
      ],
      whenTimeEnds: WhenTimeEnds.advance,
      now: Duration.zero,
    );
    final events = c.advance(s(100));
    final inRest = events.where((e) => e.at > s(10) && e.at < s(12));
    expect(inRest.map((e) => e.kind), [CourseEventKind.countdown]);
    expect(inRest.single.at, s(11));
  });

  for (final when in WhenTimeEnds.values) {
    test('calling advance often or once gives the same ($when)', () {
      List<CourseEvent> run(Duration step) {
        final c = course(3, when: when);
        final out = <CourseEvent>[];
        var t = Duration.zero;
        while (t < s(400)) {
          t += step;
          if (t >= s(100) && t - step < s(100)) {
            c.setAway(true, s(100));
          }
          if (t >= s(250) && t - step < s(250)) {
            c.setAway(false, s(250));
          }
          out.addAll(c.advance(t));
        }
        results[step] = (
          c.stage,
          c.partIndex,
          c.partsDone,
          c.timeSpent(s(400)),
          c.timeAway(s(400)),
        );
        return out;
      }

      results.clear();
      final fine = run(const Duration(milliseconds: 200));
      final coarse = run(s(400));
      expect(fine, coarse);
      expect(results[const Duration(milliseconds: 200)], results[s(400)]);
    });
  }

  test('wait: the part stays, the clock goes negative and it insists', () {
    final c = course(2, when: WhenTimeEnds.wait);
    final events = c.advance(s(95));
    expect(c.stage, Stage.part);
    expect(c.partIndex, 0);
    expect(c.remaining(s(95)), s(-30));
    expect(events.where((e) => e.kind == CourseEventKind.insisted).toList(), [
      ev(CourseEventKind.insisted, 95),
    ]);
    expect(c.advance(s(125)).where((e) => e.kind == CourseEventKind.insisted), [
      ev(CourseEventKind.insisted, 125),
    ]);
    expect(c.timeSpent(s(125)), s(120));
  });

  test('finishPart in extra time counts all of it and is not hurried', () {
    final c = course(2, when: WhenTimeEnds.wait)..advance(s(99));
    final events = c.finishPart(s(100));
    expect(events.map((e) => e.kind), isNot(contains(CourseEventKind.hurried)));
    expect(events.last, ev(CourseEventKind.restStarted, 100));
    expect(c.timeSpent(s(100)), s(95));
  });

  test('finishPart early is hurried; later it is not; in a rest nothing', () {
    var c = course(3)..advance(s(9));
    var events = c.finishPart(s(10));
    expect(events, [
      ev(CourseEventKind.hurried, 10),
      ev(CourseEventKind.restStarted, 10),
    ]);
    expect(c.stage, Stage.rest);
    expect(c.partsDone, 1);
    expect(c.finishPart(s(11)), isEmpty);
    expect(c.stage, Stage.rest);

    c = course(3)..advance(s(44));
    events = c.finishPart(s(45));
    expect(events.map((e) => e.kind), isNot(contains(CourseEventKind.hurried)));
    expect(events.last.kind, CourseEventKind.restStarted);
  });

  test('finishPart in ready does nothing', () {
    final c = course(3)..advance(s(1));
    final events = c.finishPart(s(2));
    expect(events.map((e) => e.kind), [CourseEventKind.countdown]);
    expect(c.stage, Stage.ready);
    expect(c.partsDone, 0);
  });

  test('a late finishPart does not act on a stage that was never seen', () {
    final c = course(3)..advance(s(60));
    // The part ended at 65 by itself; the touch comes in the rest.
    final events = c.finishPart(s(70));
    expect(c.stage, Stage.rest);
    expect(events.map((e) => e.kind), contains(CourseEventKind.restStarted));
    expect(events.map((e) => e.kind), isNot(contains(CourseEventKind.hurried)));
    expect(c.partsDone, 1);
  });

  test('skipRest goes to the next part; late touches do nothing', () {
    final c = course(3)..advance(s(30));
    expect(c.skipRest(s(31)), isEmpty);
    expect(c.stage, Stage.part);
    c.advance(s(66));
    final e2 = c.skipRest(s(70));
    expect(e2, [ev(CourseEventKind.partStarted, 70)]);
    expect(c.stage, Stage.part);
    expect(c.partIndex, 1);
    expect(c.remaining(s(70)), s(60));
    expect(c.skipRest(s(71)), isEmpty);
  });

  test('skipRest at a rest that already ended does not skip the next part', () {
    final c = course(3);
    c.advance(s(66));
    final events = c.skipRest(s(81));
    expect(c.stage, Stage.part);
    expect(c.partIndex, 1);
    expect(c.remaining(s(81)), s(59));
    expect(events.map((e) => e.kind), contains(CourseEventKind.partStarted));
  });

  test('finishPart on the last part finishes without a rest', () {
    final c = course(2)..advance(s(100));
    final events = c.finishPart(s(120));
    expect(events.last, ev(CourseEventKind.finished, 120));
    expect(c.stage, Stage.finished);
    expect(c.partsDone, 2);
    expect(c.finishPart(s(121)), isEmpty);
  });

  test('addMinute adds in a part and a rest, resets in extra time', () {
    var c = course(3)..advance(s(30));
    c.addMinute(s(30));
    expect(c.remaining(s(30)), s(95));

    c = course(3)..advance(s(5));
    c.addMinute(s(5));
    expect(c.remaining(s(5)), s(120));

    c = course(3)..advance(s(65));
    c.addMinute(s(65));
    expect(c.remaining(s(65)), s(75));

    c = course(3, when: WhenTimeEnds.wait)..advance(s(95));
    c.addMinute(s(95));
    expect(c.remaining(s(95)), s(60));
  });

  test('addMinute does nothing in ready, finished or paused', () {
    var c = course(3);
    c.addMinute(s(1));
    expect(c.remaining(s(1)), s(4));

    c = course(3)..advance(s(20));
    c.pause(s(20));
    c.addMinute(s(21));
    expect(c.remaining(s(21)), s(45));

    c = course(1)..advance(s(1000));
    c.addMinute(s(1000));
    expect(c.remaining(s(1000)), Duration.zero);
  });

  test('countdown and insisted come again after addMinute', () {
    final c = course(2, when: WhenTimeEnds.wait);
    c.advance(s(63));
    c.addMinute(s(63));
    // New end at 125.
    final events = c.advance(s(160));
    expect(
      events.where((e) => e.kind == CourseEventKind.countdown).map((e) => e.at),
      [s(122), s(123), s(124)],
    );
    expect(
      events.where((e) => e.kind == CourseEventKind.insisted).map((e) => e.at),
      [s(155)],
    );
    // In extra time, a minute again: countdown for the new end.
    c.addMinute(s(160));
    final more = c.advance(s(260));
    expect(
      more.where((e) => e.kind == CourseEventKind.countdown).map((e) => e.at),
      [s(217), s(218), s(219)],
    );
    expect(
      more.where((e) => e.kind == CourseEventKind.insisted).map((e) => e.at),
      [s(250)],
    );
  });

  test('pause stops everything; resume goes on where it was', () {
    final c = course(3)..advance(s(35));
    c.pause(s(35));
    c.pause(s(50));
    expect(c.isPaused, isTrue);
    expect(c.remaining(s(90)), s(30));
    expect(c.advance(s(99)), isEmpty);
    c.resume(s(100));
    expect(c.isPaused, isFalse);
    expect(c.remaining(s(100)), s(30));
    expect(c.timeSpent(s(100)), s(30));
    c.resume(s(101));
    expect(c.remaining(s(101)), s(29));
    final events = c.advance(s(130));
    expect(events.last, ev(CourseEventKind.restStarted, 130));
  });

  test('finishPart, skipRest and addMinute do nothing while paused', () {
    final c = course(3)..advance(s(30));
    c.pause(s(30));
    expect(c.finishPart(s(31)), isEmpty);
    expect(c.stage, Stage.part);
    c.addMinute(s(31));
    expect(c.remaining(s(31)), s(35));
  });

  test('events passed while pausing are given with the next call', () {
    final c = course(3);
    c.pause(s(66)); // the part ended at 65 and the rest started
    final events = c.advance(s(70));
    expect(events.map((e) => e.at).first, s(2));
    expect(events.last, ev(CourseEventKind.restStarted, 65));
    expect(c.advance(s(71)), isEmpty);
  });

  test('time away counts parts only, not rests or pauses', () {
    final c = course(3)..advance(s(5));
    c.setAway(true, s(35));
    c.advance(s(85));
    expect(c.timeAway(s(85)), s(35));
  });

  test('setAway works paused and is remembered', () {
    final c = course(3)..advance(s(35));
    c.pause(s(35));
    c.setAway(true, s(40));
    c.resume(s(50));
    expect(c.timeAway(s(60)), s(10));
  });

  group('a lock', () {
    Duration ms(int milliseconds) => Duration(milliseconds: milliseconds);

    /// Away in a part of 60 seconds that starts at 5, with the changes of
    /// [steps], each with its milliseconds.
    Duration away(List<(int, {bool out, bool locked})> steps, {int at = 60}) {
      final c = course(1)..advance(s(5));
      for (final (time, :out, :locked) in steps) {
        c.setAway(out, ms(time), locked: locked);
      }
      return c.timeAway(s(at));
    }

    test('is not away, whatever comes first', () {
      // Locking: hidden first, or locked first.
      expect(
        away([
          (10000, out: true, locked: false),
          (11999, out: true, locked: true),
        ]),
        Duration.zero,
      );
      expect(
        away([
          (10000, out: false, locked: true),
          (10500, out: true, locked: true),
        ]),
        Duration.zero,
      );
      // Unlocking: unlocked first, or visible first.
      const locked = (10000, out: true, locked: true);
      expect(
        away([
          locked,
          (20000, out: true, locked: false),
          (21999, out: false, locked: false),
        ]),
        Duration.zero,
      );
      expect(
        away([
          locked,
          (20000, out: false, locked: true),
          (20500, out: false, locked: false),
        ]),
        Duration.zero,
      );
    });

    test('several times in a row adds nothing', () {
      expect(
        away([
          for (var i = 10000; i < 50000; i += 8000) ...[
            (i, out: true, locked: false),
            (i + 1500, out: true, locked: true),
            (i + 3000, out: true, locked: false),
            (i + 4500, out: true, locked: true),
            (i + 6000, out: true, locked: false),
            (i + 7500, out: false, locked: false),
          ],
        ]),
        Duration.zero,
      );
    });

    test('ends an absence, which counts whole from 2 seconds', () {
      expect(
        away([
          (10000, out: true, locked: false),
          (12000, out: true, locked: true),
          (30000, out: true, locked: false),
          (33000, out: false, locked: false),
        ]),
        s(5),
      );
      // After unlocking it went to another app, and is still there.
      const unlocked = [
        (10000, out: true, locked: true),
        (20000, out: true, locked: false),
      ];
      expect(away(unlocked, at: 21), Duration.zero);
      expect(away(unlocked, at: 22), s(2));
      expect(away(unlocked), s(40));
    });

    test('is what makes a short absence not count', () {
      expect(
        away([
          (10000, out: true, locked: false),
          (11000, out: false, locked: false),
        ]),
        s(1),
      );
    });

    test('an absence is measured whole, also over a rest', () {
      // The first part ends at 65 and its rest at 80.
      final c = course(2)..advance(s(5));
      c
        ..setAway(true, s(64))
        ..setAway(true, s(67), locked: true);
      expect(c.timeAway(s(70)), s(1));
      c
        ..setAway(true, s(79), locked: false)
        ..setAway(false, ms(80500));
      expect(c.timeAway(s(90)), s(1));
    });

    test('after the end it changes nothing', () {
      final c = course(1)..advance(s(5));
      c
        ..setAway(true, s(60), locked: true)
        ..setAway(true, ms(64500));
      expect(c.timeAway(s(65)), Duration.zero);
      expect(c.timeAway(s(300)), Duration.zero);
      c.setAway(true, s(301), locked: true);
      expect(c.timeAway(s(302)), Duration.zero);
    });
  });

  test('a rest of 0 goes straight to the next part', () {
    final c = course(3, rest: 0);
    final events = c.advance(s(70));
    expect(
      events.map((e) => e.kind),
      isNot(contains(CourseEventKind.restStarted)),
    );
    expect(
      events
          .where((e) => e.kind == CourseEventKind.partStarted)
          .map((e) => e.at),
      [s(5), s(65)],
    );
    expect(c.partIndex, 1);
  });

  test('next is the part after the shown one', () {
    final c = course(3);
    expect(c.next!.part.name, 'p1');
    c.advance(s(65));
    expect(c.part.part.name, 'p0');
    expect(c.next!.part.name, 'p1');
  });

  group('reading past a stage end without advance', () {
    Course early() {
      final c = course(2);
      c.advance(s(1));
      c.setAway(true, s(1));
      c.advance(s(6));
      return c;
    }

    test('remaining and timeAway match what advance gives', () {
      final c = early();
      expect(c.remaining(s(70)), s(10));
      expect(c.stage, Stage.rest);
      final d = early()..advance(s(70));
      expect(d.timeAway(s(70)), s(60));
      expect(early().timeAway(s(70)), s(60));
    });

    test('timeSpent and timeAway stop at the finish', () {
      expect(early().timeSpent(s(300)), s(135));
      expect(early().timeAway(s(300)), s(120));
    });

    test('events passed by a read are given once by the next advance', () {
      final c = early();
      c.remaining(s(70));
      final events = c.advance(s(70));
      expect(events.last, ev(CourseEventKind.restStarted, 65));
      expect(c.advance(s(71)), isEmpty);
    });
  });
}

final results = <Duration, Object?>{};
