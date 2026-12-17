import 'package:el_patron/domain/supervision.dart';
import 'package:flutter_test/flutter_test.dart';

Part named(String name, {int? reps, int? seconds, int? rest}) =>
    Part(name: name, reps: reps, seconds: seconds, restSeconds: rest);

List<int> secondsOf(Supervision s) =>
    timedParts(s).map((p) => p.seconds).toList();

List<int> restsOf(Supervision s) =>
    timedParts(s).map((p) => p.restAfter).toList();

void main() {
  group('value equality', () {
    test('equal contents are equal', () {
      Supervision make() => Supervision(
        parts: [named('A', reps: 3)],
        totalSeconds: 60,
        restSeconds: 5,
      );
      expect(make(), make());
      expect(make().hashCode, make().hashCode);
      expect(make(), isNot(Supervision(parts: [named('A', reps: 4)])));
      expect(named('A'), named('A'));
      expect(named('A'), isNot(named('B')));
      expect(
        TimedPart(named('A'), seconds: 5, restAfter: 0),
        TimedPart(named('A'), seconds: 5, restAfter: 0),
      );
    });
  });

  group('sharing out the time', () {
    test('English', () {
      final s = Supervision(
        parts: [named('A'), named('B'), named('C')],
        totalSeconds: 1800,
        restSeconds: 180,
      );
      expect(secondsOf(s), [480, 480, 480]);
      expect(restsOf(s), [180, 180, 0]);
    });

    test('Ladder', () {
      final s = Supervision(
        parts: [
          for (final r in [3, 4, 5, 6, 7]) named('$r', reps: r),
        ],
        totalSeconds: 360,
        restSeconds: 15,
      );
      expect(secondsOf(s), [36, 48, 60, 72, 84]);
    });

    test('Legs', () {
      final s = Supervision(
        parts: [for (final n in 'abc'.split('')) named(n, seconds: 60)],
        restSeconds: 120,
      );
      expect(totalSecondsOf(s), 420);
    });

    test('the seconds left over go to the first parts', () {
      final s = Supervision(
        parts: [named('A'), named('B'), named('C')],
        totalSeconds: 100,
      );
      expect(secondsOf(s), [34, 33, 33]);
    });

    test('a mix', () {
      final s = Supervision(
        parts: [named('A', seconds: 60), named('B'), named('C')],
        totalSeconds: 300,
      );
      expect(secondsOf(s), [60, 120, 120]);
    });

    test('shares equally when one has no reps', () {
      final s = Supervision(
        parts: [named('Squats', reps: 10), named('Plank')],
        totalSeconds: 120,
      );
      expect(secondsOf(s), [60, 60]);
    });

    test('own rest wins, also 0', () {
      final s = Supervision(
        parts: [
          named('A', seconds: 10, rest: 0),
          named('B', seconds: 10),
          named('C', seconds: 10),
        ],
        restSeconds: 30,
      );
      expect(restsOf(s), [0, 30, 0]);
    });

    test('ignores the total when every part has its time', () {
      final s = Supervision(
        parts: [named('A', seconds: 10), named('B', seconds: 10)],
        totalSeconds: 999,
      );
      expect(totalSecondsOf(s), 20);
    });

    test('the sum is always the total', () {
      for (var total = 200; total <= 400; total++) {
        for (var count = 1; count <= 7; count++) {
          final s = Supervision(
            parts: [for (var i = 1; i <= count; i++) named('$i', reps: i)],
            totalSeconds: total,
            restSeconds: 7,
          );
          expect(totalSecondsOf(s), total, reason: '$total in $count');
        }
      }
    });

    test('throws when there are problems', () {
      const empty = Supervision(parts: []);
      expect(() => timedParts(empty), throwsStateError);
      expect(() => totalSecondsOf(empty), throwsStateError);
    });
  });

  group('the times known so far', () {
    test('are there in spite of other problems', () {
      final s = Supervision(
        parts: [named('A', seconds: 60), named('B'), const Part()],
        totalSeconds: 300,
        restSeconds: 15,
      );
      expect(problemsOf(s), isNotEmpty);
      expect(knownSeconds(s), [60, 105, 105]);
      expect(knownTotal(s), 300);
    });

    test('a part without any has none, and then there is no total', () {
      final s = Supervision(parts: [named('A', seconds: 60), named('B')]);
      expect(knownSeconds(s), [60, null]);
      expect(knownTotal(s), isNull);
    });

    test('a share under 5 seconds is known', () {
      final s = Supervision(parts: [named('A'), named('B')], totalSeconds: 7);
      expect(knownSeconds(s), [4, 3]);
      expect(knownTotal(s), 7);
    });

    test('zero or less is no time', () {
      for (final total in [0, 10, 30]) {
        final s = Supervision(
          parts: [named('A'), named('B')],
          totalSeconds: total,
          restSeconds: 30,
        );
        expect(knownSeconds(s), [null, null], reason: '$total');
        expect(knownTotal(s), isNull, reason: '$total');
      }
    });

    test('no parts have no total', () {
      const s = Supervision(parts: [], totalSeconds: 60);
      expect(knownSeconds(s), isEmpty);
      expect(knownTotal(s), isNull);
    });
  });

  group('problems', () {
    List<FoundProblem> of(Supervision s) => problemsOf(s);

    test('a good task has none', () {
      expect(of(Supervision(parts: [named('A', seconds: 60)])), isEmpty);
    });

    test('no parts', () {
      expect(of(const Supervision(parts: [])), [
        (problem: SupervisionProblem.noParts, part: null),
      ]);
    });

    test('too many parts', () {
      final s = Supervision(
        parts: [for (var i = 0; i < 51; i++) named('$i', seconds: 5)],
      );
      expect(
        of(s),
        contains((problem: SupervisionProblem.tooManyParts, part: null)),
      );
    });

    test('a blank name', () {
      final s = Supervision(
        parts: [const Part(seconds: 60), named('  ', seconds: 60)],
      );
      expect(of(s), [
        (problem: SupervisionProblem.namelessPart, part: 0),
        (problem: SupervisionProblem.namelessPart, part: 1),
      ]);
    });

    test('repetitions are enough without a name', () {
      expect(
        of(const Supervision(parts: [Part(reps: 3)], totalSeconds: 60)),
        isEmpty,
      );
    });

    test('no total and no time', () {
      final s = Supervision(parts: [named('A', seconds: 60), named('B')]);
      expect(of(s), [(problem: SupervisionProblem.missingTime, part: 1)]);
    });

    test('own time out of range', () {
      expect(of(Supervision(parts: [named('A', seconds: 4)])), [
        (problem: SupervisionProblem.tooShort, part: 0),
      ]);
      expect(of(Supervision(parts: [named('A', seconds: 14401)])), [
        (problem: SupervisionProblem.tooLong, part: 0),
      ]);
    });

    test('bad rest', () {
      for (final rest in [-1, 14401]) {
        final s = Supervision(
          parts: [named('A', seconds: 60)],
          restSeconds: rest,
        );
        expect(of(s), [(problem: SupervisionProblem.badRest, part: null)]);
        final own = Supervision(parts: [named('A', seconds: 60, rest: rest)]);
        expect(of(own), [(problem: SupervisionProblem.badRest, part: 0)]);
      }
    });

    test('bad reps', () {
      for (final reps in [0, 10001]) {
        final s = Supervision(parts: [named('A', seconds: 60, reps: reps)]);
        expect(of(s), [(problem: SupervisionProblem.badReps, part: 0)]);
      }
    });

    test('a total too small for the parts', () {
      final s = Supervision(
        parts: [named('A'), named('B'), named('C')],
        totalSeconds: 20,
        restSeconds: 15,
      );
      expect(
        of(s).map((p) => p.problem),
        contains(SupervisionProblem.tooShort),
      );
    });

    test('too long in total', () {
      final s = Supervision(
        parts: [for (var i = 0; i < 4; i++) named('$i', seconds: 14400)],
      );
      expect(of(s), [(problem: SupervisionProblem.totalTooLong, part: null)]);
    });
  });
}
