import 'dart:async';
import 'dart:math';

import 'package:collection/collection.dart';

import '../data/routine_repository.dart';
import '../data/settings_repository.dart';
import '../domain/alert.dart';
import '../domain/routine.dart';
import '../domain/task.dart';
import 'alert_content.dart';
import 'alert_device.dart';
import 'alert_source.dart';

/// Waits for each alert while the app is open, shows it on the [AlertDevice]
/// and keeps what was answered.
///
/// It sleeps until the next one, and looks at the clock at least every minute,
/// because nobody tells when the clock is changed or the computer was asleep.
class AlertRunner {
  AlertRunner({
    required RoutineRepository routines,
    required this._settings,
    required this._device,
    required this._now,
    Random? random,
  }) {
    _source = AlertSource(
      routines: routines,
      settings: _settings,
      onChange: _check,
      random: random,
    );
  }

  static const _longestSleep = Duration(minutes: 1);

  final SettingsRepository _settings;
  final AlertDevice _device;
  final DateTime Function() _now;

  late final AlertSource _source;

  /// Whether a supervision is running: everything only notifies then.
  bool supervising = false;

  final _started = StreamController<Alert>.broadcast(sync: true);

  /// The alerts that the person answered by starting them, with their task as
  /// it is now. One that is not in the routine that plays any more comes without
  /// its supervision.
  Stream<Alert> get started => _started.stream;

  /// Null until it is read.
  AlertLog? _log;
  var _reading = false;

  var _planned = <Alert>[];

  /// The ids of those that wait for the screen, in order.
  final _waiting = <String>{};

  /// The id of the one on the screen.
  String? _covering;

  /// The last message of each task, by its id.
  final _lastMessages = <String, String>{};

  Timer? _timer;
  var _stopped = false;

  void start() {
    _source.start();
    _check();
  }

  /// Takes away what is on the screen. After this, nothing is shown, written
  /// or emitted.
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    _timer?.cancel();
    _source.stop();
    unawaited(_started.close());
    await _safely(_device.closeAll);
  }

  /// Shows what is due now, and sleeps until something else can be.
  void _check() {
    if (_stopped) return;
    _timer?.cancel();
    _timer = Timer(_longestSleep, _check);
    final log = _log;
    if (log == null) {
      unawaited(_readLog());
      return;
    }
    if (!_source.isRead) return;

    final now = _now();
    _planned = _source.plannedOn(now);
    if (_source.on) {
      for (final alert in dueAt(_planned, log, now)) {
        // It stays due until it is answered.
        if (alert.id == _covering) continue;
        if (supervising || alert.style == AlertStyle.notification) {
          _notify(alert, now);
        } else {
          _waiting.add(alert.id);
        }
      }
    } else {
      _waiting.clear();
    }
    _coverNext();

    final next = nextMoment(_planned, _log!, now)?.difference(now);
    if (next != null && next < _longestSleep) {
      _timer?.cancel();
      _timer = Timer(next, _check);
    }
  }

  Future<void> _readLog() async {
    if (_reading) return;
    _reading = true;
    try {
      _log = await _settings.alertLog();
    } catch (_) {
      // Read again at the next check: without it, an answered one would sound.
      return;
    } finally {
      _reading = false;
    }
    _check();
  }

  Alert? _plannedAs(String id) => _planned.firstWhereOrNull((a) => a.id == id);

  /// Covers the screen with the first one that waits, if none is on it.
  void _coverNext() {
    while (_covering == null && _waiting.isNotEmpty) {
      final id = _waiting.first;
      _waiting.remove(id);
      final alert = _plannedAs(id);
      if (alert == null) continue;
      // Both can have changed while it waited.
      if (supervising || alert.style == AlertStyle.notification) {
        _notify(alert, _now());
      } else {
        unawaited(_cover(alert));
      }
    }
  }

  Future<void> _cover(Alert alert) async {
    _covering = alert.id;
    final content = _contentOf(
      alert,
      _now(),
      canSnooze: _log!.canSnooze(alert.id),
    );
    var answer = AlertAnswer.failed;
    await _safely(() async => answer = await _device.cover(content));
    if (_stopped) return;

    final now = _now();
    final log = _log!;
    // One that cannot be snoozed any more would stay due.
    final snoozes = answer == AlertAnswer.snooze && log.canSnooze(alert.id);
    _log = (snoozes ? log.snooze(alert.id, now) : log.answer(alert.id, now))
        .withoutOld(now);
    await _write();
    if (_stopped) return;

    _covering = null;
    switch (answer) {
      case AlertAnswer.timeout || AlertAnswer.failed:
        unawaited(_safely(() => _device.notify(content)));
      case AlertAnswer.start:
        _started.add(_asNow(alert));
      case AlertAnswer.snooze || AlertAnswer.skip:
    }
    _check();
  }

  /// [alert] with its task as it is now in the routine that plays, or with
  /// nothing to supervise when it is not there any more.
  Alert _asNow(Alert alert) {
    final entry = _source.entryAt(alert.entry.id, _now());
    return Alert(
      id: alert.id,
      at: alert.at,
      reason: alert.reason,
      entry:
          entry ??
          RoutineEntry(
            id: alert.entry.id,
            task: alert.entry.task.copyWith(clearSupervision: true),
          ),
    );
  }

  void _notify(Alert alert, DateTime now) {
    _waiting.remove(alert.id);
    final content = _contentOf(alert, now, canSnooze: false);
    _log = _log!.answer(alert.id, now).withoutOld(now);
    unawaited(_safely(() => _device.notify(content)));
    unawaited(_write());
  }

  AlertContent _contentOf(
    Alert alert,
    DateTime now, {
    required bool canSnooze,
  }) {
    final task = alert.entry.task.id;
    final content = _source.contentAt(
      alert,
      now,
      canSnooze: canSnooze,
      last: _lastMessages[task],
    );
    if (alert.reason == AlertReason.task) {
      _lastMessages[task] = content.message;
    }
    return content;
  }

  /// A log that cannot be written is still kept here, and written with the next
  /// answer.
  Future<void> _write() => _safely(() => _settings.setAlertLog(_log!));

  /// Neither the device nor the database ends the runner.
  Future<void> _safely(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }
}
