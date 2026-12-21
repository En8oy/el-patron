import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What may be written in the code, with its reason.
const _exceptions = <String, String>{};

final _word = RegExp(r'\p{L}{2}', unicode: true);
final _directive = RegExp(r'(^|;)\s*(import|export|part)\b[^;(]*$');
final _key = RegExp(r'\b(ValueKey|PageStorageKey)(<\w+\??>)?\(\s*\(?$');

/// The string literals of [source] with a word in them, and their lines.
/// Interpolated code is not part of a literal, but the literals in it count.
List<(int, String)> _writtenTexts(String source) {
  final found = <(int, String)>[];
  // The code so far, without comments and with empty literals.
  final code = StringBuffer();
  var at = 0;

  bool next(String text) => source.startsWith(text, at);

  late void Function({bool untilBrace}) readCode;

  void readLiteral({required bool raw}) {
    final start = at;
    final before = '$code';
    final quote = source[at];
    final end = next(quote * 3) ? quote * 3 : quote;
    final text = StringBuffer();
    at += end.length;
    while (!next(end)) {
      if (!raw && next(r'\')) {
        // A new line or a tab separates words. Others stay, as written.
        final isSpace = 'nrtbfv'.contains(source[at + 1]);
        text.write(isSpace ? ' ' : source[at + 1]);
        at += 2;
      } else if (!raw && next(r'${')) {
        text.write(' ');
        at += 2;
        readCode(untilBrace: true);
      } else if (!raw && next(r'$')) {
        text.write(' ');
        at += RegExp(r'\$\w*').matchAsPrefix(source, at)!.end - at;
      } else {
        text.write(source[at++]);
      }
    }
    at += end.length;
    code.write("''");
    final skipped = _directive.hasMatch(before) || _key.hasMatch(before);
    if (!skipped && _word.hasMatch('$text')) {
      final line = '\n'.allMatches(source.substring(0, start)).length + 1;
      found.add((line, '$text'));
    }
  }

  readCode = ({untilBrace = false}) {
    var depth = 0;
    while (at < source.length) {
      if (next('//')) {
        final end = source.indexOf('\n', at);
        at = end < 0 ? source.length : end;
      } else if (next('/*')) {
        at = source.indexOf('*/', at) + 2;
      } else if (next("'") || next('"')) {
        readLiteral(raw: RegExp(r'\br$').hasMatch('$code'));
      } else {
        final char = source[at++];
        if (char == '{') depth++;
        if (char == '}' && depth-- == 0 && untilBrace) return;
        code.write(char);
      }
    }
  };

  readCode();
  return found;
}

void main() {
  test('no text is written in the components, the screens or the app', () {
    final files = [
      for (final folder in ['lib/components', 'lib/screens'])
        ...Directory(folder).listSync(recursive: true).whereType<File>(),
      File('lib/app.dart'),
    ].where((file) => file.path.endsWith('.dart'));
    expect(files.length, greaterThan(30));

    final used = <String>{};
    final written = <String>[];
    for (final file in files) {
      for (final (line, text) in _writtenTexts(file.readAsStringSync())) {
        _exceptions.containsKey(text)
            ? used.add(text)
            : written.add("${file.path}:$line: '$text'");
      }
    }
    expect(written, isEmpty, reason: written.join('\n'));
    expect(used, _exceptions.keys.toSet(), reason: 'exceptions to take out');
    // The name of the app is in lib/config.dart.
  });

  for (final (code, texts) in const [
    ("Text('Hello')", ['Hello']),
    ('Semantics(label: "Open")', ['Open']),
    (r"Text('Open ${x}')", ['Open  ']),
    (r"Text('$count tasks')", ['  tasks']),
    (r"Text('${yes ? 'On' : 'Off'}')", ['On', 'Off']),
    (r"Text('${[for (final x in xs) {x}]} days')", ['  days']),
    (r"Text('It\'s\non')", ["It's on"]),
    ("Text('''Hi 'you' ''')", ["Hi 'you' "]),
    (r"Text(r'a $b \ it')", [r'a $b \ it']),
    ("Text('Sí') // 'comment'", ['Sí']),
    ("/* 'one' */ f(/* 'two' */);\n/// 'three'\n", <String>[]),
    ("import 'a/bc.dart';\nexport 'd.dart' show E;\nf('gh');", ['gh']),
    ("f(const ValueKey('sections'), 'Sections');", ['Sections']),
    ("PageStorageKey<String>('library')", <String>[]),
    (r"f('$a. $b', ', ', '\n', 'x');", <String>[]),
  ]) {
    test('in $code it finds $texts', () {
      expect([for (final (_, text) in _writtenTexts(code)) text], texts);
    });
  }

  test('it tells the line', () {
    expect(_writtenTexts("f(\n  '''a\n''',\n  'two',\n);"), [(4, 'two')]);
  });
}
