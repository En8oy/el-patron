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
import '../l10n/texts.dart';
import 'alert_content.dart';

/// What alerts are made from: the routines, what plays, and the choices of this
/// device. It listens to all of them, and again to what failed to be read.
class AlertSource {
  AlertSource({
    required this._routines,
    required this._settings,
    required this._onChange,
    this._random,
  });

  /// Snoozed and late alerts need the past ones.
  static const _before = Duration(days: 2);

  /// How far ahead alerts are planned.
  static const ahead = Duration(days: 14);

  static const _retryAfter = Duration(minutes: 1);

  final RoutineRepository _routines;
  final SettingsRepository _settings;

  /// Called when something was read, or failed to be.
  final void Function() _onChange;

  /// Chooses the messages.
  final Random? _random;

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

  var _planned = <Alert>[];

  /// The day and zone that [_planned] was made in; null to make it again.
  (int, int, int, Duration)? _plannedFor;

  /// Whether there is all that alerts need. Nothing below works before.
  bool get isRead =>
      _unheard == 0 && _allRoutines != null && _history != null && _on != null;

  /// Whether alerts are on in this device.
  bool get on => _on!;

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
  }

  void stop() {
    _retry?.cancel();
    for (final change in _changes) {
      unawaited(change.cancel());
    }
  }

  void _listen<T>(Stream<T> Function() watch, void Function(T data) keep) {
    var heard = false;
    _unheard++;
    void tell() {
      if (!heard) _unheard--;
      heard = true;
      _onChange();
    }

    void subscribe() {
      late final StreamSubscription<T> change;
      change = watch().listen(
        (data) {
          keep(data);
          tell();
        },
        onError: (Object _) {
          _changes.remove(change);
          unawaited(change.cancel());
          // Not at once: it would fail again and again.
          _failed.add(subscribe);
          _retry ??= Timer(_retryAfter, _listenAgain);
          tell();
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

  /// The alerts around the day of [now], made once a day while nothing changes.
  List<Alert> plannedOn(DateTime now) {
    final day = (now.year, now.month, now.day, now.timeZoneOffset);
    if (day != _plannedFor) {
      _plannedFor = day;
      _planned = alertsAround(now);
    }
    return _planned;
  }

  /// The alerts from a little before [now] to [ahead] of it, without those that
  /// were taken back.
  List<Alert> alertsAround(DateTime now) {
    final routines = _allRoutines!;
    // Playing something else, or pausing, takes back what was still to be
    // answered.
    final chosen = activeAt(_history!, now);
    bool takenBack(Alert alert) =>
        chosen != null &&
        chosen.startedAt.isAfter(alert.at) &&
        !routines.any(
          (r) =>
              r.id == chosen.routineId &&
              r.entries.any((e) => e.id == alert.entry.id),
        );
    return [
      for (final alert in alertsBetween(
        _history!,
        routines,
        now.subtract(_before),
        now.add(ahead),
      ))
        if (!takenBack(alert)) alert,
    ];
  }

  /// Whether a routine plays at [time], as far as is known now.
  bool playsAt(DateTime time) =>
      playingAt(_history!, _allRoutines!, time) != null;

  /// The entry [id] as it is in the routine that plays at [now], or null when
  /// it is not there.
  RoutineEntry? entryAt(String id, DateTime now) => playingAt(
    _history!,
    _allRoutines!,
    now,
  )?.routine.entries.firstWhereOrNull((e) => e.id == id);

  /// The texts in the language chosen, or in that of the system.
  AppTexts get texts => lookupAppTexts(
    _language == null
        ? basicLocaleListResolution(
            WidgetsBinding.instance.platformDispatcher.locales,
            [for (final language in AppLanguage.values) Locale(language.code)],
          )
        : Locale(_language!.code),
  );

  Look get look => _look;

  /// The one chosen, or null to follow the system.
  Brightness? get chosenBrightness => switch (_appearance) {
    null => null,
    Appearance.light => Brightness.light,
    Appearance.dark => Brightness.dark,
  };

  /// The one chosen, or that of the system now.
  Brightness get brightnessNow =>
      chosenBrightness ??
      WidgetsBinding.instance.platformDispatcher.platformBrightness;

  /// What [alert] shows at [now]. See [contentOf].
  AlertContent contentAt(
    Alert alert,
    DateTime now, {
    required bool canSnooze,
    required Brightness? brightness,
    String? last,
  }) => contentOf(
    alert,
    texts: texts,
    now: now,
    canSnooze: canSnooze,
    look: look,
    brightness: brightness,
    last: last,
    random: _random,
  );
}
