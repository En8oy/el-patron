import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:el_patron/device/supervision_device.dart';
import 'package:el_patron/device/system_device.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const channel = MethodChannel('dev.elpatron.app/supervision');
const players = MethodChannel('xyz.luan/audioplayers');
const allPlayers = MethodChannel('xyz.luan/audioplayers.global');

/// Gives every sound an address without writing it to a file.
class FakeCache extends AudioCache {
  @override
  Future<String> loadPath(String fileName) async => '/sounds/$fileName';
}

const notice = SupervisionNotice(
  title: '3 reps',
  text: 'Part 1 of 5',
  remaining: Duration(seconds: 12),
  paused: false,
  nextLabel: 'Done',
  pauseLabel: 'Pause',
  addLabel: '+1 minute',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// What was asked of Android, in order.
  late List<MethodCall> calls;

  /// What Android answers to each method.
  late Map<String, Future<Object?> Function()> answers;

  /// The sounds that are playing: each one ends with its function.
  late List<void Function()> sounding;
  late int stops;
  late SystemDevice device;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls = [];
    answers = {};
    sounding = [];
    stops = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answers[call.method]?.call();
    });

    AudioCache.instance = FakeCache();
    final events = <String, MockStreamHandlerEventSink>{};
    messenger
      ..setMockMethodCallHandler(allPlayers, (_) async => null)
      ..setMockMethodCallHandler(players, (call) async {
        final id = (call.arguments as Map)['playerId'] as String;
        switch (call.method) {
          case 'create':
            messenger.setMockStreamHandler(
              EventChannel('xyz.luan/audioplayers/events/$id'),
              MockStreamHandler.inline(
                onListen: (_, sink) => events[id] = sink,
              ),
            );
          case 'setSourceUrl':
            events[id]!.success({'event': 'audio.onPrepared', 'value': true});
          case 'stop':
            stops++;
          case 'resume':
            sounding.add(
              () => events[id]!.success({'event': 'audio.onComplete'}),
            );
        }
        return null;
      });
    device = SystemDevice();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    for (final each in [channel, players, allPlayers]) {
      messenger.setMockMethodCallHandler(each, null);
    }
  });

  List<String> methods() => [for (final call in calls) call.method];

  /// Plays Android calling the app.
  Future<void> fromAndroid(String method, Object? arguments) =>
      messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(method, arguments)),
        (_) {},
      );

  test('start waits for the answer to the question', () async {
    final asked = Completer<void>();
    answers['start'] = () => asked.future;
    var started = false;
    unawaited(device.start().then((_) => started = true));
    await pumpEventQueue();
    expect(methods(), ['start']);
    expect(calls.single.arguments, isNull);
    expect(started, isFalse);
    asked.complete();
    await pumpEventQueue();
    expect(started, isTrue);
  });

  test('start does not wait for a sound that never gets ready', () async {
    messenger.setMockMethodCallHandler(
      players,
      (_) => Completer<Object?>().future,
    );
    var started = false;
    unawaited(device.start().then((_) => started = true));
    await pumpEventQueue();
    expect(methods(), ['start']);
    expect(started, isTrue);
  });

  test('start works without sounds, and waits for the answer', () async {
    messenger.setMockMethodCallHandler(players, null);
    final asked = Completer<void>();
    answers['start'] = () => asked.future;
    var started = false;
    unawaited(device.start().then((_) => started = true));
    await pumpEventQueue();
    expect(started, isFalse);
    asked.complete();
    await pumpEventQueue();
    expect(started, isTrue);
  });

  test('canNotify is what Android says', () async {
    for (final can in [true, false]) {
      answers['canNotify'] = () async => can;
      expect(await device.canNotify, can);
    }
    expect(methods(), ['canNotify', 'canNotify']);
  });

  test('show sends the whole notice', () async {
    await device.show(notice);
    expect(calls.single.method, 'show');
    expect(calls.single.arguments, {
      'title': '3 reps',
      'text': 'Part 1 of 5',
      'remainingMs': 12000,
      'paused': false,
      'nextLabel': 'Done',
      'pauseLabel': 'Pause',
      'addLabel': '+1 minute',
    });
  });

  test('a button that would do nothing has no label', () async {
    await device.show(
      const SupervisionNotice(
        title: 'Rest',
        text: 'Next: 4 reps',
        remaining: Duration(milliseconds: -1500),
        paused: true,
        nextLabel: null,
        pauseLabel: 'Go on',
        addLabel: null,
      ),
    );
    expect(calls.single.arguments, {
      'title': 'Rest',
      'text': 'Next: 4 reps',
      'remainingMs': -1500,
      'paused': true,
      'nextLabel': null,
      'pauseLabel': 'Go on',
      'addLabel': null,
    });
  });

  test('what fails in Android reaches whoever called', () async {
    answers['show'] = () => throw PlatformException(code: 'service');
    await expectLater(device.show(notice), throwsA(isA<PlatformException>()));
  });

  for (final (cue, pattern) in [
    (Cue.countdown, [0, 80]),
    (Cue.partStarts, [0, 500]),
    (Cue.restStarts, [0, 250, 150, 250]),
    (Cue.insists, [0, 900]),
    (Cue.finished, [0, 300, 150, 300, 150, 300]),
    (Cue.alert, [0, 900]),
  ]) {
    test('${cue.name} vibrates and sounds', () async {
      unawaited(device.play(cue));
      // At once, without waiting for the sound.
      await Future<void>.value();
      expect(calls.single.method, 'vibrate');
      expect(calls.single.arguments, {'pattern': pattern});
      await pumpEventQueue();
      expect(sounding, hasLength(1));
    });
  }

  test('hush stops a sound, and nothing if it never sounded', () async {
    await device.hush(Cue.alert);
    expect(stops, 0);
    await device.play(Cue.alert);
    final before = stops;
    await device.hush(Cue.alert);
    expect(stops, before + 1);
  });

  test('it vibrates also when the sound fails', () async {
    messenger.setMockMethodCallHandler(players, null);
    await expectLater(device.play(Cue.partStarts), throwsA(anything));
    expect(methods(), ['vibrate']);
  });

  test('stop waits for the last sound, and the next start for stop', () async {
    unawaited(device.play(Cue.finished));
    unawaited(device.stop());
    unawaited(device.start());
    await pumpEventQueue();
    expect(methods(), ['vibrate']);
    sounding.single();
    await pumpEventQueue();
    expect(methods(), ['vibrate', 'stop', 'start']);
  });

  test('stop does not wait for a sound that failed', () async {
    messenger.setMockMethodCallHandler(players, null);
    unawaited(device.play(Cue.finished).catchError((_) {}));
    await device.stop();
    expect(methods(), ['vibrate', 'stop']);
  });

  test('stop does not wait for other sounds', () async {
    unawaited(device.play(Cue.partStarts));
    await device.stop();
    expect(methods(), ['vibrate', 'stop']);
  });

  test('the buttons and the lock reach their streams', () async {
    final actions = <DeviceAction>[];
    final locks = <bool>[];
    device.actions.listen(actions.add);
    device.locked.listen(locks.add);
    // The state at the start comes before the answer.
    answers['start'] = () async {
      await fromAndroid('locked', false);
      return null;
    };
    await device.start();
    await pumpEventQueue();
    expect(locks, [false]);

    for (final name in ['next', 'pauseOrResume', 'addMinute']) {
      await fromAndroid('action', name);
    }
    await fromAndroid('locked', true);
    await pumpEventQueue();
    expect(actions, DeviceAction.values);
    expect(locks, [false, true]);
  });

  test('an unknown action is ignored', () async {
    final actions = <DeviceAction>[];
    device.actions.listen(actions.add);
    await device.start();
    await fromAndroid('action', 'explode');
    await fromAndroid('action', null);
    await fromAndroid('explode', null);
    await fromAndroid('action', 'next');
    await pumpEventQueue();
    expect(actions, [DeviceAction.next]);
  });

  for (final platform in [TargetPlatform.linux, TargetPlatform.windows]) {
    test('on ${platform.name} it sounds and sends nothing', () async {
      debugDefaultTargetPlatformOverride = platform;
      await device.start();
      expect(await device.canNotify, isTrue);
      await device.show(notice);
      await device.play(Cue.countdown);
      await device.stop();
      expect(sounding, hasLength(1));
      expect(calls, isEmpty);
    });
  }
}
