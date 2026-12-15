import 'package:flutter/widgets.dart';

import '../domain/language.dart';
import 'app_texts.dart';

export 'app_texts.dart';

extension TextsOfContext on BuildContext {
  /// The texts in the language of the app.
  AppTexts get texts => AppTexts.of(this);

  /// The language on screen, which is not always the one chosen: with none
  /// chosen, the app follows the system.
  AppLanguage get language => AppLanguage.values.singleWhere(
    (language) => language.code == texts.localeName,
  );
}

/// What starts with the sound of the Spanish i, before which "y" becomes "e".
/// In "hielo" and the like, hi sounds like a y.
final _startsWithI = RegExp('^(i|í|h[ií](?![aeoáéó]))', caseSensitive: false);

/// "a", "a and b" or "a, b and c".
String listed(List<Object> items, AppTexts t) {
  final last = '${items.last}';
  if (items.length == 1) return last;
  final others = items.take(items.length - 1).join(', ');
  return _startsWithI.hasMatch(last)
      ? t.listWithAndBeforeI(others, last)
      : t.listWithAnd(others, last);
}

extension Capitalized on String {
  String get capitalized =>
      isEmpty ? this : this[0].toUpperCase() + substring(1);
}
