import 'package:el_patron/components/playing_text.dart';
import 'package:el_patron/domain/playing.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const vacation = Routine(id: 'trip', name: 'Vacation', entries: []);
const work = Routine(id: 'week', name: 'Work week', entries: []);

/// What a name may hold without being taken for a part of the sentence.
const awkward = Routine(id: 'odd', name: "{Plan} \$a 'b'", entries: []);

void main() {
  final en = textsIn('en');
  final es = textsIn('es');
  final now = DateTime(2026, 12, 15, 11, 5);
  final friday = DateTime(2026, 12, 18);

  test('a day has its year only when it is another one', () {
    final day = DateTime(2026, 12, 15);
    final before = DateTime(2025, 12, 31);
    expect(dayText(day, now: now, t: en), 'Tuesday, December 15');
    expect(dayText(day, now: now, t: es), 'martes, 15 de diciembre');
    expect(dayText(day, now: before, t: en), 'Tuesday, December 15, 2026');
    expect(dayText(day, now: before, t: es), 'martes, 15 de diciembre de 2026');
  });

  for (final (what, playing, english, spanish) in [
    (
      'without an end',
      const Playing(routine: vacation),
      (
        status: 'Vacation is playing',
        afterwards: null,
        duration: 'Until you change it.',
      ),
      (
        status: 'Vacation está activa',
        afterwards: null,
        duration: 'Hasta que la cambies.',
      ),
    ),
    (
      'until a day, and nothing after it',
      Playing(routine: vacation, until: friday),
      (
        status: 'Vacation is playing until Friday, December 18',
        afterwards: 'Then no routine plays.',
        duration: 'Until Friday, December 18. Then no routine plays.',
      ),
      (
        status: 'Vacation está activa hasta el viernes, 18 de diciembre',
        afterwards: 'Después ninguna rutina queda activa.',
        duration:
            'Hasta el viernes, 18 de diciembre. Después ninguna rutina queda '
            'activa.',
      ),
    ),
    (
      'until a day, and then the same one',
      Playing(routine: vacation, until: friday, next: vacation),
      (
        status: 'Vacation is playing until Friday, December 18',
        afterwards: 'Then it keeps playing.',
        duration: 'Until Friday, December 18. Then it keeps playing.',
      ),
      (
        status: 'Vacation está activa hasta el viernes, 18 de diciembre',
        afterwards: 'Después sigue activa.',
        duration: 'Hasta el viernes, 18 de diciembre. Después sigue activa.',
      ),
    ),
    (
      'until a day, and then another one',
      Playing(routine: vacation, until: friday, next: work),
      (
        status: 'Vacation is playing until Friday, December 18',
        afterwards: 'Then Work week returns.',
        duration: 'Until Friday, December 18. Then Work week returns.',
      ),
      (
        status: 'Vacation está activa hasta el viernes, 18 de diciembre',
        afterwards: 'Después vuelve Work week.',
        duration:
            'Hasta el viernes, 18 de diciembre. Después vuelve Work week.',
      ),
    ),
  ]) {
    for (final (t, texts) in [(en, english), (es, spanish)]) {
      test('a routine that plays $what, in ${t.localeName}', () {
        expect(playing.status(now, t), texts.status);
        expect(playing.afterwards(t), texts.afterwards);
        expect(playing.duration(now, t), texts.duration);
      });
    }
  }

  test('deleting the routine that plays says what follows', () {
    expect(
      deletingPlayingText(vacation, null, now: now, t: en),
      'Vacation is playing. Without it, no routine plays.',
    );
    expect(
      deletingPlayingText(vacation, null, now: now, t: es),
      'Vacation está activa. Sin ella, ninguna rutina queda activa.',
    );
    final next = (routine: work, after: friday);
    expect(
      deletingPlayingText(vacation, next, now: now, t: en),
      'Vacation is playing. Without it, no routine plays until the end of '
      'Friday, December 18. Then Work week returns.',
    );
    expect(
      deletingPlayingText(vacation, next, now: now, t: es),
      'Vacation está activa. Sin ella, ninguna rutina queda activa hasta que '
      'termine el viernes, 18 de diciembre. Después vuelve Work week.',
    );
  });

  test('a name appears as it is written', () {
    final name = awkward.name;
    final playing = Playing(routine: awkward, until: friday, next: work);
    expect(playing.status(now, en), startsWith('$name is playing until '));
    expect(playing.status(now, es), startsWith('$name está activa hasta el '));
    for (final next in [null, (routine: awkward, after: friday)]) {
      expect(
        deletingPlayingText(awkward, next, now: now, t: en),
        allOf(
          startsWith('$name is playing. '),
          next == null ? anything : endsWith('Then $name returns.'),
        ),
      );
      expect(
        deletingPlayingText(awkward, next, now: now, t: es),
        allOf(
          startsWith('$name está activa. '),
          next == null ? anything : endsWith('Después vuelve $name.'),
        ),
      );
    }
  });
}
