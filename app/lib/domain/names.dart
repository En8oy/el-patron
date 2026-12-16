/// The [items] in the alphabetical order of their [name]. Capitals and accents
/// do not count, except that ñ is a letter after n. Items whose names are equal
/// that way are in the order of their [id].
List<T> sortedByName<T>(
  Iterable<T> items, {
  required String Function(T item) name,
  required String Function(T item) id,
}) {
  final keyed = [for (final item in items) (_sortKey(name(item)), item)]
    ..sort((a, b) {
      final byName = a.$1.compareTo(b.$1);
      return byName != 0 ? byName : id(a.$2).compareTo(id(b.$2));
    });
  return [for (final (_, item) in keyed) item];
}

/// What ñ becomes: after any other text that starts with n, and before o.
const _afterN = 'n￿';

/// The small letters that sort as others.
final _plain = {
  for (final MapEntry(key: plain, value: letters) in const {
    'a': 'áàâäãåāăą',
    'c': 'çćĉċč',
    'd': 'ďđ',
    'e': 'éèêëēĕėęě',
    'g': 'ĝğġģ',
    'h': 'ĥħ',
    'i': 'íìîïĩīĭįı',
    'j': 'ĵ',
    'k': 'ķ',
    'l': 'ĺļľŀł',
    'n': 'ńņňŉ',
    'o': 'óòôöõøōŏő',
    'r': 'ŕŗř',
    's': 'śŝşšș',
    't': 'ţťŧț',
    'u': 'úùûüũūŭůűų',
    'w': 'ŵ',
    'y': 'ýÿŷ',
    'z': 'źżž',
    'ae': 'æ',
    'oe': 'œ',
    'ss': 'ß',
    _afterN: 'ñ',
  }.entries)
    for (final letter in letters.split('')) letter: plain,
};

/// Accents that are characters of their own, after their letter.
final _accents = RegExp('[̀-ͯ]');

String _sortKey(String name) => name
    .toLowerCase()
    .replaceAll('ñ', 'ñ')
    .replaceAll(_accents, '')
    .split('')
    .map((letter) => _plain[letter] ?? letter)
    .join();
