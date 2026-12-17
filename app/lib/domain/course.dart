import 'supervision.dart';

enum Stage { ready, part, rest, finished }

enum CourseEventKind {
  countdown,
  partStarted,
  restStarted,
  hurried,
  insisted,
  finished,
}

/// Something that happened, and the moment it happened, which is not always
/// the moment it was noticed.
typedef CourseEvent = ({CourseEventKind kind, Duration at});

const _readySeconds = 5;
const _insistEvery = Duration(seconds: 30);
const _minute = Duration(minutes: 1);

/// The app is hidden a moment before the phone says that it is locked, and
/// shown a moment after it is unlocked. Less than this beside a lock is not an
/// absence.
const _besideLock = Duration(seconds: 2);

/// The course of a supervision: which part or rest it is in and when each
/// stage ends. It has no timers: whoever draws it calls [advance] often, and
/// the result does not depend on how often. Times are from a clock that only
/// goes forward, such as a Stopwatch.
class Course {
  Course(
    List<TimedPart> parts, {
    required this.whenTimeEnds,
    required Duration now,
  }) : _parts = List.unmodifiable(parts) {
    assert(parts.isNotEmpty, 'A course needs at least one part');
    _begin(Stage.ready, 0, now, const Duration(seconds: _readySeconds));
  }

  final List<TimedPart> _parts;
  final WhenTimeEnds whenTimeEnds;

  Stage _stage = Stage.ready;
  int _index = 0;
  bool _paused = false;
  late Duration _end;
  late Duration _pausedAt;

  /// Where the open stretch of the current stage started, to settle its time.
  late Duration _since;
  Duration _inStage = Duration.zero;
  int _nextCount = 0;
  late Duration _nextInsist;

  int _partsDone = 0;
  Duration _spent = Duration.zero;

  /// Out of the app, and not because of the lock.
  bool _away = false;
  bool _locked = false;

  /// The absence that is going on: since when, in any stage, whether a lock or
  /// an unlock is at one of its ends, and its time in the parts.
  Duration _awaySince = Duration.zero;
  bool _awayByLock = false;
  Duration _awayNow = Duration.zero;

  /// The time in the parts of the absences before that one.
  Duration _awayTotal = Duration.zero;

  /// Events passed while a method that returns none was advancing.
  final List<CourseEvent> _pending = [];

  Stage get stage => _stage;

  /// In a rest, the part that just ended.
  int get partIndex => _index;
  bool get isPaused => _paused;
  TimedPart get part => _parts[_index];
  TimedPart? get next => _index + 1 < _parts.length ? _parts[_index + 1] : null;
  int get partsDone => _partsDone;

  /// Negative while waiting in extra time. Reading advances to [now] too; the
  /// events it passes come with the next call that returns them.
  Duration remaining(Duration now) {
    _sync(now);
    if (_stage == Stage.finished) return Duration.zero;
    return _end - (_paused ? _pausedAt : now);
  }

  /// Parts and rests, without pauses. The 5 seconds of [Stage.ready] do not
  /// count. Advances to [now] like [remaining].
  Duration timeSpent(Duration now) {
    _sync(now);
    return _spent + (_counts(spent: true) ? _open(now) : Duration.zero);
  }

  /// Only parts, and only while not paused or locked. Advances to [now] like
  /// [remaining].
  Duration timeAway(Duration now) {
    _sync(now);
    if (!_away || _isOnlyLock(now)) return _awayTotal;
    final open = _counts(spent: false) ? _open(now) : Duration.zero;
    return _awayTotal + _awayNow + open;
  }

  /// Everything that happened until [now], in order.
  List<CourseEvent> advance(Duration now) {
    _sync(now);
    return _take();
  }

  /// Ends the part early. Does nothing if [now] already moved to another
  /// stage, so a late touch never acts on a stage nobody saw.
  List<CourseEvent> finishPart(Duration now) {
    final before = (_stage, _index);
    _sync(now);
    if ((_stage, _index) == before && _stage == Stage.part && !_paused) {
      _settle(now);
      if (_inStage * 3 < Duration(seconds: part.seconds)) {
        _pending.add((kind: CourseEventKind.hurried, at: now));
      }
      _leave(now);
    }
    return _take();
  }

  /// Ends the rest early, with the same care as [finishPart].
  List<CourseEvent> skipRest(Duration now) {
    final before = (_stage, _index);
    _sync(now);
    if ((_stage, _index) == before && _stage == Stage.rest && !_paused) {
      _leave(now);
    }
    return _take();
  }

  /// One more minute, or one minute from now in extra time.
  void addMinute(Duration now) {
    _sync(now);
    if (_paused || _stage == Stage.ready || _stage == Stage.finished) return;
    _end = remaining(now) <= Duration.zero ? now + _minute : _end + _minute;
    _nextCount = 3;
    _nextInsist = _end + _insistEvery;
  }

  void pause(Duration now) {
    _sync(now);
    if (_paused || _stage == Stage.finished) return;
    _settle(now);
    _paused = true;
    _pausedAt = now;
  }

  void resume(Duration now) {
    _sync(now);
    if (!_paused) return;
    final away = now - _pausedAt;
    _end += away;
    _nextInsist += away;
    _paused = false;
    _since = now;
  }

  /// Whether the app is out of sight, and whether the device is [locked], which
  /// is never an absence; remembered in every stage.
  void setAway(bool out, Duration now, {bool locked = false}) {
    _sync(now);
    _settle(now);
    final lockChanges = locked != _locked;
    _locked = locked;
    final away = out && !locked;
    if (away == _away || _stage == Stage.finished) return;
    if (away) {
      _away = true;
      _awaySince = now;
      _awayByLock = lockChanges;
    } else {
      _awayByLock |= lockChanges;
      _endAbsence(now);
    }
  }

  void _endAbsence(Duration at) {
    if (_away && !_isOnlyLock(at)) _awayTotal += _awayNow;
    _away = false;
    _awayNow = Duration.zero;
  }

  /// Whether the absence that is going on is so far only what a lock or an
  /// unlock takes.
  bool _isOnlyLock(Duration now) =>
      _awayByLock && now - _awaySince < _besideLock;

  void _sync(Duration now) => _run(now);

  List<CourseEvent> _take() {
    final events = List<CourseEvent>.of(_pending);
    _pending.clear();
    return events;
  }

  bool get _waits => _stage == Stage.part && whenTimeEnds == WhenTimeEnds.wait;

  /// Goes through what happened until [now], one thing at a time.
  void _run(Duration now) {
    while (!_paused && _stage != Stage.finished) {
      final countAt = _nextCount > 0
          ? _end - Duration(seconds: _nextCount)
          : null;
      if (countAt != null && countAt <= now) {
        _pending.add((kind: CourseEventKind.countdown, at: countAt));
        _nextCount--;
      } else if (_waits && _nextInsist <= now) {
        _pending.add((kind: CourseEventKind.insisted, at: _nextInsist));
        _nextInsist += _insistEvery;
      } else if (!_waits && _end <= now) {
        _leave(_end);
      } else {
        break;
      }
    }
  }

  /// Settles the time of the open stretch up to [at].
  void _settle(Duration at) {
    if (!_paused && _stage != Stage.finished) {
      final time = at - _since;
      if (time > Duration.zero) {
        _inStage += time;
        if (_counts(spent: true)) _spent += time;
        if (_counts(spent: false)) _awayNow += time;
      }
    }
    _since = at;
  }

  Duration _open(Duration now) {
    final time = now - _since;
    return time > Duration.zero ? time : Duration.zero;
  }

  /// Whether the open stretch counts in a total: spent is parts and rests,
  /// away is parts only.
  bool _counts({required bool spent}) {
    if (_paused) return false;
    if (_stage == Stage.part) return spent || _away;
    return spent && _stage == Stage.rest;
  }

  /// Ends the current stage at [at] and starts the next one there.
  void _leave(Duration at) {
    _settle(at);
    switch (_stage) {
      case Stage.ready:
        _startPart(0, at);
      case Stage.part:
        _partsDone++;
        if (next == null) {
          _finish(at);
        } else if (part.restAfter > 0) {
          _begin(Stage.rest, _index, at, Duration(seconds: part.restAfter));
          _pending.add((kind: CourseEventKind.restStarted, at: at));
        } else {
          _startPart(_index + 1, at);
        }
      case Stage.rest:
        _startPart(_index + 1, at);
      case Stage.finished:
        break;
    }
  }

  void _startPart(int index, Duration at) {
    _begin(Stage.part, index, at, Duration(seconds: _parts[index].seconds));
    _pending.add((kind: CourseEventKind.partStarted, at: at));
  }

  void _finish(Duration at) {
    _endAbsence(at);
    _stage = Stage.finished;
    _pending.add((kind: CourseEventKind.finished, at: at));
  }

  void _begin(Stage stage, int index, Duration at, Duration length) {
    _stage = stage;
    _index = index;
    _end = at + length;
    _since = at;
    _inStage = Duration.zero;
    // A stage that is shorter than 3 seconds only counts down what fits.
    _nextCount = length.inSeconds < 3 ? length.inSeconds : 3;
    _nextInsist = _end + _insistEvery;
  }
}
