import 'package:el_patron/domain/activation.dart';
import 'package:flutter_test/flutter_test.dart';

Activation play(String id, String? routine, DateTime from, [DateTime? until]) =>
    Activation(id: id, routineId: routine, startedAt: from, until: until);

void main() {
  test('no history means none active', () {
    expect(activeAt([], DateTime(2026, 12, 15)), isNull);
  });

  test('the last one played is active', () {
    final history = [
      play('1', 'programmer', DateTime(2026, 12, 1)),
      play('2', 'gym', DateTime(2026, 12, 10)),
    ];
    expect(activeAt(history, DateTime(2026, 12, 15))!.routineId, 'gym');
  });

  test('the order of the list does not matter', () {
    final history = [
      play('2', 'gym', DateTime(2026, 12, 10)),
      play('1', 'programmer', DateTime(2026, 12, 1)),
    ];
    expect(activeAt(history, DateTime(2026, 12, 15))!.routineId, 'gym');
  });

  test('one that has not started yet is not active', () {
    final history = [
      play('1', 'programmer', DateTime(2026, 12, 1)),
      play('2', 'gym', DateTime(2026, 12, 20)),
    ];
    expect(activeAt(history, DateTime(2026, 12, 15))!.routineId, 'programmer');
    expect(activeAt([history[1]], DateTime(2026, 12, 15)), isNull);
  });

  test('a pause leaves none active', () {
    final history = [
      play('1', 'programmer', DateTime(2026, 12, 1)),
      play('2', null, DateTime(2026, 12, 10)),
    ];
    final active = activeAt(history, DateTime(2026, 12, 15));
    expect(active, isNotNull);
    expect(active!.routineId, isNull);
  });

  group('a temporary routine', () {
    final history = [
      play('1', 'programmer', DateTime(2026, 12, 1)),
      play('2', 'vacation', DateTime(2026, 12, 20), DateTime(2027, 1, 6)),
    ];

    test('is active through the end of its last day', () {
      expect(
        activeAt(history, DateTime(2027, 1, 6, 23, 59))!.routineId,
        'vacation',
      );
    });

    test('the previous one returns after the end date', () {
      expect(activeAt(history, DateTime(2027, 1, 7))!.routineId, 'programmer');
    });

    test('the time of day of until is ignored', () {
      final withTime = [
        history[0],
        play('2', 'vacation', DateTime(2026, 12, 20), DateTime(2027, 1, 6, 8)),
      ];
      expect(
        activeAt(withTime, DateTime(2027, 1, 6, 22))!.routineId,
        'vacation',
      );
    });

    test('playing another during it replaces it', () {
      final replaced = [...history, play('3', 'gym', DateTime(2026, 12, 25))];
      expect(activeAt(replaced, DateTime(2026, 12, 26))!.routineId, 'gym');
      expect(activeAt(replaced, DateTime(2027, 1, 7))!.routineId, 'gym');
    });
  });

  test('the end date lasts a full local day across a clock change', () {
    // Whatever the zone, the limit is the next calendar midnight.
    final history = [
      play('1', 'a', DateTime(2026, 1, 1)),
      play('2', 'b', DateTime(2026, 3, 1), DateTime(2026, 3, 29)),
    ];
    expect(activeAt(history, DateTime(2026, 3, 29, 23, 59))!.routineId, 'b');
    expect(activeAt(history, DateTime(2026, 3, 30))!.routineId, 'a');
  });

  test('activations with equal contents are equal', () {
    expect(
      play('1', 'a', DateTime(2026, 1, 1)),
      play('1', 'a', DateTime(2026, 1, 1)),
    );
  });
}
