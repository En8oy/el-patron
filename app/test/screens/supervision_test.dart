import 'dart:async';

import 'package:el_patron/components/boss.dart';
import 'package:el_patron/components/boss_lines.dart';
import 'package:el_patron/device/supervision_device.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/supervision_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';

/// Keeps what it is asked for, in order.
class RecordingDevice implements SupervisionDevice {
  RecordingDevice({this.notifies = true, this.starting});

  final bool notifies;

  /// When set, [start] ends with it, as when it asks for permission.
  final Future<void>? starting;

  /// When set, what [show] and [keepScreenOn] end with.
  Future<void> Function()? showing;
  Future<void> Function()? screen;

  final calls = <String>[];
  final cues = <Cue>[];
  final notices = <SupervisionNotice>[];
  final touches = StreamController<DeviceAction>.broadcast(sync: true);
  final locks = StreamController<bool>.broadcast(sync: true);

  @override
  Future<void> start() async {
    calls.add('start');
    await starting;
  }

  @override
  Future<bool> get canNotify async => notifies;

  @override
  Future<void> play(Cue cue) async {
    calls.add('play ${cue.name}');
    cues.add(cue);
  }

  @override
  Future<void> keepScreenOn(bool on) async {
    calls.add(on ? 'screen on' : 'screen off');
    await screen?.call();
  }

  @override
  Future<void> show(SupervisionNotice notice) async {
    calls.add('show');
    notices.add(notice);
    await showing?.call();
  }

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Stream<DeviceAction> get actions => touches.stream;

  @override
  Stream<bool> get locked => locks.stream;
}

/// Fails at everything, some of it before there is a future.
class BrokenDevice implements SupervisionDevice {
  @override
  Future<void> start() => throw StateError('start');
  @override
  Future<bool> get canNotify => throw StateError('canNotify');
  @override
  Future<void> play(Cue cue) async => throw StateError('play');
  @override
  Future<void> keepScreenOn(bool on) => throw StateError('keepScreenOn');
  @override
  Future<void> show(SupervisionNotice notice) async => throw StateError('show');
  @override
  Future<void> stop() => throw StateError('stop');
  @override
  Stream<DeviceAction> get actions => throw StateError('actions');
  @override
  Stream<bool> get locked => (StreamController<bool>(
    onCancel: () => Future.error(StateError('cancel')),
  )..addError(StateError('locked'))).stream;
}

/// 4 seconds for each repetition: 100 in all, and 60 of rest.
const ladder = Task(
  id: 'ladder',
  name: 'Ladder',
  type: TaskType.exercise,
  closing: Closing.optionalNote,
  supervision: Supervision(
    restSeconds: 15,
    parts: [
      Part(reps: 3, seconds: 12),
      Part(reps: 4, seconds: 16),
      Part(reps: 5, seconds: 20),
      Part(reps: 6, seconds: 24),
      Part(reps: 7, seconds: 28),
    ],
  ),
);

Task waiting(Task task) => task.copyWith(
  supervision: Supervision(
    parts: task.supervision!.parts,
    restSeconds: 15,
    whenTimeEnds: WhenTimeEnds.wait,
  ),
);

const second = Duration(seconds: 1);
const tick = Duration(milliseconds: 200);

void main() {
  setUpAll(loadTitleFont);

  late Duration now;
  late RecordingDevice device;
  setUp(() {
    now = Duration.zero;
    device = RecordingDevice();
  });

  /// Opens the page over one that says Home.
  Future<void> open(
    WidgetTester tester, {
    Task task = ladder,
    SupervisionDevice? on,
    Size size = const Size(390, 844),
    double textScale = 1,
    Locale locale = const Locale('en'),
  }) async {
    setView(tester, size: size, textScale: textScale);
    await tester.pumpWidget(
      DeviceScope(
        device: on ?? device,
        child: testApp(locale: locale, home: const Text('Home')),
      ),
    );
    unawaited(
      Navigator.push(
        tester.element(find.text('Home')),
        MaterialPageRoute<void>(
          builder: (_) => SupervisionScreen(task: task, elapsed: () => now),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Lets [time] pass, with a check every 200 ms as in the app.
  Future<void> wait(WidgetTester tester, Duration time) async {
    final end = now + time;
    while (now < end) {
      now += tick;
      await tester.pump(tick);
    }
  }

  /// Lets [time] pass while nothing runs, as in a phone that sleeps.
  Future<void> sleep(WidgetTester tester, Duration time) async {
    now += time;
    await tester.pump(tick);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pump();
  }

  void become(WidgetTester tester, AppLifecycleState state) =>
      tester.binding.handleAppLifecycleStateChanged(state);

  /// The line that El Patrón says now.
  String line(WidgetTester tester, [String language = 'en']) {
    final t = textsIn(language);
    return [for (final mood in BossMood.values) ...bossLines(mood, t)]
        .singleWhere((line) => find.text(line).evaluate().isNotEmpty);
  }

  Matcher linesOf(BossMood mood, [String language = 'en']) =>
      isIn(bossLines(mood, textsIn(language)));

  testWidgets('the ladder goes from start to end by itself', (tester) async {
    await open(tester);
    expect(find.text('Ladder'), findsOneWidget);
    expect(find.text('Get ready'), findsOneWidget);
    expect(find.text('0:05'), findsOneWidget);
    expect(find.text('Next: 3 reps'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
    expect(line(tester), linesOf(BossMood.start));

    final parts = ladder.supervision!.parts;
    final said = <String>[];
    await wait(tester, second * 5);
    for (final (i, part) in parts.indexed) {
      expect(find.text('Part ${i + 1} of 5'), findsOneWidget);
      expect(find.text('${part.reps} reps'), findsOneWidget);
      expect(find.text('0:${part.seconds}'), findsOneWidget);
      expect(line(tester), linesOf(BossMood.part));
      said.add(line(tester));
      await wait(tester, Duration(seconds: part.seconds!));
      if (i == parts.length - 1) break;

      expect(find.text('Rest'), findsOneWidget);
      expect(find.text('0:15'), findsOneWidget);
      expect(find.text('Next: ${parts[i + 1].reps} reps'), findsOneWidget);
      expect(line(tester), linesOf(BossMood.rest));
      await wait(tester, second * 15);
    }
    for (var i = 1; i < said.length; i++) {
      expect(said[i], isNot(said[i - 1]));
    }

    expect(find.text('5 of 5 parts'), findsOneWidget);
    expect(find.text('2:40'), findsOneWidget);
    expect(find.text('Out of the app'), findsNothing);
    expect(line(tester), linesOf(BossMood.end));

    // Each stage counts 3, 2, 1 and then says how it goes on.
    const count = [Cue.countdown, Cue.countdown, Cue.countdown];
    expect(device.cues, [
      ...count,
      for (var i = 0; i < 4; i++) ...[
        Cue.partStarts,
        ...count,
        Cue.restStarts,
        ...count,
      ],
      Cue.partStarts,
      ...count,
      Cue.finished,
    ]);
    expect(device.calls.sublist(device.calls.length - 3), [
      'play finished',
      'stop',
      'screen off',
    ]);

    // At the end it closes without asking.
    await wait(tester, second);
    await tap(tester, 'Close');
    await tester.pumpAndSettle();
    expect(find.byType(SupervisionScreen), findsNothing);
    expect(device.calls.where((call) => call == 'stop'), hasLength(1));
  });

  testWidgets('the 5 seconds begin when the device has started', (
    tester,
  ) async {
    final asked = Completer<void>();
    device = RecordingDevice(starting: asked.future);
    await open(tester);
    await wait(tester, second * 20);
    expect(find.text('Get ready'), findsOneWidget);
    expect(find.text('0:05'), findsOneWidget);
    expect(device.calls, ['start']);

    asked.completeError(Exception('refused'));
    await tester.pump();
    await wait(tester, second * 2);
    expect(find.text('0:03'), findsOneWidget);
    await wait(tester, second * 3);
    expect(find.text('Part 1 of 5'), findsOneWidget);
  });

  testWidgets('leaving while the device starts stops it again after', (
    tester,
  ) async {
    final asked = Completer<void>();
    device = RecordingDevice(starting: asked.future);
    await open(tester);
    await tap(tester, 'Leave');
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Leave').last);
    expect(find.text('Home'), findsOneWidget);
    asked.complete();
    await tester.pump();
    expect(device.calls.last, 'stop');
    expect(device.calls, isNot(contains('show')));
    expect(device.calls, isNot(contains('screen on')));
  });

  testWidgets('Done starts the rest, and only a later touch skips it', (
    tester,
  ) async {
    await open(tester);
    await wait(tester, second * 10);
    await tap(tester, 'Done');
    expect(find.text('Rest'), findsOneWidget);
    expect(device.cues.last, Cue.restStarts);

    await tap(tester, 'Skip rest');
    expect(find.text('Rest'), findsOneWidget);
    await wait(tester, const Duration(milliseconds: 400));
    await tap(tester, 'Skip rest');
    expect(find.text('Rest'), findsOneWidget);

    await wait(tester, tick);
    await tap(tester, 'Skip rest');
    expect(find.text('Part 2 of 5'), findsOneWidget);
    expect(device.cues.last, Cue.partStarts);
  });

  testWidgets('El Patrón doubts a part that ends too soon', (tester) async {
    await open(tester);
    await wait(tester, second * 8);
    await tap(tester, 'Done');
    expect(find.text('Rest'), findsOneWidget);
    expect(line(tester), linesOf(BossMood.hurry));
    // It is not a sound of its own.
    expect(device.cues.last, Cue.restStarts);
  });

  testWidgets('waiting, the time goes past 0:00 until Done', (tester) async {
    await open(tester, task: waiting(ladder));
    await wait(tester, second * 17);
    expect(find.text('0:00'), findsOneWidget);
    await wait(tester, second * 9);
    expect(find.text('+0:09'), findsOneWidget);
    expect(find.text('Part 1 of 5'), findsOneWidget);

    await wait(tester, second * 21);
    expect(device.cues.last, Cue.insists);
    final first = line(tester);
    expect(first, linesOf(BossMood.insist));
    await wait(tester, second * 30);
    expect(line(tester), linesOf(BossMood.insist));
    expect(line(tester), isNot(first));

    await tap(tester, '+1 minute');
    expect(find.text('1:00'), findsOneWidget);
    await tap(tester, 'Done');
    expect(find.text('Rest'), findsOneWidget);
  });

  testWidgets(
    'El Patrón loses his temper as he waits, and is proud at the end',
    (tester) async {
      BossTemper temper() => tester.widget<Boss>(find.byType(Boss)).temper;
      BossPose? pose() => tester.widget<Boss>(find.byType(Boss)).pose;

      const task = Task(
        id: 'one',
        name: 'One',
        type: TaskType.exercise,
        closing: Closing.optionalNote,
        supervision: Supervision(
          parts: [Part(reps: 3, seconds: 12)],
          whenTimeEnds: WhenTimeEnds.wait,
        ),
      );
      await open(tester, task: task);
      await wait(tester, second * 8);
      expect(temper(), BossTemper.watching);

      await tap(tester, 'Pause');
      expect(temper(), BossTemper.suspicious);
      await wait(tester, second);
      await tap(tester, 'Go on');
      expect(temper(), BossTemper.watching);

      await wait(tester, second * 45);
      expect(line(tester), linesOf(BossMood.insist));
      expect(temper(), BossTemper.angry);
      expect(pose(), BossPose.fist);
      await wait(tester, second * 40);
      expect(temper(), BossTemper.furious);

      await tap(tester, 'Done');
      expect(find.text('Finished'), findsOneWidget);
      expect(temper(), BossTemper.proud);
      expect(pose(), BossPose.hat);
    },
  );

  testWidgets('pause stops the time and lets the screen turn off', (
    tester,
  ) async {
    await open(tester);
    await wait(tester, second * 8);
    expect(device.calls, contains('screen on'));
    expect(device.calls, isNot(contains('screen off')));
    await tap(tester, 'Pause');
    expect(device.calls, contains('screen off'));
    expect(find.text('Pause'), findsNothing);
    expect(find.text('Done'), findsNothing);
    expect(find.text('+1 minute'), findsNothing);
    await wait(tester, second * 60);
    expect(find.text('0:09'), findsOneWidget);

    await tap(tester, 'Go on');
    expect(device.calls.where((call) => call == 'screen on'), hasLength(2));
    // Done is where Go on was: a double touch does not end the part.
    await tap(tester, 'Done');
    expect(find.text('Part 1 of 5'), findsOneWidget);
    await wait(tester, second);
    expect(find.text('0:08'), findsOneWidget);
  });

  testWidgets('a double touch on Pause does not undo it', (tester) async {
    await open(tester);
    await wait(tester, second * 8);
    await tap(tester, 'Pause');
    await tap(tester, 'Go on');
    expect(find.text('Go on'), findsOneWidget);
    await wait(tester, const Duration(milliseconds: 400));
    device.touches.add(DeviceAction.pauseOrResume);
    await tester.pump();
    expect(find.text('Go on'), findsOneWidget);
    await wait(tester, tick);
    await tap(tester, 'Go on');
    expect(find.text('Pause'), findsOneWidget);

    // The same from the notification, also right after the part started.
    device.touches
      ..add(DeviceAction.pauseOrResume)
      ..add(DeviceAction.pauseOrResume);
    await tester.pump();
    expect(find.text('Go on'), findsOneWidget);
    await wait(tester, second);
    device.touches.add(DeviceAction.pauseOrResume);
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
  });

  testWidgets('the 5 seconds can be paused', (tester) async {
    await open(tester);
    await wait(tester, second * 2);
    await tap(tester, 'Pause');
    await wait(tester, second * 20);
    expect(find.text('0:03'), findsOneWidget);
    await tap(tester, 'Go on');
    await wait(tester, second * 3);
    expect(find.text('Part 1 of 5'), findsOneWidget);
  });

  testWidgets('the buttons of the device do the same as those here', (
    tester,
  ) async {
    Future<void> touch(DeviceAction action) async {
      device.touches.add(action);
      await tester.pump();
    }

    await open(tester);
    await wait(tester, second * 8);
    await touch(DeviceAction.addMinute);
    expect(find.text('1:09'), findsOneWidget);
    await touch(DeviceAction.pauseOrResume);
    expect(find.text('Go on'), findsOneWidget);
    // While paused, there is no Done here either.
    await wait(tester, second);
    await touch(DeviceAction.next);
    expect(find.text('Part 1 of 5'), findsOneWidget);
    await touch(DeviceAction.pauseOrResume);
    expect(find.text('Pause'), findsOneWidget);
    await wait(tester, second);

    await touch(DeviceAction.next);
    expect(find.text('Rest'), findsOneWidget);
    await touch(DeviceAction.next);
    expect(find.text('Rest'), findsOneWidget);
    await wait(tester, const Duration(milliseconds: 600));
    await touch(DeviceAction.next);
    expect(find.text('Part 2 of 5'), findsOneWidget);
  });

  testWidgets('the notice changes with everything but the time', (
    tester,
  ) async {
    await open(tester);
    expect(
      device.notices.single,
      const SupervisionNotice(
        title: 'Get ready',
        text: 'Next: 3 reps',
        remaining: Duration(seconds: 5),
        paused: false,
        // They would do nothing yet.
        nextLabel: null,
        pauseLabel: 'Pause',
        addLabel: null,
      ),
    );
    await wait(tester, second * 8);
    expect(device.notices, hasLength(2));
    expect(device.notices.last.nextLabel, 'Done');
    expect(device.notices.last.addLabel, '+1 minute');
    expect(device.notices.last.title, '3 reps');
    expect(device.notices.last.text, 'Part 1 of 5');
    expect(device.notices.last.remaining, const Duration(seconds: 12));

    await tap(tester, '+1 minute');
    expect(device.notices, hasLength(3));
    expect(device.notices.last.remaining, const Duration(seconds: 69));
    await tap(tester, '+1 minute');
    expect(device.notices, hasLength(4));
    await tap(tester, 'Pause');
    expect(device.notices, hasLength(5));
    expect(device.notices.last.paused, isTrue);
    expect(device.notices.last.pauseLabel, 'Go on');
    expect(device.notices.last.nextLabel, isNull);
    expect(device.notices.last.addLabel, isNull);
    await wait(tester, second * 5);
    expect(device.notices, hasLength(5));
    await tap(tester, 'Go on');
    expect(device.notices, hasLength(6));

    await wait(tester, second);
    await tap(tester, 'Done');
    expect(device.notices, hasLength(7));
    expect(device.notices.last.title, 'Rest');
    expect(device.notices.last.text, 'Next: 4 reps');
    expect(device.notices.last.nextLabel, 'Skip rest');
  });

  testWidgets('waiting, one notice says that the time counts up from 0:00', (
    tester,
  ) async {
    await open(tester, task: waiting(ladder));
    await wait(tester, second * 16);
    expect(device.notices, hasLength(2));
    await wait(tester, second * 20);
    expect(device.notices, hasLength(3));
    expect(device.notices.last.title, '3 reps');
    expect(device.notices.last.remaining, Duration.zero);
    expect(device.notices.last.paused, isFalse);

    await tap(tester, '+1 minute');
    expect(device.notices, hasLength(4));
    expect(device.notices.last.remaining, const Duration(minutes: 1));
  });

  testWidgets('back after 10 minutes it is in the right part, with at most '
      'one cue', (tester) async {
    final long = ladder.copyWith(
      supervision: const Supervision(
        restSeconds: 60,
        parts: [
          Part(name: 'A', seconds: 240),
          Part(name: 'B', seconds: 240),
          Part(name: 'C', seconds: 240),
        ],
      ),
    );
    await open(tester, task: long);
    await wait(tester, second * 6);
    become(tester, AppLifecycleState.paused);
    final before = device.cues.length;
    now += const Duration(minutes: 10);
    become(tester, AppLifecycleState.resumed);
    await tester.pump();
    // 5 of ready, 240, 60, 240 and 60 end at 605.
    expect(find.text('Part 3 of 3'), findsOneWidget);
    expect(find.text('3:59'), findsOneWidget);
    expect(device.cues.length - before, lessThanOrEqualTo(1));
  });

  testWidgets('what happened over a second ago makes no sound', (tester) async {
    await open(tester);
    await wait(tester, second * 5);
    final before = device.cues.length;
    // The rest started 5 seconds ago.
    await sleep(tester, second * 17);
    expect(find.text('Rest'), findsOneWidget);
    expect(device.cues, hasLength(before));
  });

  testWidgets('hidden, where nothing is drawn, the sounds and notices go on', (
    tester,
  ) async {
    await open(tester);
    await wait(tester, second * 6);
    become(tester, AppLifecycleState.paused);
    expect(tester.binding.framesEnabled, isFalse);
    device.calls.clear();
    for (var i = 0; i < 60; i++) {
      now += tick;
      await tester.binding.delayed(tick);
    }
    expect(device.cues.last, Cue.restStarts);
    expect(device.notices.last.title, 'Rest');
    become(tester, AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Rest'), findsOneWidget);
  });

  testWidgets('a device that fails at everything stops nothing', (
    tester,
  ) async {
    await open(tester, on: BrokenDevice());
    await wait(tester, second * 170);
    expect(find.text('5 of 5 parts'), findsOneWidget);
    await tap(tester, 'Close');
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  group('what failed', () {
    Future<void> fail() async => throw StateError('not now');

    /// Out of the app in the first part, 6 seconds before it ends.
    Future<void> leaveInPart(WidgetTester tester) async {
      await open(tester);
      await wait(tester, second * 11);
      become(tester, AppLifecycleState.paused);
      device.notices.clear();
    }

    testWidgets('a notice is sent again when the app returns, not before', (
      tester,
    ) async {
      await leaveInPart(tester);
      device.showing = fail;
      await wait(tester, second * 10);
      expect(device.notices.map((notice) => notice.title), ['Rest']);

      // Still failing, it waits for the next time.
      become(tester, AppLifecycleState.resumed);
      await wait(tester, second);
      expect(device.notices, hasLength(2));
      become(tester, AppLifecycleState.paused);
      await wait(tester, second);

      device.notices.clear();
      device.showing = null;
      become(tester, AppLifecycleState.resumed);
      await wait(tester, second);
      expect(device.notices.single.title, 'Rest');
      expect(device.notices.single.remaining, second * 9);

      become(tester, AppLifecycleState.paused);
      become(tester, AppLifecycleState.resumed);
      await wait(tester, second);
      expect(device.notices, hasLength(1));
    });

    testWidgets('a notice that fails once the app is back is sent again', (
      tester,
    ) async {
      await leaveInPart(tester);
      final answer = Completer<void>();
      device.showing = () => answer.future;
      await wait(tester, second * 6);
      become(tester, AppLifecycleState.resumed);
      await wait(tester, second);
      expect(device.notices, hasLength(1));
      device.showing = fail;
      answer.completeError(StateError('late'));
      await wait(tester, second * 3);
      expect(device.notices, hasLength(2));
    });

    testWidgets('an old notice does not disturb a newer one that worked', (
      tester,
    ) async {
      await leaveInPart(tester);
      final answer = Completer<void>();
      device.showing = () => answer.future;
      await wait(tester, second * 7);
      device.showing = null;
      device.touches.add(DeviceAction.next);
      await wait(tester, second);
      expect(device.notices.map((notice) => notice.title), ['Rest', '4 reps']);
      answer.completeError(StateError('late'));
      await wait(tester, second);
      become(tester, AppLifecycleState.resumed);
      await wait(tester, second);
      expect(device.notices, hasLength(2));
    });

    testWidgets('the screen is asked again at the next change or return', (
      tester,
    ) async {
      List<String> asked() => [
        for (final call in device.calls)
          if (call.startsWith('screen')) call,
      ];

      device.screen = fail;
      await open(tester);
      await wait(tester, second * 4);
      expect(asked(), ['screen on']);
      await wait(tester, second * 3);
      expect(asked(), ['screen on', 'screen on']);

      await tap(tester, 'Pause');
      device.calls.clear();
      await wait(tester, second * 3);
      expect(asked(), isEmpty);
      device.screen = null;
      become(tester, AppLifecycleState.paused);
      become(tester, AppLifecycleState.resumed);
      await wait(tester, second * 3);
      expect(asked(), ['screen off']);
    });
  });

  testWidgets('says what will be missing without notifications', (
    tester,
  ) async {
    device = RecordingDevice(notifies: false);
    await open(tester);
    expect(find.textContaining('no notification'), findsOneWidget);
    await wait(tester, second * 5);
    expect(find.text('Part 1 of 5'), findsOneWidget);
  });

  testWidgets('with notifications it says nothing about them', (tester) async {
    await open(tester);
    expect(find.textContaining('no notification'), findsNothing);
  });

  group('leaving', () {
    testWidgets('Back pauses and asks; staying goes on', (tester) async {
      await open(tester);
      await wait(tester, second * 8);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ShadDialog), findsOneWidget);
      await wait(tester, second * 30);
      await tapOn(tester, find.text('Stay'));
      expect(find.text('0:09'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      await wait(tester, second);
      expect(find.text('0:08'), findsOneWidget);
      expect(device.calls, isNot(contains('stop')));
    });

    testWidgets('staying keeps the pause there was', (tester) async {
      await open(tester);
      await wait(tester, second * 8);
      await tap(tester, 'Pause');
      await tap(tester, 'Leave');
      await tester.pumpAndSettle();
      await tapOn(tester, find.text('Stay'));
      await wait(tester, second * 5);
      expect(find.text('0:09'), findsOneWidget);
      expect(find.text('Go on'), findsOneWidget);
    });

    testWidgets('leaving stops the device and lets the screen turn off', (
      tester,
    ) async {
      await open(tester);
      await wait(tester, second * 8);
      await tap(tester, 'Leave');
      await tester.pumpAndSettle();
      device.calls.clear();
      await tapOn(tester, find.text('Leave').last);
      expect(find.text('Home'), findsOneWidget);
      expect(find.byType(SupervisionScreen), findsNothing);
      expect(device.calls, ['stop', 'screen off']);
      now += const Duration(minutes: 5);
      await tester.pump(second);
      expect(device.calls, ['stop', 'screen off']);
    });

    testWidgets('a page that is taken away stops the device too', (
      tester,
    ) async {
      await open(tester);
      await wait(tester, second * 8);
      await tester.pumpWidget(const SizedBox());
      expect(device.calls.sublist(device.calls.length - 2), [
        'stop',
        'screen off',
      ]);
    });

    testWidgets('going on from the notification closes the question', (
      tester,
    ) async {
      await open(tester);
      await wait(tester, second * 8);
      await tap(tester, 'Leave');
      // It was for "Pause", which the notification said until now.
      device.touches.add(DeviceAction.pauseOrResume);
      await tester.pumpAndSettle();
      expect(find.byType(ShadDialog), findsOneWidget);

      await wait(tester, second);
      device.touches.add(DeviceAction.pauseOrResume);
      await tester.pumpAndSettle();
      expect(find.byType(ShadDialog), findsNothing);
      expect(find.text('Pause'), findsOneWidget);
      expect(device.calls, isNot(contains('stop')));
      await wait(tester, second * 170);
      expect(find.text('5 of 5 parts'), findsOneWidget);
    });

    testWidgets('a page taken away with the question open lets all go', (
      tester,
    ) async {
      await open(tester);
      await wait(tester, second * 8);
      await tap(tester, 'Leave');
      await tester.pumpAndSettle();
      expect(find.byType(ShadDialog), findsOneWidget);
      device.calls.clear();
      await tester.pumpWidget(const SizedBox());
      expect(device.calls, ['stop', 'screen off']);
      expect(device.touches.hasListener, isFalse);
      expect(device.locks.hasListener, isFalse);
      await wait(tester, second * 5);
      expect(device.calls, ['stop', 'screen off']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('at the end Back closes without asking', (tester) async {
      await open(tester);
      await wait(tester, second * 170);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
    });
  });

  group('time away', () {
    Future<void> finish(WidgetTester tester) => wait(tester, second * 170);

    testWidgets(
      'on a phone it is the time hidden in the parts, but not locked',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        await open(tester);
        await wait(tester, second * 6);
        // A dialog of the system does not hide the app.
        become(tester, AppLifecycleState.inactive);
        await wait(tester, second * 2);
        become(tester, AppLifecycleState.paused);
        device.calls.clear();
        await wait(tester, second * 3);
        device.locks.add(true);
        await wait(tester, second * 2);
        // The rest, which does not count, started at 17.
        device.locks.add(false);
        await wait(tester, second * 9);
        become(tester, AppLifecycleState.resumed);
        await finish(tester);
        expect(find.text('Out of the app'), findsOneWidget);
        // Until the lock at 11 since 8, and from 13 to 17.
        expect(find.text('0:07'), findsOneWidget);
      },
    );

    testWidgets(
      'a phone that is only locked was never away',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        await open(tester);
        await wait(tester, second * 6);
        for (final hiddenFirst in [true, false]) {
          void hide() => become(tester, AppLifecycleState.paused);
          void lock() => device.locks.add(true);
          hiddenFirst ? hide() : lock();
          await wait(tester, tick * 3);
          hiddenFirst ? lock() : hide();
          await wait(tester, second);

          void unlock() => device.locks.add(false);
          void show() => become(tester, AppLifecycleState.resumed);
          hiddenFirst ? unlock() : show();
          await wait(tester, tick * 3);
          hiddenFirst ? show() : unlock();
          await wait(tester, second);
        }
        await finish(tester);
        expect(find.text('5 of 5 parts'), findsOneWidget);
        expect(find.text('Out of the app'), findsNothing);
      },
    );

    testWidgets(
      'on a computer it is the time without the focus',
      variant: const TargetPlatformVariant({
        TargetPlatform.linux,
        TargetPlatform.windows,
      }),
      (tester) async {
        await open(tester);
        await wait(tester, second * 6);
        become(tester, AppLifecycleState.inactive);
        expect(device.calls.last, 'screen off');
        await wait(tester, second * 4);
        become(tester, AppLifecycleState.resumed);
        expect(device.calls.last, 'screen on');
        await finish(tester);
        expect(find.text('0:04'), findsOneWidget);
      },
    );
  });

  testWidgets('the language changes and it goes on at the same second', (
    tester,
  ) async {
    await open(tester);
    await wait(tester, second * 8);
    final notices = device.notices.length;
    await tester.pumpWidget(
      DeviceScope(
        device: device,
        child: testApp(locale: const Locale('es'), home: const Text('Home')),
      ),
    );
    await tester.pump();
    expect(find.text('Parte 1 de 5'), findsOneWidget);
    expect(find.text('0:09'), findsOneWidget);
    expect(line(tester, 'es'), linesOf(BossMood.part, 'es'));
    expect(device.notices, hasLength(notices + 1));
    expect(device.notices.last.text, 'Parte 1 de 5');
    expect(device.notices.last.nextLabel, 'Ya terminé');
    expect(device.notices.last.remaining, const Duration(seconds: 9));
  });

  testWidgets('a screen reader hears each part and rest, not each second', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await wait(tester, second * 5);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Part 1 of 5. 3 reps')),
      isSemantics(isLiveRegion: true),
    );
    expect(
      tester.getSemantics(find.text('0:12')),
      isSemantics(isLiveRegion: false),
    );
    await wait(tester, second * 12);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Rest. Next: 4 reps')),
      isSemantics(isLiveRegion: true),
    );
    semantics.dispose();
  });

  testWidgets('it draws again only when something visible changes', (
    tester,
  ) async {
    await open(tester);
    await wait(tester, second * 6);
    var frames = 0;
    for (var i = 0; i < 50; i++) {
      now += tick;
      await tester.binding.delayed(tick);
      if (tester.binding.hasScheduledFrame) {
        frames++;
        await tester.pump();
      }
    }
    expect(frames, inInclusiveRange(9, 11));
  });

  group('lines', () {
    for (final language in ['en', 'es']) {
      test('each moment has 3 different ones in $language', () {
        final all = [
          for (final mood in BossMood.values)
            ...bossLines(mood, textsIn(language)),
        ];
        expect(all.toSet(), hasLength(BossMood.values.length * 3));
      });
    }
  });

  final longName = 'Extraordinarily${'long' * 12} name';
  for (final (size, textScale, locale) in inEveryLanguage([
    (const Size(320, 568), 2.0),
    (const Size(900, 412), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(1200, 800), 1.0),
  ])) {
    final t = textsIn(locale.languageCode);
    testWidgets('it fits ${size.width} px and $textScale text in $locale', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      device = RecordingDevice(notifies: false);
      final task = Task(
        id: 'long',
        name: longName,
        type: TaskType.other,
        closing: Closing.optionalNote,
        supervision: Supervision(
          restSeconds: 4 * 3600,
          whenTimeEnds: WhenTimeEnds.wait,
          parts: [
            Part(name: longName, reps: 10000, seconds: 4 * 3600),
            Part(name: longName, seconds: 5),
          ],
        ),
      );
      await open(
        tester,
        task: task,
        size: size,
        textScale: textScale,
        locale: locale,
      );
      Future<void> fits() async {
        await expectFits(tester, names: [longName, '$longName,']);
        expect(tester.takeException(), isNull);
      }

      /// Long enough to see every one.
      Future<void> touch(String text) async {
        await wait(tester, second);
        await tapOn(tester, find.text(text));
      }

      await fits();
      await wait(tester, second * 5);
      await fits();
      // In extra time.
      await sleep(tester, const Duration(hours: 6));
      expect(find.textContaining('+2:00:'), findsOneWidget);
      await fits();
      await touch(t.pauseSupervision);
      await fits();
      await touch(t.goOn);
      await touch(t.partDone);
      expect(find.text(t.rest), findsOneWidget);
      await fits();
      await touch(t.skipRest);
      become(tester, AppLifecycleState.paused);
      now += second * 3;
      become(tester, AppLifecycleState.resumed);
      await touch(t.partDone);
      expect(find.text(t.partsDoneOf(2, 2)), findsOneWidget);
      expect(find.text(t.outOfTheApp), findsOneWidget);
      await fits();
      await touch(t.close);
      expect(find.text('Home'), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('on the smallest phone the first button is in sight', (
    tester,
  ) async {
    await open(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      locale: const Locale('es'),
    );
    await wait(tester, second * 5);
    expect(find.text('Ya terminé').hitTestable(), findsOneWidget);
    await wait(tester, second * 12);
    expect(find.text('Saltar descanso').hitTestable(), findsOneWidget);
  });
}
