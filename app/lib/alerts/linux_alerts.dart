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
  final processes = <AlertProcess>{};
  final answer = Completer<AlertAnswer>();
  late final Timer limit;
  late final Timer sound;
}

/// Shows alerts on Linux: a process of this same program covers each monitor,
/// and this one sounds and notifies.
class LinuxAlerts implements AlertDevice {
  LinuxAlerts(this._desktop, {required this._launch, required this._ring});

  /// A little over what the screen waits, for processes that hang.
  static const _limit = Duration(minutes: 10, seconds: 30);
  static const _relaunchDelay = Duration(seconds: 2);
  static const _relaunches = 5;
  static const _ringEvery = Duration(seconds: 3);

  /// A minute of them.
  static const _rings = 20;

  final LinuxDesktop _desktop;
  final LaunchAlert _launch;

  /// Sounds once.
  final Future<void> Function() _ring;

  _Covering? _covering;

  /// The last alert that ended without an answer of the person.
  String? _unanswered;

  /// The number of the notification of each alert, or null if it had none.
  final _notices = <String, Future<int?>>{};

  /// One at a time: throws a [StateError] while there is another.
  @override
  Future<AlertAnswer> cover(AlertContent content) async {
    if (_covering != null) throw StateError('an alert is on the screen');
    final covering = _covering = _Covering(content);
    covering.limit = Timer(_limit, () => _end(covering, AlertAnswer.timeout));
    covering.sound = _startSound();
    // It tells of the alert where that cannot appear, as over the lock screen.
    unawaited(_notify(content, stays: true, silent: true));
    unawaited(_coverMonitors(covering));
    final answer = await covering.answer.future;
    unawaited(clear(content.id));
    return answer;
  }

  Timer _startSound() {
    void ring() => unawaited(_ring().catchError((_) {}));
    ring();
    var rings = 1;
    return Timer.periodic(_ringEvery, (timer) {
      ring();
      if (++rings == _rings) timer.cancel();
    });
  }

  Future<void> _coverMonitors(_Covering covering) async {
    final count = await _desktop.monitorCount() ?? 0;
    await Future.wait([
      if (count < 1) _keepCovered(covering, null),
      for (var i = 0; i < count; i++) _keepCovered(covering, i),
    ]);
    _end(covering, AlertAnswer.failed);
  }

  /// Ends with the alert, or when its process dies too many times.
  Future<void> _keepCovered(_Covering covering, int? monitor) async {
    for (var launches = 0; launches <= _relaunches; launches++) {
      if (launches > 0) await Future<void>.delayed(_relaunchDelay);
      if (_covering != covering) return;
      final AlertAnswer? answer;
      try {
        final process = await _launch(monitor, covering.content);
        if (_covering != covering) return process.kill();
        covering.processes.add(process);
        answer = _answerOf(await process.exitCode);
        covering.processes.remove(process);
      } catch (_) {
        // The next one may start.
        continue;
      }
      if (answer != null) return _end(covering, answer);
    }
  }

  /// Takes everything away at once. Does nothing the second time.
  void _end(_Covering covering, AlertAnswer answer) {
    if (_covering != covering) return;
    _covering = null;
    covering.limit.cancel();
    covering.sound.cancel();
    for (final process in covering.processes) {
      process.kill();
    }
    if (answer case AlertAnswer.timeout || AlertAnswer.failed) {
      _unanswered = covering.content.id;
    }
    covering.answer.complete(answer);
  }

  /// The one of an alert that nobody answered stays until it is seen.
  @override
  Future<void> notify(AlertContent content) =>
      _notify(content, stays: content.id == _unanswered);

  Future<void> _notify(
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

  @override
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
    final covering = _covering;
    if (covering == null) return;
    _end(covering, AlertAnswer.failed);
    await clear(covering.content.id);
  }

  /// Ends the app for good, also with alerts on.
  Future<void> quit() async {
    try {
      await closeAll().timeout(const Duration(seconds: 2));
    } catch (_) {
      // The notification stays: the desktop does not answer.
    }
    await _desktop.quit();
  }
}
