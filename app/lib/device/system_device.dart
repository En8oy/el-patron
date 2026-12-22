import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'supervision_device.dart';

/// The sounds and the screen of the system, and on Android the notification,
/// the vibration and the lock, which SupervisionChannel.kt looks after.
class SystemDevice implements SupervisionDevice {
  SystemDevice();

  static const _channel = MethodChannel('dev.elpatron.app/supervision');

  static bool get _onAndroid => defaultTargetPlatform == TargetPlatform.android;

  final _actions = StreamController<DeviceAction>.broadcast();
  final _locked = StreamController<bool>.broadcast();

  /// Ends with the sound of the end, and never fails.
  Future<void> _lastSound = Future.value();

  /// Longer than any sound, for one that never says that it ended.
  static const _longestSound = Duration(seconds: 3);

  /// How each cue vibrates, in milliseconds: still, vibrating, still...
  static const _pulses = {
    Cue.countdown: [0, 80],
    Cue.partStarts: [0, 500],
    Cue.restStarts: [0, 250, 150, 250],
    Cue.insists: [0, 900],
    Cue.finished: [0, 300, 150, 300, 150, 300],
    Cue.alert: [0, 900],
  };

  /// One player per cue, made when the cue is first needed so that a
  /// supervision that never starts costs nothing. A future, so that two cues
  /// at once do not make it twice.
  final _players = <Cue, Future<AudioPlayer>>{};

  static const _files = {
    Cue.countdown: 'sounds/countdown.wav',
    Cue.partStarts: 'sounds/part.wav',
    Cue.restStarts: 'sounds/rest.wav',
    Cue.insists: 'sounds/insist.wav',
    Cue.finished: 'sounds/finished.wav',
    Cue.alert: 'sounds/alert.wav',
  };

  /// Asks Android for focus that lets the music go on, only quieter, and
  /// gives it back when the sound ends. That happens in the media player mode,
  /// the default: it reports the end of the sound and stops itself, which
  /// abandons the focus. The low latency mode never reports it, so the music
  /// would stay quiet. The other platforms have no such context.
  static AudioContext? get _context => _onAndroid
      ? AudioContext(
          android: const AudioContextAndroid(
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        )
      : null;

  Future<AudioPlayer> _player(Cue cue) => _players.putIfAbsent(cue, () async {
    final player = AudioPlayer();
    try {
      // Keeps the sound loaded after it ends, to play it again at once.
      await player.setReleaseMode(ReleaseMode.stop);
      if (_context case final context?) await player.setAudioContext(context);
      await player.setSourceAsset(_files[cue]!);
      return player;
    } catch (_) {
      // A failure is not kept: the next cue tries again.
      _players.remove(cue);
      unawaited(player.dispose().catchError((_) {}));
      rethrow;
    }
  });

  @override
  Future<void> start() async {
    // The stop of the supervision before has to come first.
    await _lastSound;
    if (_onAndroid) _channel.setMethodCallHandler(_fromAndroid);
    // Loads meanwhile. It may take long or fail, and the start never waits for
    // a sound.
    unawaited(_player(Cue.countdown).then<void>((_) {}, onError: (_) {}));
    await _toAndroid<void>('start');
  }

  @override
  Future<bool> get canNotify async =>
      await _toAndroid<bool>('canNotify') ?? true;

  @override
  Future<void> play(Cue cue) async {
    // First, because it does not wait for the sound to load.
    final pulses = _toAndroid<void>('vibrate', {'pattern': _pulses[cue]});
    final sound = _sound(cue);
    if (cue == Cue.finished) {
      _lastSound = sound.timeout(_longestSound).catchError((_) {});
    }
    await Future.wait([pulses, sound]);
  }

  /// Cuts the sound of [cue] short.
  Future<void> hush(Cue cue) async => (await _players[cue])?.stop();

  /// Ends when the sound starts, or when it ends if it is the last one.
  Future<void> _sound(Cue cue) async {
    final player = await _player(cue);
    // The same cue again starts over; another one may sound over it.
    await player.stop();
    await Future.wait([
      if (cue == Cue.finished) player.onPlayerComplete.first,
      player.resume(),
    ]);
  }

  @override
  Future<void> keepScreenOn(bool on) => WakelockPlus.toggle(enable: on);

  @override
  Future<void> show(SupervisionNotice notice) => _toAndroid('show', {
    'title': notice.title,
    'text': notice.text,
    'remainingMs': notice.remaining.inMilliseconds,
    'paused': notice.paused,
    'nextLabel': notice.nextLabel,
    'pauseLabel': notice.pauseLabel,
    'addLabel': notice.addLabel,
  });

  /// Waits for the last sound, "finished": from the background, Android only
  /// lets an app sound while its service runs.
  @override
  Future<void> stop() async {
    await _lastSound;
    await _toAndroid<void>('stop');
  }

  @override
  Stream<DeviceAction> get actions => _actions.stream;

  @override
  Stream<bool> get locked => _locked.stream;

  /// Null in the other systems, which have none of this.
  Future<T?> _toAndroid<T>(String method, [Object? arguments]) async =>
      _onAndroid ? _channel.invokeMethod<T>(method, arguments) : null;

  Future<void> _fromAndroid(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      case ('action', final String name):
        final action = DeviceAction.values.asNameMap()[name];
        if (action != null) _actions.add(action);
      case ('locked', final bool locked):
        _locked.add(locked);
    }
  }
}
