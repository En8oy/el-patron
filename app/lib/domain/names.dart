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
const _afterN = 'n\uffff';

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
final _accents = RegExp('[\u0300-\u036f]');

final _notInWords = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// The words of [text], with small letters and no accents. There, ñ is an n:
/// many people leave it out when they search.
Iterable<String> _words(String text) =>
    _sortKey(text)
        .replaceAll(_afterN, 'n')
        .split(_notInWords)
        .where((word) => word.isNotEmpty);

/// Whether each word of [query] starts a word of [texts]. Capitals, accents and
/// the order of the words do not count. A [query] without words matches all.
bool matchesSearch(String query, Iterable<String> texts) {
  final words = texts.expand(_words).toList();
  return _words(query).every((part) => words.any((w) => w.startsWith(part)));
}

String _sortKey(String name) => name
    .toLowerCase()
    .replaceAll('n\u0303', 'ñ')
    .replaceAll(_accents, '')
    .split('')
    .map((letter) => _plain[letter] ?? letter)
    .join();
