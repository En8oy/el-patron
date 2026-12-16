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
}
