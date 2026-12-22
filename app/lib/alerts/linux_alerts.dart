import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../device/linux_desktop.dart';
import '../l10n/texts.dart';
import 'alert_content.dart';
import 'alert_device.dart';

/// The argument that makes this program an alert. linux/runner reads it too,
/// and the one of the monitor.
const alertArgument = '--alert';
const _monitorArgument = '--monitor=';

/// The code that an alert process ends with. Any other means that it died.
int exitCodeOf(AlertAnswer answer) => switch (answer) {
  AlertAnswer.start => 10,
  AlertAnswer.snooze => 11,
  AlertAnswer.skip => 12,
  AlertAnswer.timeout => 13,
  AlertAnswer.failed => 1,
};

/// The code of an alert process whose monitor went away. linux/runner has it
/// too.
const monitorGoneCode = 14;

AlertAnswer? _answerOf(int code) => switch (code) {
  10 => AlertAnswer.start,
  11 => AlertAnswer.snooze,
  12 => AlertAnswer.skip,
  13 => AlertAnswer.timeout,
  _ => null,
};

/// A process that covers one monitor.
abstract interface class AlertProcess {
  Future<int> get exitCode;

  /// Ends it, even if it hangs.
  void kill();
}

/// Starts a process that shows [content] on [monitor], or wherever the desktop
/// puts it when that is null.
typedef LaunchAlert = Future<AlertProcess> Function(
  int? monitor,
  AlertContent content,
);

/// Launches [program], which is this one.
///
/// The alert goes through its standard input: other users can read arguments,
/// and they have a limit. That stays open, and its end tells the process that
/// the app is gone. See [readAlert].
LaunchAlert alertLauncher(String program) => (monitor, content) async {
  final process = await Process.start(program, [
    alertArgument,
    if (monitor != null) '$_monitorArgument$monitor',
  ]);
  // Unread output would end up blocking it.
  process.stdout.drain<void>().ignore();
  process.stderr.drain<void>().ignore();
  // It may die before reading.
  process.stdin.done.ignore();
  process.stdin.add(utf8.encode('${content.toJson()}\n'));
  process.stdin.flush().ignore();
  return _SystemProcess(process);
};

class _SystemProcess implements AlertProcess {
  _SystemProcess(this._process);

  final Process _process;

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  void kill() => _process.kill(ProcessSignal.sigkill);
}

/// Reads in an alert process what [alertLauncher] sends, and calls
/// [onParentGone] when the app ends after that.
Future<AlertContent> readAlert(
  Stream<List<int>> input, {
  required void Function() onParentGone,
}) {
  final content = Completer<AlertContent>();
  input
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen(
        (line) {
          if (!content.isCompleted) {
            content.complete(Future.sync(() => AlertContent.fromJson(line)));
          }
        },
        onError: (Object error) {
          if (!content.isCompleted) content.completeError(error);
        },
        onDone: () {
          if (content.isCompleted) return onParentGone();
          content.completeError(StateError('no alert to show'));
        },
      );
  return content.future;
}

/// An alert on the screen.
class _Covering {
  _Covering(this.content);

  final AlertContent content;

  /// By the id of their monitor, or null while the monitors are not known.
  final keepers = <int?, _Keeper>{};
  final answer = Completer<AlertAnswer>();
  late final Timer limit;
  late final Timer sound;
  late final StreamSubscription<void> changes;

  /// Runs while the monitors are changing.
  Timer? settling;
}

/// What keeps one monitor covered.
class _Keeper {
  _Keeper(this.monitor);

  /// The number of the monitor, which changes when others come and go.
  int? monitor;
  AlertProcess? process;

  /// Whether its process died too many times.
  bool gaveUp = false;
  bool isStopped = false;

  void stop() {
    isStopped = true;
    process?.kill();
  }
}

/// Shows alerts on Linux: a process of this same program covers each monitor,
/// and this one sounds and notifies.
class LinuxAlerts implements AlertDevice {
  LinuxAlerts(
    this._desktop, {
    required this._launch,
    required this._ring,
    required this._hush,
  }) {
    _desktop.forgotten.listen((number) => unawaited(_forget(number)));
  }

  /// A little over what the screen waits, for processes that hang.
  static const _limit = Duration(minutes: 10, seconds: 30);
  static const _relaunchDelay = Duration(seconds: 2);
  static const _relaunches = 5;
  static const _settle = Duration(milliseconds: 500);
  static const _ringEvery = Duration(seconds: 3);

  /// A minute of them.
  static const _rings = 20;

  final LinuxDesktop _desktop;
  final LaunchAlert _launch;

  /// Sounds once.
  final Future<void> Function() _ring;

  /// Cuts that sound short.
  final Future<void> Function() _hush;

  /// The last sound, which may still be loading.
  Future<void> _ringing = Future.value();

  _Covering? _covering;

  /// Whether a sound of the alert on the screen, or of the last one, failed.
  var _soundFailed = false;

  /// Whether the app is about to end: nothing else is shown.
  var _quitting = false;

  /// The alerts that ended without an answer, until their notice is shown.
  final _unanswered = <String>{};

  /// The number of the notification of each alert, or null if it had none.
  final _notices = <String, Future<int?>>{};

  /// One at a time: throws a [StateError] while there is another.
  @override
  Future<AlertAnswer> cover(AlertContent content) async {
    // Without an answer, so that it is due again the next time.
    if (_quitting) return Completer<AlertAnswer>().future;
    if (_covering != null) throw StateError('an alert is on the screen');
    final covering = _covering = _Covering(content);
    _soundFailed = false;
    covering.limit = Timer(_limit, () => _end(covering, AlertAnswer.timeout));
    covering.sound = _startSound();
    covering.changes = _desktop.monitorsChanged.listen(
      (_) => _followSoon(covering),
    );
    // It tells of the alert where that cannot appear, as over the lock screen.
    unawaited(_notify(content, stays: true, silent: true));
    unawaited(_follow(covering));
    final answer = await covering.answer.future;
    unawaited(clear(content.id));
    return answer;
  }

  /// [cover] for a trial, which also says whether its sound could play.
  Future<bool> trial(AlertContent content) async {
    await cover(content);
    return !_soundFailed;
  }

  Timer _startSound() {
    void ring() => _ringing = _ring().catchError((_) {
      _soundFailed = true;
    });
    ring();
    var rings = 1;
    return Timer.periodic(_ringEvery, (timer) {
      ring();
      if (++rings == _rings) timer.cancel();
    });
  }

  /// Stopped while it loads, a sound would start later.
  Future<void> _silence() async {
    await _ringing;
    // The next alert may be ringing already.
    if (_covering != null) return;
    try {
      await _hush();
    } catch (_) {
      // It ends by itself.
    }
  }

  /// Reads the monitors again once they stop changing: they come and go
  /// several at a time, as when the computer wakes up.
  void _followSoon(_Covering covering) {
    if (_covering != covering) return;
    covering.settling?.cancel();
    covering.settling = Timer(_settle, () => unawaited(_follow(covering)));
  }

  /// Leaves one process for each monitor there is. Without any, it waits for
  /// one to come.
  Future<void> _follow(_Covering covering) async {
    final ids = await _desktop.monitorIds();
    // With another change, the next reading is the good one.
    if (_covering != covering || (covering.settling?.isActive ?? false)) return;
    final numbers = ids == null
        ? const <int?, int?>{null: null}
        : {for (final (number, id) in ids.indexed) id: number};

    covering.keepers.removeWhere((id, keeper) {
      final stays =
          numbers.containsKey(id) &&
          // Only the first one has the keyboard, and it is given at the start.
          (numbers[id] == 0) == (keeper.monitor == 0);
      if (!stays) keeper.stop();
      return !stays;
    });
    for (final MapEntry(key: id, value: number) in numbers.entries) {
      if (covering.keepers[id] case final keeper?) {
        keeper.monitor = number;
      } else {
        final keeper = covering.keepers[id] = _Keeper(number);
        unawaited(_keepCovered(covering, id, keeper));
      }
    }
    _failIfNoneIsLeft(covering);
  }

  /// Ends when [keeper] is stopped, or its process dies too many times.
  Future<void> _keepCovered(_Covering covering, int? id, _Keeper keeper) async {
    for (var launches = 0; launches <= _relaunches; launches++) {
      if (launches > 0) await Future<void>.delayed(_relaunchDelay);
      if (keeper.isStopped) return;
      final int code;
      try {
        final process = await _launch(keeper.monitor, covering.content);
        if (keeper.isStopped) return process.kill();
        keeper.process = process;
        code = await process.exitCode;
      } catch (_) {
        // The next one may start.
        continue;
      }
      // Also of one that was stopped right after the person answered.
      if (_answerOf(code) case final answer?) return _end(covering, answer);
      if (keeper.isStopped) return;
      if (code == monitorGoneCode) {
        covering.keepers.remove(id);
        return _followSoon(covering);
      }
    }
    keeper.gaveUp = true;
    _failIfNoneIsLeft(covering);
  }

  void _failIfNoneIsLeft(_Covering covering) {
    final keepers = covering.keepers.values;
    if (keepers.isNotEmpty && keepers.every((keeper) => keeper.gaveUp)) {
      _end(covering, AlertAnswer.failed);
    }
  }

  void _end(_Covering covering, AlertAnswer answer) {
    if (_covering != covering) return;
    _takeAway(covering);
    if (answer case AlertAnswer.timeout || AlertAnswer.failed) {
      _unanswered.add(covering.content.id);
    }
    covering.answer.complete(answer);
  }

  /// Ends at once all that [covering] has, but its answer and notification.
  void _takeAway(_Covering covering) {
    _covering = null;
    covering.limit.cancel();
    covering.sound.cancel();
    unawaited(_silence());
    covering.settling?.cancel();
    unawaited(covering.changes.cancel());
    for (final keeper in covering.keepers.values) {
      keeper.stop();
    }
  }

  /// The one of an alert that nobody answered stays until it is seen.
  @override
  Future<bool> notify(AlertContent content) async {
    if (_quitting) return false;
    final stays = _unanswered.contains(content.id);
    if (await _notify(content, stays: stays) == null) return false;
    _unanswered.remove(content.id);
    return true;
  }

  Future<int?> _notify(
    AlertContent content, {
    required bool stays,
    bool silent = false,
  }) => _notices[content.id] = _desktop.notify(
    title: content.title,
    text: [?content.aim, content.message].join('\n'),
    openLabel: lookupAppTexts(Locale(content.language.code)).openTheApp,
    stays: stays,
    silent: silent,
  );

  /// Takes away the notification of the alert [id].
  Future<void> clear(String id) async {
    // It may still be on its way.
    final number = await _notices.remove(id);
    if (number != null) await _desktop.closeNotification(number);
  }

  @override
  late final Stream<String> opened = _desktop.touched
      .asyncMap(_idOf)
      .where((id) => id != null)
      .cast<String>()
      .asBroadcastStream();

  Future<void> _forget(int number) async {
    if (await _idOf(number) case final id?) unawaited(_notices.remove(id));
  }

  Future<String?> _idOf(int number) async {
    for (final MapEntry(key: id, value: notice) in [..._notices.entries]) {
      if (await notice == number) return id;
    }
    return null;
  }

  @override
  Future<void> openApp() => _desktop.showWindow();

  @override
  Future<void> closeAll() async {
    if (_covering case final covering?) _end(covering, AlertAnswer.failed);
    _unanswered.clear();
    await [..._notices.keys].map(clear).wait;
  }

  /// Ends the app for good, also with alerts on. The pending [cover] does not
  /// end: nobody answered it.
  Future<void> quit() async {
    _quitting = true;
    if (_covering case final covering?) {
      _takeAway(covering);
      try {
        await clear(covering.content.id).timeout(const Duration(seconds: 2));
      } catch (_) {
        // The notification stays: the desktop does not answer.
      }
    }
    await _desktop.quit();
  }
}
