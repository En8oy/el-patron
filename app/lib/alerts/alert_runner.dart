import 'dart:async';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';

import '../data/routine_repository.dart';
import '../data/settings_repository.dart';
import '../domain/activation.dart';
import '../domain/alert.dart';
import '../domain/appearance.dart';
import '../domain/language.dart';
import '../domain/look.dart';
import '../domain/playing.dart';
import '../domain/routine.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import 'alert_content.dart';
import 'alert_device.dart';

/// Waits for each alert while the app is open, shows it on the [AlertDevice]
/// and keeps what was answered.
///
/// It sleeps until the next one, and looks at the clock at least every minute,
/// because nobody tells when the clock is changed or the computer was asleep.
class AlertRunner {
  AlertRunner({
    required this._routines,
    required this._settings,
    required this._device,
    required this._now,
    this._random,
  });

  static const _longestSleep = Duration(minutes: 1);

  /// Snoozed and late alerts need the past ones.
  static const _before = Duration(days: 2);
  static const _after = Duration(days: 14);

  final RoutineRepository _routines;
  final SettingsRepository _settings;
  final AlertDevice _device;
  final DateTime Function() _now;

  /// Chooses the messages.
  final Random? _random;

  /// Whether a supervision is open: everything only notifies then.
  bool supervising = false;

  final _started = StreamController<Alert>.broadcast(sync: true);

  /// The alerts that the person answered by starting them, with their task as
  /// it is now. One that is not in the routine that plays any more comes without
  /// its supervision.
  Stream<Alert> get started => _started.stream;

  final _changes = <StreamSubscription<Object?>>{};

  /// Listens again to what failed to be read. A stream of the database does not
  /// read again by itself until its tables change.
  final _failed = <void Function()>[];
  Timer? _retry;

  /// How many of the things watched have not been heard from yet.
  var _unheard = 0;

  List<Routine>? _allRoutines;
  List<Activation>? _history;

  /// Null until it is read: nothing is shown before, to nobody who turned
  /// alerts off.
  bool? _on;

  // What could not be read is as if nothing was chosen.
  AppLanguage? _language;
  Appearance? _appearance;
  var _look = const Look();

  /// Null until it is read.
  AlertLog? _log;
  var _reading = false;

  var _planned = <Alert>[];

  /// The day and zone that [_planned] was made in; null to make it again.
  (int, int, int, Duration)? _plannedFor;

  /// The ids of those that wait for the screen, in order.
  final _waiting = <String>{};

  /// The id of the one on the screen.
  String? _covering;

  /// The last message of each task, by its id.
  final _lastMessages = <String, String>{};

  Timer? _timer;
  var _stopped = false;

  void start() {
    _listen(_routines.watchAll, (routines) {
      _allRoutines = routines;
      _plannedFor = null;
    });
    _listen(_routines.watchActivations, (history) {
      _history = history;
      _plannedFor = null;
    });
    _listen(_settings.watchAlertsOn, (on) => _on = on);
    _listen(_settings.watchLanguage, (language) => _language = language);
    _listen(_settings.watchAppearance, (chosen) => _appearance = chosen);
    _listen(_settings.watchLook, (look) => _look = look);
    _check();
  }

  /// Takes away what is on the screen. After this, nothing is shown, written
  /// or emitted.
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    _timer?.cancel();
    _retry?.cancel();
    for (final change in _changes) {
      unawaited(change.cancel());
    }
    unawaited(_started.close());
    await _safely(_device.closeAll);
  }

  void _listen<T>(Stream<T> Function() watch, void Function(T data) keep) {
    var heard = false;
    _unheard++;
    void check() {
      if (!heard) _unheard--;
      heard = true;
      _check();
    }

    void subscribe() {
      late final StreamSubscription<T> change;
      change = watch().listen(
        (data) {
          keep(data);
          check();
        },
        onError: (Object _) {
          _changes.remove(change);
          unawaited(change.cancel());
          // Not at once: it would fail again and again.
          _failed.add(subscribe);
          _retry ??= Timer(_longestSleep, _listenAgain);
          check();
        },
      );
      _changes.add(change);
    }

    subscribe();
  }

  void _listenAgain() {
    _retry = null;
    final failed = [..._failed];
    _failed.clear();
    for (final subscribe in failed) {
      subscribe();
    }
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
    final routines = _allRoutines;
    final history = _history;
    final on = _on;
    if (_unheard > 0 || routines == null || history == null || on == null) {
      return;
    }

    final now = _now();
    _plan(routines, history, now);
    if (on) {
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

  void _plan(List<Routine> routines, List<Activation> history, DateTime now) {
    final day = (now.year, now.month, now.day, now.timeZoneOffset);
    if (day == _plannedFor) return;
    _plannedFor = day;
    // Playing something else, or pausing, takes back what was still to be
    // answered.
    final chosen = activeAt(history, now);
    bool takenBack(Alert alert) =>
        chosen != null &&
        chosen.startedAt.isAfter(alert.at) &&
        !routines.any(
          (r) =>
              r.id == chosen.routineId &&
              r.entries.any((e) => e.id == alert.entry.id),
        );
    _planned = [
      for (final alert in alertsBetween(
        history,
        routines,
        now.subtract(_before),
        now.add(_after),
      ))
        if (!takenBack(alert)) alert,
    ];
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
    final playing = playingAt(_history!, _allRoutines!, _now());
    final entry = playing?.routine.entries.firstWhereOrNull(
      (e) => e.id == alert.entry.id,
    );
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
    final system = WidgetsBinding.instance.platformDispatcher;
    final locale = _language == null
        ? basicLocaleListResolution(system.locales, [
            for (final language in AppLanguage.values) Locale(language.code),
          ])
        : Locale(_language!.code);
    final task = alert.entry.task.id;
    final content = contentOf(
      alert,
      texts: lookupAppTexts(locale),
      now: now,
      canSnooze: canSnooze,
      look: _look,
      brightness: switch (_appearance) {
        null => system.platformBrightness,
        Appearance.light => Brightness.light,
        Appearance.dark => Brightness.dark,
      },
      last: _lastMessages[task],
      random: _random,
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
