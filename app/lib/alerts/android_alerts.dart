import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../data/routine_repository.dart';
import '../data/settings_repository.dart';
import '../domain/alert.dart';
import '../domain/routine.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import 'alert_content.dart';
import 'alert_options.dart';
import 'alert_source.dart';

/// An alert that Android shows by itself when its time comes.
class ScheduledAlert {
  const ScheduledAlert({
    required this.content,
    required this.style,
    this.taskId,
    this.supervisedEntryId,
    this.laterMessages = const [],
  });

  /// What it shows on time. Android decides again whether it can be snoozed.
  final AlertContent content;
  final AlertStyle style;

  /// The task whose message it says, if it says one.
  final String? taskId;

  /// The entry whose supervision starts with it, if there is one.
  final String? supervisedEntryId;

  /// What it says instead of its message when it is late: one for each minute,
  /// from none on. The last one is also for later.
  final List<String> laterMessages;

  /// Its local date and time: it follows the clock of the phone, also when the
  /// time zone changes.
  DateTime get at => content.at;
}

/// The alarms of Android, which AlertChannel.kt looks after. They sound with
/// the app closed.
class AndroidAlerts implements AlertPermissions {
  AndroidAlerts() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'opened') _opened.add(null);
    });
  }

  static const _channel = MethodChannel('dev.elpatron.app/alerts');

  /// Android waits it, so that a trial comes also with the app swiped away.
  static const _trialDelay = trialWait;

  final _opened = StreamController<void>.broadcast();

  /// When there is something for [takeOpened].
  Stream<void> get opened => _opened.stream;

  /// What the person touched to come here, once: the id of the entry whose
  /// supervision starts, or an empty one for Today. Null when there is nothing.
  Future<String?> takeOpened() => _channel.invokeMethod<String>('takeOpened');

  /// Changes all that was planned for [alerts], sorted by time. What was
  /// answered or snoozed is kept for those that were there before.
  Future<void> replaceAll(List<ScheduledAlert> alerts) =>
      _channel.invokeMethod('replaceAll', {
        'alerts': [
          for (final alert in alerts)
            {
              'id': alert.content.id,
              'localMs': _localMs(alert.at),
              'second': _isSecond(alert.at),
              'covers': alert.style == AlertStyle.fullScreen,
              'task': alert.taskId,
              'supervises': alert.supervisedEntryId,
              'content': alert.content.toJson(),
              'later': alert.laterMessages,
            },
        ],
        if (alerts.isNotEmpty) 'channels': _channels(alerts.first.content),
      });

  /// Nothing else sounds, and what is on the screen goes away.
  Future<void> clearAll() => _channel.invokeMethod('clearAll');

  /// What each task showed the last time, by its id.
  Future<Map<String, AlertContent>> lastContents() async {
    final sent = await _channel.invokeMapMethod<String, String>('lastContents');
    final contents = <String, AlertContent>{};
    for (final MapEntry(key: task, value: content) in {...?sent}.entries) {
      try {
        contents[task] = AlertContent.fromJson(content);
      } on FormatException {
        // From another version: as if it had shown nothing.
      }
    }
    return contents;
  }

  /// Shows [content] as an alarm, also if the app is closed meanwhile. Throws a
  /// [StateError] while another alert is on the screen.
  Future<bool> trial(AlertContent content) async {
    try {
      await _channel.invokeMethod<void>('tryIn', {
        'delayMs': _trialDelay.inMilliseconds,
        'content': content.toJson(),
        'channels': _channels(content),
      });
    } on PlatformException catch (failure) {
      if (failure.code == 'showing') {
        throw StateError('an alert is on the screen');
      }
      rethrow;
    }
    // False would name the packages that play sounds on Linux.
    return true;
  }

  @override
  Future<List<AlertPermission>> missing() async {
    final names = await _channel.invokeListMethod<String>('missing');
    return [
      for (final permission in AlertPermission.values)
        if (names?.contains(permission.name) ?? false) permission,
    ];
  }

  @override
  Future<void> open(AlertPermission p) => _channel.invokeMethod('open', p.name);

  /// The date and time of the clock, as if it was in UTC: a number without a
  /// zone.
  static int _localMs(DateTime at) => DateTime.utc(
    at.year,
    at.month,
    at.day,
    at.hour,
    at.minute,
    at.second,
  ).millisecondsSinceEpoch;

  /// Whether the clock shows [at] for the second time, in an hour that it
  /// repeats: a [DateTime] made of parts is the first one.
  static bool _isSecond(DateTime at) => at.isAfter(
    DateTime(at.year, at.month, at.day, at.hour, at.minute, at.second, 999),
  );

  /// The names of the kinds of notifications, in the language of [content].
  static Map<String, String> _channels(AlertContent content) {
    final texts = lookupAppTexts(Locale(content.language.code));
    return {
      'alarm': texts.alertsChannel,
      'again': texts.alertsAgainChannel,
      'notice': texts.noticesChannel,
    };
  }
}

/// Gives Android the alerts of the next days while the app is open, and again
/// whenever something that they are made from changes.
class AlertPlanner with WidgetsBindingObserver {
  AlertPlanner({
    required RoutineRepository routines,
    required SettingsRepository settings,
    required this._alerts,
    required this._now,
    Random? random,
  }) {
    _source = AlertSource(
      routines: routines,
      settings: settings,
      onChange: _onChange,
      random: random,
    );
  }

  /// Several changes come together.
  static const _settle = Duration(seconds: 1);
  static const _retryAfter = Duration(minutes: 1);

  /// How much of the plan is left when Android asks to open the app.
  static const _renewBefore = Duration(days: 2);

  final AndroidAlerts _alerts;
  final DateTime Function() _now;
  late final AlertSource _source;

  final _started = StreamController<RoutineEntry?>.broadcast(sync: true);

  /// What the person touched, once the routines are read: the entry whose
  /// supervision starts, as it is now, or null to go to Today.
  Stream<RoutineEntry?> get opened => _started.stream;

  StreamSubscription<void>? _touched;

  /// What was touched and waits for the routines.
  String? _toOpen;

  /// Runs until the next time that the alerts are sent.
  Timer? _timer;

  /// Whether [_timer] is the short one.
  var _settling = false;

  /// Whether Android has nothing planned because alerts are off.
  var _cleared = false;
  var _stopped = false;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _touched = _alerts.opened.listen((_) => unawaited(_takeOpened()));
    unawaited(_takeOpened());
    _source.start();
  }

  /// Takes every alert away from Android: whoever they are for is leaving.
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _source.stop();
    unawaited(_touched?.cancel());
    unawaited(_started.close());
    try {
      await _alerts.clearAll();
    } catch (_) {
      // Android forgets them also when it cannot write that.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Time went by, and the clock or the look of the system may be others.
    if (state == AppLifecycleState.resumed) _sendSoon();
  }

  void _onChange() {
    if (_stopped) return;
    _tellOpened();
    _sendSoon();
  }

  void _sendSoon() {
    if (_settling) return;
    _settling = true;
    _timer?.cancel();
    _timer = Timer(_settle, () => unawaited(_send()));
  }

  Future<void> _send() async {
    _settling = false;
    if (!_source.isRead) return;
    try {
      if (!_source.on) {
        if (!_cleared) await _alerts.clearAll();
        _cleared = true;
        return;
      }
      final last = await _alerts.lastContents();
      // Turning them off meanwhile brings another send.
      if (_stopped || !_source.on) return;
      _cleared = false;
      await _alerts.replaceAll(_plan(last));
    } catch (_) {
      if (_stopped || _settling) return;
      _timer?.cancel();
      _timer = Timer(_retryAfter, () => unawaited(_send()));
    }
  }

  /// What each alert shows at its own time. [last] has what each task showed
  /// the last time.
  List<ScheduledAlert> _plan(Map<String, AlertContent> last) {
    final now = _now();
    final alerts = _source.alertsAround(now);
    final messages = {
      for (final MapEntry(:key, :value) in last.entries) key: value.message,
    };

    ScheduledAlert scheduled(Alert alert) {
      final Alert(:at, :entry, :style, :reason) = alert;
      final task = reason == AlertReason.task ? entry.task : null;
      final shown = last[task?.id];
      var content = _source.contentAt(
        alert,
        at,
        canSnooze: style == AlertStyle.fullScreen,
        // The system may be another by then.
        brightness: _source.chosenBrightness,
        last: messages[task?.id],
      );
      if (shown?.id == alert.id && shown!.language == content.language) {
        // It may come back.
        content = content.saying(shown.message);
      }
      // Those that were shown before the last one, or never will be, do not
      // count.
      if (task != null &&
          at.isAfter(now.subtract(lateLimit)) &&
          (shown == null || at.isAfter(shown.at))) {
        messages[task.id] = content.message;
      }
      return ScheduledAlert(
        content: content,
        style: style,
        taskId: task?.id,
        supervisedEntryId: task?.supervision == null ? null : entry.id,
        laterMessages: reason == AlertReason.reminder ? _countdown(alert) : [],
      );
    }

    return [
      for (final alert in alerts) scheduled(alert),
      ?_renewal(now, alerts),
    ];
  }

  /// What the warning [alert] says each minute, until there are none left or it
  /// is too late to show it.
  List<String> _countdown(Alert alert) {
    final minutes = min(
      alert.entry.baseSchedule?.reminderMinutes ?? 0,
      lateLimit.inMinutes,
    );
    return [
      for (var late = 0; late <= minutes; late++)
        _source
            .contentAt(
              alert,
              alert.at.add(Duration(minutes: late)),
              canSnooze: false,
              brightness: null,
            )
            .message,
    ];
  }

  /// Asks to open the app before the plan runs out. Null when there is nothing
  /// to go on with.
  ScheduledAlert? _renewal(DateTime now, List<Alert> alerts) {
    final end = now.add(AlertSource.ahead);
    if (alerts.isEmpty || !_source.playsAt(end)) return null;
    final at = end.subtract(_renewBefore);
    final texts = _source.texts;
    return ScheduledAlert(
      content: AlertContent(
        id: 'renew ${at.toIso8601String()}',
        at: at,
        title: texts.renewTitle,
        message: texts.renewMessage,
        canSnooze: false,
        language: languageOf(texts),
        look: _source.look,
        brightness: _source.chosenBrightness,
      ),
      style: AlertStyle.notification,
    );
  }

  Future<void> _takeOpened() async {
    try {
      _toOpen = await _alerts.takeOpened() ?? _toOpen;
    } catch (_) {
      // The app is open anyway.
    }
    if (!_stopped) _tellOpened();
  }

  void _tellOpened() {
    final id = _toOpen;
    if (id == null || !_source.isRead) return;
    _toOpen = null;
    _started.add(id.isEmpty ? null : _source.entryAt(id, _now()));
  }
}
