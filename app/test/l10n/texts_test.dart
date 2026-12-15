import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _arb(String language) =>
    jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync())
        as Map<String, Object?>;

/// The messages of an ARB file by key, without what describes them.
Map<String, String> _messages(Map<String, Object?> arb) => {
  for (final MapEntry(:key, :value) in arb.entries)
    if (!key.startsWith('@')) key: value! as String,
};

void main() {
  final english = _arb('en');
  final messages = {
    for (final language in ['en', 'es']) language: _messages(_arb(language)),
  };

  test('both languages have the same texts', () {
    expect(messages['es']!.keys, unorderedEquals(messages['en']!.keys));
  });

  test('each text uses the same placeholders in both languages', () {
    for (final key in messages['en']!.keys) {
      final about = english['@$key'] as Map<String, Object?>?;
      final placeholders = about?['placeholders'] as Map<String, Object?>?;
      for (final MapEntry(key: language, value: texts) in messages.entries) {
        for (final name in placeholders?.keys ?? const <String>[]) {
          // "{name}", or "{name, plural, ...}".
          expect(
            texts[key],
            contains(RegExp('\\{\\s*$name\\s*[,}]')),
            reason: '$key in $language',
          );
        }
      }
    }
  });
}
