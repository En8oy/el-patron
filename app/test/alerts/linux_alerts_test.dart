import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:el_patron/alerts/alert_content.dart';
import 'package:el_patron/alerts/alert_device.dart';
import 'package:el_patron/alerts/linux_alerts.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../device/fake_linux_desktop.dart';

/// Quotes, lines, markup, other alphabets and what a shell would read.
const _anyText = '"Gym" \'legs\'\n--alert \$HOME `id` \\ <b>&</b> ñ 健身 💪';

AlertContent _content({
  String id = 'gym',
  String title = 'Gym',
  String? aim = '20 minutes',
  AppLanguage language = AppLanguage.english,
}) => AlertContent(
  id: id,
  at: DateTime(2026, 12, 22, 16, 30),
  title: title,
  aim: aim,
  message: 'Good technique before weight.',
  canSnooze: true,
  language: language,
  look: const Look(),
  brightness: Brightness.dark,
);

class _FakeProcess implements AlertProcess {
  _FakeProcess(this.monitor, this.content);

  final int? monitor;
  final AlertContent content;
  final _exit = Completer<int>();
  bool killed = false;

  void end(int code) => _exit.complete(code);

  @override
  Future<int> get exitCode => _exit.future;

  @override
  void kill() {
    killed = true;
    if (!_exit.isCompleted) end(-9);
  }
}

void main() {
  late FakeLinuxDesktop desktop;
  late List<_FakeProcess> processes;
  late int rings;
  late LinuxAlerts alerts;

  /// How long the next processes take to start.
  late Duration starting;

  /// Whether no process can be started.
  late bool broken;

  setUp(() {
    desktop = FakeLinuxDesktop()..monitors = 2;
    processes = [];
    rings = 0;
    starting = Duration.zero;
    broken = false;
    alerts = LinuxAlerts(
      desktop,
      launch: (monitor, content) async {
        final process = _FakeProcess(monitor, content);
        processes.add(process);
        if (broken) throw const ProcessException('el_patron', []);
        if (starting > Duration.zero) await Future<void>.delayed(starting);
        return process;
      },
      ring: () async => rings++,
    );
  });

  /// Runs [body] with an alert on the screen, and its answer once it has one.
  void covering(
    void Function(FakeAsync time, AlertAnswer? Function() answer) body,
  ) => fakeAsync((time) {
    AlertAnswer? answer;
    unawaited(alerts.cover(_content()).then((a) => answer = a));
    time.flushMicrotasks();
    body(time, () => answer);
  });

  group('covering the screen', () {
    test('starts one process for each monitor, with the alert', () {
      covering((time, answer) {
        expect([for (final p in processes) p.monitor], [0, 1]);
        expect(processes.first.content.title, 'Gym');
        expect(answer(), isNull);
      });
    });

    for (final monitors in [null, 0]) {
      test('starts one without a monitor when it knows of $monitors', () {
        desktop.monitors = monitors;
        covering((time, answer) {
          expect([for (final p in processes) p.monitor], [null]);
        });
      });
    }

    for (final (code, expected) in [
      (10, AlertAnswer.start),
      (11, AlertAnswer.snooze),
      (12, AlertAnswer.skip),
      (13, AlertAnswer.timeout),
    ]) {
      test('a process that ends with $code answers ${expected.name}', () {
        expect(exitCodeOf(expected), code);
        covering((time, answer) {
          processes[1].end(code);
          time.flushMicrotasks();
          expect(answer(), expected);
          expect(processes[0].killed, isTrue);
          // Nothing comes back.
          time.elapse(const Duration(minutes: 1));
          expect(processes, hasLength(2));
        });
      });
    }

    test('a process that dies comes back after 2 seconds, 5 times', () {
      covering((time, answer) {
        for (var death = 1; death <= 5; death++) {
          processes.last.end(death.isEven ? 0 : -11);
          time.elapse(const Duration(milliseconds: 1999));
          expect(processes, hasLength(1 + death));
          time.elapse(const Duration(milliseconds: 1));
          expect(processes, hasLength(2 + death));
          expect(processes.last.monitor, 1);
        }
        processes.last.end(1);
        time.elapse(const Duration(seconds: 10));
        expect(processes, hasLength(7));
        // The other monitor still has it.
        expect(answer(), isNull);
        processes.first.end(10);
        time.flushMicrotasks();
        expect(answer(), AlertAnswer.start);
      });
    });

    test('fails when no process can be started', () {
      broken = true;
      covering((time, answer) {
        time.elapse(const Duration(milliseconds: 9999));
        expect(answer(), isNull);
        time.elapse(const Duration(milliseconds: 1));
        expect(processes, hasLength(12));
        expect(answer(), AlertAnswer.failed);
      });
    });

    test('processes that hang are ended a little after 10 minutes', () {
      covering((time, answer) {
        time.elapse(const Duration(minutes: 10));
        expect(answer(), isNull);
        time.elapse(const Duration(minutes: 1));
        expect(answer(), AlertAnswer.timeout);
        expect(processes.every((p) => p.killed), isTrue);
      });
    });

    test('one that starts after the answer is ended', () {
      starting = const Duration(seconds: 1);
      covering((time, answer) {
        unawaited(alerts.closeAll());
        time.flushMicrotasks();
        expect(answer(), AlertAnswer.failed);
        expect(processes.any((p) => p.killed), isFalse);
        time.elapse(starting);
        expect(processes.every((p) => p.killed), isTrue);
      });
    });

    test('refuses a second one, and takes another after the answer', () {
      covering((time, answer) {
        expect(alerts.cover(_content(id: 'other')), throwsStateError);
        time.flushMicrotasks();
        expect(processes, hasLength(2));
        processes.first.end(12);
        time.flushMicrotasks();
        unawaited(alerts.cover(_content(id: 'other')));
        time.flushMicrotasks();
        expect(processes, hasLength(4));
      });
    });

    test('sounds every 3 seconds for a minute', () {
      covering((time, answer) {
        expect(rings, 1);
        time.elapse(const Duration(milliseconds: 2999));
        expect(rings, 1);
        time.elapse(const Duration(milliseconds: 1));
        expect(rings, 2);
        time.elapse(const Duration(minutes: 5));
        expect(rings, 20);
      });
    });

    test('a sound that fails changes nothing', () {
      alerts = LinuxAlerts(
        desktop,
        launch: (monitor, content) async {
          final process = _FakeProcess(monitor, content);
          processes.add(process);
          return process;
        },
        ring: () => Future.error(StateError('no sound')),
      );
      covering((time, answer) {
        time.elapse(const Duration(seconds: 10));
        processes.first.end(10);
        time.flushMicrotasks();
        expect(answer(), AlertAnswer.start);
      });
    });

    test('its answer ends the sound and takes away its notification', () {
      covering((time, answer) {
        final notice = desktop.shown.single;
        expect(notice.title, 'Gym');
        expect(notice.stays, isTrue);
        expect(notice.silent, isTrue);
        processes.first.end(12);
        time.flushMicrotasks();
        expect(desktop.closed, [1]);
        time.elapse(const Duration(minutes: 1));
        expect(rings, 1);
      });
    });

    test('takes away a notification that is shown after the answer', () {
      desktop.showing = const Duration(seconds: 1);
      covering((time, answer) {
        processes.first.end(12);
        time.flushMicrotasks();
        expect(answer(), AlertAnswer.skip);
        expect(desktop.closed, isEmpty);
        time.elapse(desktop.showing);
        expect(desktop.closed, [1]);
      });
    });

    test('works without a service of notifications', () {
      desktop.mute = true;
      covering((time, answer) {
        processes.first.end(11);
        time.flushMicrotasks();
        expect(answer(), AlertAnswer.snooze);
        expect(desktop.closed, isEmpty);
      });
    });

    test('closing all ends the processes, the sound, the notification and the '
        'wait', () {
      covering((time, answer) {
        var closed = false;
        unawaited(alerts.closeAll().then((_) => closed = true));
        // At once, not later: the app may be about to quit.
        expect(processes.every((p) => p.killed), isTrue);
        time.flushMicrotasks();
        expect(closed, isTrue);
        expect(answer(), AlertAnswer.failed);
        expect(desktop.closed, [1]);
        time.elapse(const Duration(minutes: 1));
        expect(rings, 1);
        expect(processes, hasLength(2));
      });
    });
  });

  test('closing all without an alert does nothing', () async {
    await alerts.closeAll();
    expect(desktop.closed, isEmpty);
  });

  group('notifying', () {
    test('says the name, the aim and the message', () async {
      await alerts.notify(_content(title: '<b>Gym</b> & "legs"'));
      final notice = desktop.shown.single;
      expect(notice.title, '<b>Gym</b> & "legs"');
      expect(notice.text, '20 minutes\nGood technique before weight.');
      expect(notice.openLabel, 'Open');
      expect(notice.stays, isFalse);
      expect(notice.silent, isFalse);
    });

    test('has no line for the aim without one, and speaks Spanish', () async {
      await alerts.notify(_content(aim: null, language: AppLanguage.spanish));
      expect(desktop.shown.single.text, 'Good technique before weight.');
      expect(desktop.shown.single.openLabel, 'Abrir');
    });

    test('ends quietly without a service', () async {
      desktop.mute = true;
      await alerts.notify(_content());
      await alerts.clear('gym');
      expect(desktop.closed, isEmpty);
    });

    test('the one of an alert that nobody answered stays', () {
      covering((time, answer) {
        processes.first.end(13);
        time.flushMicrotasks();
        unawaited(alerts.notify(_content()));
        unawaited(alerts.notify(_content(id: 'other')));
        time.flushMicrotasks();
        expect([for (final n in desktop.shown) n.stays], [true, true, false]);
        // The new one is not taken away with the one of the full screen.
        expect(desktop.closed, [1]);
      });
    });

    test('tells whose notification was touched, to all who listen', () async {
      final first = <String>[], second = <String>[];
      alerts.opened.listen(first.add);
      alerts.opened.listen(second.add);
      await alerts.notify(_content());
      await alerts.notify(_content(id: 'other'));
      desktop.touches
        ..add(2)
        ..add(7);
      await pumpEventQueue();
      expect(first, ['other']);
      expect(second, ['other']);
    });

    test('tells it again to who listens after the first one left', () async {
      await alerts.opened.listen((_) {}).cancel();
      final heard = <String>[];
      alerts.opened.listen(heard.add);
      await alerts.notify(_content());
      desktop.touches.add(1);
      await pumpEventQueue();
      expect(heard, ['gym']);
    });

    test('clearing takes away only that one', () async {
      await alerts.notify(_content());
      await alerts.notify(_content(id: 'other'));
      await alerts.clear('other');
      await alerts.clear('unknown');
      expect(desktop.closed, [2]);
    });
  });

  test('opening the app shows its window', () async {
    await alerts.openApp();
    expect(desktop.asked, ['showWindow']);
  });

  group('quitting', () {
    test('ends the alert first', () {
      covering((time, answer) {
        unawaited(alerts.quit());
        time.flushMicrotasks();
        expect(processes.every((p) => p.killed), isTrue);
        expect(desktop.asked, ['quit']);
      });
    });

    test('does not wait for a desktop that does not answer', () {
      desktop.closing = const Duration(minutes: 1);
      covering((time, answer) {
        unawaited(alerts.quit());
        time.elapse(const Duration(seconds: 2));
        expect(desktop.asked, ['quit']);
      });
    });
  });

  // Real processes, but of a script instead of the app.
  group('the process', () {
    late Directory folder;
    late File program;

    Future<void> write(String script) async {
      program.writeAsStringSync('#!/bin/sh\n$script\n');
      await Process.run('chmod', ['+x', program.path]);
    }

    setUp(() {
      folder = Directory.systemTemp.createTempSync('el patron ');
      program = File('${folder.path}/program');
    });
    tearDown(() => folder.deleteSync(recursive: true));

    test('gets any text whole, and none of it in its arguments', () async {
      await write(r'''
printf '%s\n' "$@" > "$0.arguments"
IFS= read -r line
printf '%s' "$line" > "$0.content"
exit 12''');
      final content = _content(title: _anyText * 5000);
      final process = await alertLauncher(program.path)(1, content);
      expect(await process.exitCode, 12);
      expect(
        File('${program.path}.arguments').readAsStringSync(),
        '--alert\n--monitor=1\n',
      );
      final got = await readAlert(
        Stream.value(
          utf8.encode(
            '${File('${program.path}.content').readAsStringSync()}\n',
          ),
        ),
        onParentGone: () {},
      );
      expect(got.toJson(), content.toJson());
    });

    test('has no monitor in its arguments without one', () async {
      await write(r'''
printf '%s\n' "$@" > "$0.arguments"
exit 10''');
      // It ends without reading the alert.
      final process = await alertLauncher(program.path)(null, _content());
      expect(await process.exitCode, 10);
      expect(File('${program.path}.arguments').readAsStringSync(), '--alert\n');
    });

    test('ends when it is told to, also one that ignores it', () async {
      await write(r'''
trap '' TERM
while :; do sleep 0.1; done''');
      final process = await alertLauncher(program.path)(0, _content());
      process.kill();
      expect(await process.exitCode, -9);
    });

    test('knows that the app is there until it goes', () async {
      await write(r'''
read -r line
read -r line || exit 7''');
      final process = await alertLauncher(program.path)(0, _content());
      var ended = false;
      final code = process.exitCode.whenComplete(() => ended = true);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(ended, isFalse);
      process.kill();
      await code;
    });
  }, skip: Platform.isLinux ? false : 'Only for Linux');

  group('reading the alert', () {
    test('takes it in pieces, and tells when the app goes', () async {
      final input = StreamController<List<int>>();
      var gone = 0;
      final content = _content(title: _anyText);
      final read = readAlert(input.stream, onParentGone: () => gone++);
      for (final byte in utf8.encode('${content.toJson()}\n')) {
        input.add([byte]);
      }
      expect((await read).toJson(), content.toJson());
      expect(gone, 0);
      await input.close();
      await pumpEventQueue();
      expect(gone, 1);
    });

    test('fails when the app goes before, or sends something else', () async {
      await expectLater(
        readAlert(const Stream.empty(), onParentGone: () {}),
        throwsStateError,
      );
      await expectLater(
        readAlert(Stream.value(utf8.encode('{}\n')), onParentGone: () {}),
        throwsFormatException,
      );
    });
  });
}
