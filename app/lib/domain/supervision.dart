import 'package:collection/collection.dart';

/// What happens when the time of a part runs out.
enum WhenTimeEnds { advance, wait }

/// One step of a supervised task. Everything is optional, but it needs a name
/// or repetitions, and a time of its own when there is no total to share.
class Part {
  const Part({this.name, this.reps, this.seconds, this.restSeconds});

  final String? name;
  final int? reps;

  /// Its own time; when null it takes a share of the total.
  final int? seconds;

  /// Its own rest after it; when null the common rest applies.
  final int? restSeconds;

  @override
  bool operator ==(Object other) =>
      other is Part &&
      other.name == name &&
      other.reps == reps &&
      other.seconds == seconds &&
      other.restSeconds == restSeconds;

  @override
  int get hashCode => Object.hash(name, reps, seconds, restSeconds);
}

/// The parts of a task and how its time is shared between them.
class Supervision {
  const Supervision({
    required this.parts,
    this.totalSeconds,
    this.restSeconds = 0,
    this.whenTimeEnds = WhenTimeEnds.advance,
  });

  final List<Part> parts;

  /// Time to share between the parts without their own time.
  final int? totalSeconds;

  /// The rest between parts, unless a part has its own.
  final int restSeconds;
  final WhenTimeEnds whenTimeEnds;

  @override
  bool operator ==(Object other) =>
      other is Supervision &&
      const ListEquality<Part>().equals(other.parts, parts) &&
      other.totalSeconds == totalSeconds &&
      other.restSeconds == restSeconds &&
      other.whenTimeEnds == whenTimeEnds;

  @override
  int get hashCode => Object.hash(
    const ListEquality<Part>().hash(parts),
    totalSeconds,
    restSeconds,
    whenTimeEnds,
  );
}

/// A part with its time settled.
class TimedPart {
  const TimedPart(this.part, {required this.seconds, required this.restAfter});

  final Part part;
  final int seconds;

  /// The rest that follows it; 0 for the last part.
  final int restAfter;

  @override
  bool operator ==(Object other) =>
      other is TimedPart &&
      other.part == part &&
      other.seconds == seconds &&
      other.restAfter == restAfter;

  @override
  int get hashCode => Object.hash(part, seconds, restAfter);
}

enum SupervisionProblem {
  noParts,
  tooManyParts,
  namelessPart,
  badReps,
  missingTime,
  tooShort,
  tooLong,
  badRest,
  totalTooLong,
}

/// A problem and the part it is about (from 0), or null for the whole task.
typedef FoundProblem = ({SupervisionProblem problem, int? part});

const _maxParts = 50;
const _minPartSeconds = 5;
const _maxPartSeconds = 4 * 3600;
const _maxRestSeconds = 4 * 3600;
const _maxTotalSeconds = 12 * 3600;
const _maxReps = 10000;

int _restAfter(Supervision s, int i) {
  if (i == s.parts.length - 1) return 0;
  return s.parts[i].restSeconds ?? s.restSeconds;
}

bool _validRest(int? seconds) =>
    seconds == null || (seconds >= 0 && seconds <= _maxRestSeconds);

/// The seconds of each part, or null where they cannot be known.
List<int?> _secondsShared(Supervision s) {
  final parts = s.parts;
  final seconds = <int?>[for (final p in parts) p.seconds];
  final open = [
    for (var i = 0; i < parts.length; i++)
      if (parts[i].seconds == null) i,
  ];
  final total = s.totalSeconds;
  if (open.isEmpty || total == null) return seconds;

  var left = total;
  for (var i = 0; i < parts.length; i++) {
    left -= _restAfter(s, i) + (parts[i].seconds ?? 0);
  }
  final byReps = open.every((i) => (parts[i].reps ?? 0) >= 1);
  final allReps = byReps ? open.fold(0, (sum, i) => sum + parts[i].reps!) : 0;
  var given = 0;
  for (final i in open) {
    final share = byReps
        ? left * parts[i].reps! ~/ allReps
        : left ~/ open.length;
    seconds[i] = share;
    given += share;
  }
  // The remainder goes one second at a time to the first parts.
  if (left > 0) {
    for (var k = 0; k < left - given; k++) {
      seconds[open[k % open.length]] = seconds[open[k % open.length]]! + 1;
    }
  }
  return seconds;
}

/// The time of each part so far, also while [problemsOf] finds something. Null
/// where there is none yet, or where the total leaves nothing.
List<int?> knownSeconds(Supervision supervision) => [
  for (final seconds in _secondsShared(supervision))
    seconds != null && seconds > 0 ? seconds : null,
];

/// Parts and rests together, or null while a part has no time. See
/// [knownSeconds].
int? knownTotal(Supervision supervision) {
  final known = knownSeconds(supervision);
  if (known.isEmpty || known.contains(null)) return null;
  var sum = 0;
  for (var i = 0; i < known.length; i++) {
    sum += known[i]! + _restAfter(supervision, i);
  }
  return sum;
}

/// Everything wrong with [supervision]; empty when it can be used.
List<FoundProblem> problemsOf(Supervision supervision) {
  final s = supervision;
  final found = <FoundProblem>[];
  void add(SupervisionProblem problem, [int? part]) =>
      found.add((problem: problem, part: part));

  if (s.parts.isEmpty) add(SupervisionProblem.noParts);
  if (s.parts.length > _maxParts) add(SupervisionProblem.tooManyParts);
  if (!_validRest(s.restSeconds)) add(SupervisionProblem.badRest);

  final shared = _secondsShared(s);
  for (var i = 0; i < s.parts.length; i++) {
    final part = s.parts[i];
    if (part.reps == null && (part.name ?? '').trim().isEmpty) {
      add(SupervisionProblem.namelessPart, i);
    }
    final reps = part.reps;
    if (reps != null && (reps < 1 || reps > _maxReps)) {
      add(SupervisionProblem.badReps, i);
    }
    if (!_validRest(part.restSeconds)) add(SupervisionProblem.badRest, i);
    final seconds = shared[i];
    if (seconds == null) {
      add(SupervisionProblem.missingTime, i);
    } else if (seconds < _minPartSeconds) {
      add(SupervisionProblem.tooShort, i);
    } else if (seconds > _maxPartSeconds) {
      add(SupervisionProblem.tooLong, i);
    }
  }

  if (shared.every((x) => x != null)) {
    var sum = 0;
    for (var i = 0; i < s.parts.length; i++) {
      sum += shared[i]! + _restAfter(s, i);
    }
    if (sum > _maxTotalSeconds) add(SupervisionProblem.totalTooLong);
  }
  return found;
}

/// The parts with their time settled; throws [StateError] when
/// [problemsOf] finds anything.
List<TimedPart> timedParts(Supervision supervision) {
  if (problemsOf(supervision).isNotEmpty) {
    throw StateError('The supervision has problems');
  }
  final shared = _secondsShared(supervision);
  return [
    for (var i = 0; i < supervision.parts.length; i++)
      TimedPart(
        supervision.parts[i],
        seconds: shared[i]!,
        restAfter: _restAfter(supervision, i),
      ),
  ];
}

/// Parts and rests together, in seconds.
int totalSecondsOf(Supervision supervision) =>
    timedParts(supervision).fold(0, (sum, p) => sum + p.seconds + p.restAfter);
