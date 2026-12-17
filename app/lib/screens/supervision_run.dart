import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../components/boss_lines.dart';
import '../components/supervision_text.dart';
import '../device/supervision_device.dart';
import '../domain/course.dart';
import '../domain/supervision.dart';
import '../l10n/texts.dart';

/// One of the lines of El Patrón. Its text depends on the language.
typedef BossLine = ({BossMood mood, int number});

/// Everything that the page shows of a supervision in one moment.
typedef SupervisionView = ({
  Stage stage,

  /// In a rest, the part that just ended.
  int partIndex,

  /// What is left of the stage. Negative in extra time.
  int seconds,
  bool paused,
  BossLine line,
  bool canNotify,

  /// How it went. Null until the end.
  ({int partsDone, int spent, int away})? result,
});

const _checkEvery = Duration(milliseconds: 200);

/// How long the first button takes to answer again after it changes.
const _guard = Duration(milliseconds: 600);

/// An event noticed later than this makes no sound.
const _soundsUntil = Duration(seconds: 1);

/// Something that is asked of the device each time that it changes. What fails
/// is asked again only after [retry], and not at every check.
class _Request {
  _Request([this._asked]);

  /// What it was about. Null when the next [ask] has to ask again.
  Object? _asked;
  bool _failed = false;
  bool _retriesIfFails = false;

  /// How many there were, to ignore the failure of an old one.
  int _count = 0;

  Future<void> ask(Object about, Future<void> Function() call) async {
    if (about == _asked) return;
    _asked = about;
    _failed = false;
    _retriesIfFails = false;
    final number = ++_count;
    try {
      await call();
    } catch (_) {
      if (number != _count) return;
      _failed = true;
      if (_retriesIfFails) retry();
    }
  }

  /// Lets what failed be asked again. With [evenPending], also what has no
  /// answer yet, if it fails.
  void retry({bool evenPending = false}) {
    if (_failed) _asked = null;
    if (evenPending) _retriesIfFails = true;
  }
}

/// Runs a supervision: checks the time, moves its [Course] and tells the
/// device. It works the same while the app is hidden, when nothing is drawn.
class SupervisionRun {
  SupervisionRun(
    Supervision supervision, {
    required this._device,
    required this._elapsed,
    required this._texts,
  }) : parts = timedParts(supervision) {
    final now = _elapsed();
    // Paused until the device starts, which may ask the person something.
    _course = Course(parts, whenTimeEnds: supervision.whenTimeEnds, now: now)
      ..pause(now);
    view = ValueNotifier(_viewAt(now));
    unawaited(_start());
  }

  final List<TimedPart> parts;
  final SupervisionDevice _device;
  final Duration Function() _elapsed;
  AppTexts _texts;

  late final Course _course;

  /// Changes only when something visible does.
  late final ValueNotifier<SupervisionView> view;

  Timer? _timer;
  final _subscriptions = <StreamSubscription<void>>[];

  /// The reasons to be paused.
  bool _starting = true;
  bool _pausedByPerson = false;
  bool _asking = false;

  /// Whether the app is out of sight, and whether that is because of the lock.
  bool _out = false;
  bool _locked = false;

  bool _canNotify = true;

  /// Whether the screen stays on.
  final _screen = _Request(false);

  /// Everything that the notice says, except the time.
  final _notice = _Request();

  /// Whether the device was let go, at the end or on leaving.
  bool _released = false;

  /// Where it is and whether it is paused: what the first button depends on.
  (Stage, int, bool) _place = (Stage.ready, 0, false);
  Duration _touchableFrom = Duration.zero;
  int _minutesAdded = 0;

  /// The next line of each mood. They go around, so that none comes twice in a
  /// row, from a different one each time.
  final _nextLine = {
    for (final mood in BossMood.values)
      mood: math.Random().nextInt(bossLineCount),
  };
  late BossLine _line = _say(BossMood.start);

  bool get _finished => _course.stage == Stage.finished;

  bool get _shownPaused => _pausedByPerson || _asking;

  /// Whether the first button answers. Not just after it changes: the touch
  /// was for what it said before.
  bool get takesTouch => _elapsed() >= _touchableFrom;

  set texts(AppTexts texts) {
    _texts = texts;
    if (!_starting && !_released) _syncNotice(_elapsed());
  }

  /// Ends the part or the rest.
  void next() => _check((now) {
    if (!takesTouch) return const [];
    return _course.stage == Stage.part
        ? _course.finishPart(now)
        : _course.skipRest(now);
  });

  /// Does not go on just after pausing: that is a double touch on "Pause".
  void pauseOrResume() => _check((_) {
    final resumes = _shownPaused;
    if (resumes && !takesTouch) return const [];
    _pausedByPerson = !resumes;
    _asking = false;
    return const [];
  });

  void addMinute() => _check((now) {
    final before = _course.remaining(now);
    _course.addMinute(now);
    if (_course.remaining(now) != before) _minutesAdded++;
    return const [];
  });

  /// Pauses while the person decides whether to leave.
  void ask() => _check((_) {
    _asking = true;
    return const [];
  });

  /// Goes on after [ask], unless it was paused already.
  void stay() => _check((_) {
    _asking = false;
    return const [];
  });

  /// Whether the app is out of sight. Android may refuse from there what it
  /// allows in front, so what failed is tried again.
  void setOut(bool out) => _check((_) {
    final returns = _out && !out;
    _out = out;
    if (!out) {
      _notice.retry(evenPending: returns);
      _screen.retry(evenPending: returns);
    }
    return const [];
  });

  /// Ends it, wherever it is.
  void close() => _release();

  void dispose() {
    _release();
    view.dispose();
  }

  Future<void> _start() async {
    _listen(() => _device.actions, (action) {
      switch (action) {
        case DeviceAction.next:
          next();
        case DeviceAction.pauseOrResume:
          pauseOrResume();
        case DeviceAction.addMinute:
          addMinute();
      }
    });
    _listen(() => _device.locked, (locked) {
      _check((_) {
        _locked = locked;
        return const [];
      });
    });
    await _safely(_device.start);
    // What starts after the page closed has to stop too.
    if (_released) return _safely(_device.stop);
    _starting = false;
    _check();
    _timer = Timer.periodic(_checkEvery, (_) => _check());
    await _safely(() async => _canNotify = await _device.canNotify);
    _check();
  }

  void _listen<T>(Stream<T> Function() stream, ValueChanged<T> onData) {
    try {
      _subscriptions.add(stream().listen(onData, onError: (Object _) {}));
    } catch (_) {
      // It goes on without it.
    }
  }

  /// Brings everything to this moment, with what [act] does in it.
  void _check([List<CourseEvent> Function(Duration now)? act]) {
    if (_released) return;
    final now = _elapsed();
    final events = [...?act?.call(now), ..._course.advance(now)];
    final pauses = _starting || _shownPaused;
    if (pauses != _course.isPaused) {
      pauses ? _course.pause(now) : _course.resume(now);
    }
    _course.setAway(_out, now, locked: _locked);

    final place = (_course.stage, _course.partIndex, _shownPaused);
    if (place != _place) {
      _place = place;
      _touchableFrom = now + _guard;
      _screen.retry();
    }
    _talk(events);
    _playLast(events, now);
    if (_finished) {
      _release();
    } else if (!_starting) {
      _syncNotice(now);
      final on = !_out && !_shownPaused;
      unawaited(_screen.ask(on, () => _device.keepScreenOn(on)));
    }
    view.value = _viewAt(now);
  }

  SupervisionView _viewAt(Duration now) => (
    stage: _course.stage,
    partIndex: _course.partIndex,
    // Rounded up, so that 0:00 is the end.
    seconds: (_course.remaining(now).inMilliseconds / 1000).ceil(),
    paused: _shownPaused,
    line: _line,
    canNotify: _canNotify,
    result: _finished
        ? (
            partsDone: _course.partsDone,
            spent: _course.timeSpent(now).inSeconds,
            away: _course.timeAway(now).inSeconds,
          )
        : null,
  );

  void _talk(List<CourseEvent> events) {
    BossMood? mood;
    for (final event in events) {
      mood = switch (event.kind) {
        CourseEventKind.countdown => mood,
        // Over the line of what starts with the same touch.
        _ when mood == BossMood.hurry => mood,
        CourseEventKind.hurried => BossMood.hurry,
        CourseEventKind.partStarted => BossMood.part,
        CourseEventKind.restStarted => BossMood.rest,
        CourseEventKind.insisted => BossMood.insist,
        CourseEventKind.finished => BossMood.end,
      };
    }
    if (mood != null) _line = _say(mood);
  }

  BossLine _say(BossMood mood) {
    final number = _nextLine[mood]!;
    _nextLine[mood] = (number + 1) % bossLineCount;
    return (mood: mood, number: number);
  }

  /// Only the last one sounds: several at once say nothing.
  void _playLast(List<CourseEvent> events, Duration now) {
    Cue? last;
    for (final event in events) {
      if (now - event.at > _soundsUntil) continue;
      last = switch (event.kind) {
        CourseEventKind.countdown => Cue.countdown,
        CourseEventKind.partStarted => Cue.partStarts,
        CourseEventKind.restStarted => Cue.restStarts,
        CourseEventKind.insisted => Cue.insists,
        CourseEventKind.finished => Cue.finished,
        CourseEventKind.hurried => last,
      };
    }
    if (last case final cue?) unawaited(_safely(() => _device.play(cue)));
  }

  void _syncNotice(Duration now) {
    final remaining = _course.remaining(now);
    final about = (
      _place,
      _minutesAdded,
      _texts.localeName,
      // From here the time counts up.
      remaining <= Duration.zero,
    );
    unawaited(_notice.ask(about, () => _device.show(_noticeOf(remaining))));
  }

  SupervisionNotice _noticeOf(Duration remaining) {
    final (stage, index, paused) = _place;
    final running = stage != Stage.ready && !paused;
    return SupervisionNotice(
      title: stage == Stage.part
          ? parts[index].part.textIn(_texts)
          : stageText(stage, index, _texts),
      text: stage == Stage.part
          ? stageText(stage, index, _texts)
          : nextText(stage, index, _texts),
      remaining: remaining,
      paused: paused,
      nextLabel: switch (stage) {
        _ when !running => null,
        Stage.rest => _texts.skipRest,
        _ => _texts.partDone,
      },
      pauseLabel: paused ? _texts.goOn : _texts.pauseSupervision,
      addLabel: running ? _texts.addOneMinute : null,
    );
  }

  /// Where it is, such as "Part 2 of 5".
  String stageText(Stage stage, int partIndex, AppTexts t) => switch (stage) {
    Stage.ready => t.getReady,
    Stage.part => t.partOf(partIndex + 1, parts.length),
    Stage.rest => t.rest,
    Stage.finished => t.supervisionFinished,
  };

  /// What comes after getting ready or after a rest.
  String nextText(Stage stage, int partIndex, AppTexts t) => t.nextPart(
    parts[stage == Stage.ready ? partIndex : partIndex + 1].part.textIn(t),
  );

  /// Lets the device go, once: by the time this page is gone, another
  /// supervision may be using it.
  void _release() {
    if (_released) return;
    _released = true;
    _timer?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(_safely(subscription.cancel));
    }
    unawaited(_safely(_device.stop));
    unawaited(_safely(() => _device.keepScreenOn(false)));
  }

  /// The supervision goes on without whatever fails.
  Future<void> _safely(Future<void> Function() call) async {
    try {
      await call();
    } catch (_) {
      // Nothing that the person could do about it now.
    }
  }
}
