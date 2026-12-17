import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'supervision_device.dart';

/// The sounds and the screen of the system. The notification is not here yet:
/// its methods do nothing.
class SystemDevice implements SupervisionDevice {
  SystemDevice();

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
  };

  /// Asks Android for focus that lets the music go on, only quieter, and
  /// gives it back when the sound ends. That happens in the media player mode,
  /// the default: it reports the end of the sound and stops itself, which
  /// abandons the focus. The low latency mode never reports it, so the music
  /// would stay quiet. The other platforms have no such context.
  static AudioContext? get _context =>
      defaultTargetPlatform == TargetPlatform.android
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
  Future<void> start() => _player(Cue.countdown).then((_) {});

  @override
  Future<bool> get canNotify async => true;

  @override
  Future<void> play(Cue cue) async {
    final player = await _player(cue);
    // The same cue again starts over; another one may sound over it.
    await player.stop();
    await player.resume();
  }

  @override
  Future<void> keepScreenOn(bool on) => WakelockPlus.toggle(enable: on);

  @override
  Future<void> show(SupervisionNotice notice) async {}

  /// Does not stop the players: the last sound, "finished", is still playing.
  @override
  Future<void> stop() async {}

  @override
  Stream<DeviceAction> get actions => const Stream.empty();

  @override
  Stream<bool> get locked => const Stream.empty();
}
