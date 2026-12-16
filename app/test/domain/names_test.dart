import 'package:el_patron/domain/names.dart';
import 'package:flutter_test/flutter_test.dart';

const namesInOrder = [
  'Ángeles',
  'baño',
  'Ética',
  'Nube',
  'Ñoquis',
  'Oro',
  'Work',
  'Zumba',
];
const shuffledNames = [
  'Zumba',
  'Ñoquis',
  'Ángeles',
  'Work',
  'baño',
  'Oro',
  'Ética',
  'Nube',
];

/// The [names] in order. The id of each one is its place in the list.
List<String> _sorted(List<String> names) => [
  for (final (_, name) in sortedByName(
    names.indexed,
    name: (item) => item.$2,
    id: (item) => '${item.$1}',
  ))
    name,
];

void main() {
  for (final (what, change) in <(String, String Function(String))>[
    ('as written', (name) => name),
    ('in capitals', (name) => name.toUpperCase()),
    ('in small letters', (name) => name.toLowerCase()),
  ]) {
    test('names $what are in alphabetical order', () {
      expect(_sorted([for (final name in shuffledNames) change(name)]), [
        for (final name in namesInOrder) change(name),
      ]);
    });
  }

  for (final (what, names) in const [
    ('accents do not count', ['Leer a', 'Léer b', 'leer c', 'LÉER d']),
    ('ü is a u', ['pinguino a', 'pingüino b', 'PINGÜINO c']),
    ('ñ goes after every n', ['Cantar', 'Canz', 'Caña', 'Cao']),
    ('ñ is one letter', ['ano z', 'año a', 'año b']),
    (
      'accents can be characters of their own',
      ['Ética a', 'Ética b', 'Nz', 'Ñoquis', 'Oro'],
    ),
    ('other languages have accents too', ['Ça a', 'ca b', 'Über a', 'uber b']),
    ('a shorter name goes first', ['', 'Gym', 'Gym 2', 'Gymnastics']),
  ]) {
    test(what, () {
      expect(_sorted(names.reversed.toList()), names);
    });
  }

  test('names that are equal but for accents and case keep one order', () {
    const items = [('3', 'Té'), ('1', 'te'), ('2', 'TE')];
    for (final order in [items, items.reversed]) {
      expect(
        sortedByName(order, name: (item) => item.$2, id: (item) => item.$1),
        const [('1', 'te'), ('2', 'TE'), ('3', 'Té')],
      );
    }
  });

  group('a search', () {
    void finds(String query, List<String> texts) => expect(
      matchesSearch(query, texts),
      isTrue,
      reason: '"$query" in $texts',
    );
    void misses(String query, List<String> texts) => expect(
      matchesSearch(query, texts),
      isFalse,
      reason: '"$query" in $texts',
    );

    test('without words finds everything', () {
      finds('', ['Read']);
      finds('  ', ['Read']);
      finds('¿?', ['Read']);
    });

    test('finds the start of any word, in capitals or not', () {
      finds('wal', ['Go for a walk']);
      finds('WALK', ['Go for a walk']);
      finds('10 push', ['10 push-ups']);
      finds('ups', ['10 push-ups']);
      misses('alk', ['Go for a walk']);
    });

    test('does not mind accents, nor ñ written as n', () {
      finds('dia', ['Día de pierna']);
      finds('DÍA', ['Dia de pierna']);
      finds('bano', ['Lavar el baño']);
      finds('baño', ['Lavar el baño']);
      finds('ban\u0303o', ['Lavar el baño']);
    });

    test('needs every word, in any order and in any of the texts', () {
      finds('walk go', ['Go for a walk']);
      finds('home bed', ['Make the bed', 'Home']);
      misses('home walk', ['Make the bed', 'Home']);
    });
  });
}
