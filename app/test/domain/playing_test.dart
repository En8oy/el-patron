import 'package:el_patron/domain/activation.dart';
import 'package:el_patron/domain/playing.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:flutter_test/flutter_test.dart';

const week = Routine(id: 'week', name: 'Work week', entries: []);
const trip = Routine(id: 'trip', name: 'Vacation', entries: []);

Activation play(String? routine, DateTime from, [DateTime? until]) =>
    Activation(
      id: '$routine $from',
      routineId: routine,
      startedAt: from,
      until: until,
    );

void main() {
  final now = DateTime(2026, 12, 15, 11, 5);
  final friday = DateTime(2026, 12, 18);

  Playing? at(DateTime moment, List<Activation> history) =>
      playingAt(history, const [trip, week], moment);

  test('nothing plays without history, after a pause or once deleted', () {
    expect(at(now, []), isNull);
    expect(
      at(now, [
        play('week', DateTime(2026, 12, 1)),
        play(null, DateTime(2026, 12, 2)),
      ]),
      isNull,
    );
    expect(at(now, [play('gone', DateTime(2026, 12, 1))]), isNull);
  });

  test('a routine without an end has nothing after it', () {
    final playing = at(now, [play('week', DateTime(2026, 12, 1))])!;
    expect(playing.routine, week);
    expect(playing.until, isNull);
    expect(playing.next, isNull);
  });

  test('a routine that ends says what returns, and then it returns', () {
    final history = [
      play('week', DateTime(2026, 12, 1)),
      play('trip', DateTime(2026, 12, 14), friday),
    ];
    final playing = at(now, history)!;
    expect(playing.routine, trip);
    expect(playing.until, friday);
    expect(playing.next, week);
    expect(at(DateTime(2026, 12, 18, 23, 59), history)!.routine, trip);
    expect(at(DateTime(2026, 12, 19), history)!.routine, week);
  });

  test('nothing returns after a pause, or when the earlier one ends first', () {
    for (final earlier in [
      [play('week', DateTime(2026, 12, 1)), play(null, DateTime(2026, 12, 2))],
      [play('week', DateTime(2026, 12, 1), DateTime(2026, 12, 16))],
    ]) {
      final playing = at(now, [
        ...earlier,
        play('trip', DateTime(2026, 12, 14), friday),
      ])!;
      expect(playing.until, friday);
      expect(playing.next, isNull);
    }
  });
}
