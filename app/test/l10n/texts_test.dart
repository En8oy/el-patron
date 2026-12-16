import 'dart:convert';
import 'dart:io';

import 'package:el_patron/domain/language.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../components/harness.dart';

Map<String, Object?> _arb(String language) =>
    jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync())
        as Map<String, Object?>;

/// The messages of an ARB file by key, without what describes them.
Map<String, String> _messages(Map<String, Object?> arb) => {
  for (final MapEntry(:key, :value) in arb.entries)
    if (!key.startsWith('@')) key: value! as String,
};

/// The names of the placeholders in [message], also those inside the cases of a
/// plural or select. The text of a case is in braces too, but is no
/// placeholder.
Set<String> _placeholders(String message) {
  final names = <String>{};
  var at = 0;

  /// Reads up to one of the [ends], and goes past it.
  String readTo(String ends) {
    final start = at;
    while (!ends.contains(message[at])) {
      at++;
    }
    return message.substring(start, at++).trim();
  }

  /// Reads up to the brace that closes this text, or the end of the message.
  void readText() {
    while (at < message.length) {
      final char = message[at++];
      if (char == '}') return;
      if (char != '{') continue;
      names.add(readTo(',}'));
      if (message[at - 1] == '}') continue;
      if (!{'plural', 'select', 'selectordinal'}.contains(readTo(',}'))) {
        // A date or a number: what follows is its format.
        if (message[at - 1] == ',') readTo('}');
        continue;
      }
      // Each case is a word and its text in braces.
      while (readTo('{}').isNotEmpty) {
        readText();
      }
    }
  }

  readText();
  return names;
}

void main() {
  final english = _arb('en');
  final messages = {
    for (final language in AppLanguage.values)
      language: _messages(_arb(language.code)),
  };
  final inEnglish = messages.remove(AppLanguage.english)!;

  test('every language has the same texts', () {
    for (final MapEntry(key: language, value: texts) in messages.entries) {
      expect(
        texts.keys,
        unorderedEquals(inEnglish.keys),
        reason: language.name,
      );
    }
  });

  test('each text uses the same placeholders in every language', () {
    for (final MapEntry(:key, value: text) in inEnglish.entries) {
      final about = english['@$key'] as Map<String, Object?>?;
      final declared = about?['placeholders'] as Map<String, Object?>?;
      final used = _placeholders(text);
      expect(used, {...?declared?.keys}, reason: '$key and what describes it');
      for (final MapEntry(key: language, value: texts) in messages.entries) {
        expect(
          _placeholders(texts[key]!),
          used,
          reason: '$key in ${language.name} and in English',
        );
      }
    }
  });

  test('every language of the app has its texts, and no other does', () {
    expect(
      AppTexts.supportedLocales.map((locale) => '$locale'),
      unorderedEquals(AppLanguage.values.map((language) => language.code)),
    );
  });

  for (final (items, text, spanish) in const [
    (['Agua'], 'Agua', 'Agua'),
    (['Agua', 'Hielo'], 'Agua and Hielo', 'Agua y Hielo'),
    (['Trabajo', 'Inglés'], 'Trabajo and Inglés', 'Trabajo e Inglés'),
    (['Inglés', 'Trabajo'], 'Inglés and Trabajo', 'Inglés y Trabajo'),
    (['A', 'B', 'Íntimo'], 'A, B and Íntimo', 'A, B e Íntimo'),
    (['Agua', 'hilo'], 'Agua and hilo', 'Agua e hilo'),
    (['Yoga', 'Hípica'], 'Yoga and Hípica', 'Yoga e Hípica'),
    (['Agua', 'Hiato'], 'Agua and Hiato', 'Agua y Hiato'),
    (['Agua', 'hioides'], 'Agua and hioides', 'Agua y hioides'),
    (['Agua', 'Historia'], 'Agua and Historia', 'Agua e Historia'),
    (['Agua', 'Yoga'], 'Agua and Yoga', 'Agua y Yoga'),
  ]) {
    test('a list reads "$text", and in Spanish "$spanish"', () {
      expect(listed(items, textsIn('en')), text);
      expect(listed(items, textsIn('es')), spanish);
    });
  }
}
