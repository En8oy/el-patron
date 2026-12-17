part of 'routine_format.dart';

/// The problems found so far. It counts them all and keeps the first ones.
class _Problems {
  final kept = <FormatProblem>[];
  int count = 0;

  void add(String place, FormatIssue issue, String detail) {
    count++;
    if (kept.length < _maxProblems) {
      kept.add(FormatProblem(place, issue, detail));
    }
  }
}

/// An object of the file. Each method gives the value of a field, or null when
/// it is absent or wrong, and then says why.
class _Fields {
  const _Fields(this.place, this._values, this._problems);

  final String place;
  final Map<String, dynamic> _values;
  final _Problems _problems;

  bool has(String name) => _values.containsKey(name);

  Object? operator [](String name) => _values[name];

  String at(String name) => place.isEmpty ? name : '$place.$name';

  void refuse(String name, FormatIssue issue, String detail) =>
      _problems.add(at(name), issue, detail);

  /// Whether [name] is there. When it is not, that is a problem.
  bool demand(String name) {
    if (!has(name)) refuse(name, FormatIssue.missing, 'is required');
    return has(name);
  }

  int? whole(String name, int min, int max) {
    if (!has(name)) return null;
    final value = _values[name];
    if (value is int && value >= min && value <= max) return value;
    refuse(
      name,
      value is int ? FormatIssue.outOfRange : FormatIssue.wrongType,
      min == max
          ? 'must be the number $min'
          : 'must be a whole number from $min to $max',
    );
    return null;
  }

  T? oneOf<T>(String name, Map<String, T> known) =>
      has(name) ? _known(at(name), _values[name], known, _problems) : null;

  ClockTime? clock(String name) =>
      has(name) ? _clock(at(name), _values[name], _problems) : null;

  String? text(String name) =>
      has(name) ? _text(at(name), _values[name], _problems) : null;

  _Fields? object(String name) =>
      has(name) ? _object(at(name), _values[name], _problems) : null;

  /// The items of a list, as [read] gives them. Wrong ones are left out.
  List<T>? list<T extends Object>(
    String name,
    T? Function(String place, Object? value) read, {
    int? max,
  }) {
    if (!has(name)) return null;
    final value = _values[name];
    if (value is! List) {
      refuse(name, FormatIssue.wrongType, 'must be a list, between [ and ]');
      return null;
    }
    if (max != null && value.length > max) {
      refuse(name, FormatIssue.tooMany, 'must have at most $max items');
    }
    return [
      for (final (i, item) in value.indexed) ?read('${at(name)}[$i]', item),
    ];
  }
}

_Fields? _object(String place, Object? value, _Problems problems) {
  if (value is Map<String, dynamic>) return _Fields(place, value, problems);
  problems.add(
    place,
    FormatIssue.wrongType,
    'must be an object, between { and }',
  );
  return null;
}

T? _known<T>(
  String place,
  Object? value,
  Map<String, T> known,
  _Problems problems,
) {
  if (value is String && known.containsKey(value)) return known[value];
  problems.add(
    place,
    value is String ? FormatIssue.unknownValue : FormatIssue.wrongType,
    'must be one of ${known.keys.map((name) => '"$name"').join(', ')}',
  );
  return null;
}

final _hours = RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$');

ClockTime? _clock(String place, Object? value, _Problems problems) {
  if (value is String && _hours.hasMatch(value)) {
    final [hour, minute] = value.split(':');
    return ClockTime(int.parse(hour), int.parse(minute));
  }
  problems.add(
    place,
    value is String ? FormatIssue.unknownValue : FormatIssue.wrongType,
    'must be a time as "HH:MM", from "00:00" to "23:59"',
  );
  return null;
}

/// Control characters, and halves of a character, which Flutter cannot show.
final _unwanted = RegExp(r'[\p{Cc}\p{Cs}]', unicode: true);

String? _text(
  String place,
  Object? value,
  _Problems problems, {
  int max = _maxNameLength,
  bool newLines = false,
}) {
  if (value is! String) {
    problems.add(place, FormatIssue.wrongType, 'must be a text, in quotes');
    return null;
  }
  final text = value.trim();
  if (text.isEmpty) {
    problems.add(place, FormatIssue.missing, 'must not be empty');
  } else if (text.runes.length > max) {
    problems.add(
      place,
      FormatIssue.tooLong,
      'must have at most $max characters',
    );
  } else if (_unwanted.hasMatch(newLines ? text.replaceAll('\n', '') : text)) {
    problems.add(
      place,
      FormatIssue.unknownValue,
      newLines
          ? 'must have no control characters other than new lines'
          : 'must have no control characters, such as tabs or new lines',
    );
  } else {
    return text;
  }
  return null;
}
