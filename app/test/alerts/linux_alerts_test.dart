import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:el_patron/alerts/alert_content.dart';
import 'package:el_patron/alerts/alert_device.dart';
import 'package:el_patron/alerts/alert_runner.dart';
import 'package:el_patron/alerts/linux_alerts.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/alert.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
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

  /// Whether it takes a while to end after [kill].
  bool holdsKill = false;

  bool get ended => _exit.isCompleted;

  void end(int code) => _exit.complete(code);

  @override
  Future<int> get exitCode => _exit.future;

  @override
  void kill() {
    killed = true;
    if (!ended && !holdsKill) end(-9);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeLinuxDesktop desktop;
  late List<_FakeProcess> processes;
  late int rings;
  late int hushes;
  late LinuxAlerts alerts;

  /// How long the next processes take to start.
  late Duration starting;

  /// Whether no process can be started.
  late bool broken;

  setUp(() {
    desktop = FakeLinuxDesktop()..monitors = [7, 8];
    processes = [];
    rings = 0;
    hushes = 0;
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
      hush: () async => hushes++,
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

  /// The monitors of the processes that go on, in the order they started.
  List<int?> running() => [
    for (final process in processes)
      if (!process.ended) process.monitor,
  ];

  /// Changes the monitors, and lets the alert follow them.
  void change(FakeAsync time, List<int> monitors) {
    desktop.monitors = monitors;
    desktop.monitorChanges.add(null);
    time.elapse(const Duration(seconds: 1));
  }

  group('a trial', () {
    /// Tries an alert that is answered at once, and whether it sounded.
    bool? tried(FakeAsync time, LinuxAlerts alerts) {
      bool? sounded;
      unawaited(alerts.trial(_content()).then((s) => sounded = s));
      time.flushMicrotasks();
      processes.last.end(exitCodeOf(AlertAnswer.skip));
      time.elapse(const Duration(seconds: 1));
      return sounded;
    }

    test('says whether its sound could play, each time', () {
      var broken = true;
      final alerts = LinuxAlerts(
        desktop,
        launch: (monitor, content) async {
          final process = _FakeProcess(monitor, content);
          processes.add(process);
          return process;
        },
        ring: () async {
          if (broken) throw Exception('no plug-in');
        },
        hush: () async {},
      );
      fakeAsync((time) {
        expect(tried(time, alerts), isFalse);
        broken = false;
        expect(tried(time, alerts), isTrue);
      });
    });

    test('throws while another alert is on the screen', () {
      covering((time, answer) {
        Object? thrown;
        unawaited(
          alerts
              .trial(_content(id: 'trial'))
              .then<void>((_) {}, onError: (Object error) => thrown = error),
        );
        time.flushMicrotasks();
        expect(thrown, isStateError);
      });
    });
  });

  group('when the monitors change', () {
    test('one that goes away and comes back is covered again', () {
      covering((time, answer) {
        // Its process sees it too.
        processes[1].end(monitorGoneCode);
        change(time, [7]);
        time.elapse(const Duration(seconds: 10));
        expect(running(), [0]);
        expect(processes, hasLength(2));
        change(time, [7, 9]);
        expect(running(), [0, 1]);
        expect(processes, hasLength(3));
        expect(answer(), isNull);
      });
    });

    test('one that is added is covered, and the others stay as they are', () {
      covering((time, answer) {
        change(time, [7, 8, 9]);
        expect(running(), [0, 1, 2]);
        expect(processes, hasLength(3));
      });
    });

    test('without any it waits for one, within the limit', () {
      covering((time, answer) {
        change(time, []);
        expect(running(), isEmpty);
        time.elapse(const Duration(minutes: 5));
        expect(processes, hasLength(2));
        expect(answer(), isNull);
        change(time, [10, 11]);
        expect(running(), [0, 1]);
        change(time, []);
        time.elapse(const Duration(minutes: 6));
        expect(answer(), AlertAnswer.timeout);
      });
    });

    test('an alert that begins without any waits too', () {
      desktop.monitors = [];
      covering((time, answer) {
        time.elapse(const Duration(minutes: 1));
        expect(processes, isEmpty);
        expect(answer(), isNull);
        change(time, [7]);
        expect(running(), [0]);
      });
    });

    test('the one that becomes the first takes the keyboard', () {
      desktop.monitors = [7, 8, 9];
      covering((time, answer) {
        change(time, [8, 9]);
        // Only the first one has it, so the last one goes on.
        expect(processes[0].killed, isTrue);
        expect(processes[1].killed, isTrue);
        expect(processes[2].killed, isFalse);
        expect(processes, hasLength(4));
        expect(processes.last.monitor, 0);

        // And it comes back with the number it has now.
        processes[2].end(1);
        time.elapse(const Duration(seconds: 2));
        expect(running(), [0, 1]);
      });
    });

    test('the one that stops being the first leaves the keyboard', () {
      covering((time, answer) {
        change(time, [8, 7]);
        expect(processes, hasLength(4));
        expect(processes[0].killed && processes[1].killed, isTrue);
        expect(running(), [0, 1]);
      });
    });

    test('several changes close together are one', () {
      covering((time, answer) {
        for (final monitors in <List<int>>[
          [7],
          [],
          [10],
          [10, 11],
        ]) {
          desktop.monitors = monitors;
          desktop.monitorChanges.add(null);
          time.elapse(const Duration(milliseconds: 100));
        }
        expect(processes, hasLength(2));
        time.elapse(const Duration(seconds: 1));
        expect(processes, hasLength(4));
        expect(running(), [0, 1]);
      });
    });

    test('a process that loses its monitor does not use up its launches', () {
      desktop.monitors = [7];
      covering((time, answer) {
        for (var i = 0; i < 10; i++) {
          // The app has not heard of any change.
          processes.last.end(monitorGoneCode);
          time.elapse(const Duration(seconds: 1));
          expect(processes, hasLength(2 + i));
        }
        expect(answer(), isNull);
      });
    });

    test('an answer that comes with the change counts', () {
      covering((time, answer) {
        processes[0].holdsKill = true;
        change(time, [8]);
        // It was ended, but had already been answered.
        processes[0].end(10);
        time.flushMicrotasks();
        expect(answer(), AlertAnswer.start);
        time.elapse(const Duration(minutes: 1));
        expect(running(), isEmpty);
      });
    });

    test('a change right before the answer starts nothing', () {
      covering((time, answer) {
        desktop.monitors = [7, 8, 9];
        desktop.monitorChanges.add(null);
        processes[0].end(12);
        time.elapse(const Duration(minutes: 1));
        expect(answer(), AlertAnswer.skip);
        expect(processes, hasLength(2));
      });
    });

    test('a change after closing all starts nothing', () {
      covering((time, answer) {
        unawaited(alerts.closeAll());
        change(time, [7, 8, 9]);
        expect(processes, hasLength(2));
        expect(desktop.monitorChanges.hasListener, isFalse);
      });
    });

    test('fails when the only one left could not be covered', () {
      covering((time, answer) {
        for (var i = 0; i < 6; i++) {
          processes.last.end(1);
          time.elapse(const Duration(seconds: 2));
        }
        expect(answer(), isNull);
        change(time, [8, 7]);
        // It became the first, which is another chance.
        expect(running(), [0, 1]);
        for (var i = 0; i < 6; i++) {
          processes.lastWhere((p) => p.monitor == 1).end(1);
          time.elapse(const Duration(seconds: 2));
        }
        expect(answer(), isNull);
        for (var i = 0; i < 6; i++) {
          processes.lastWhere((p) => p.monitor == 0).end(1);
          time.elapse(const Duration(seconds: 2));
        }
        expect(answer(), AlertAnswer.failed);
      });
    });
  });

  group('covering the screen', () {
    test('starts one process for each monitor, with the alert', () {
      covering((time, answer) {
        expect([for (final p in processes) p.monitor], [0, 1]);
        expect(processes.first.content.title, 'Gym');
        expect(answer(), isNull);
      });
    });

    test('starts one without a monitor when they are not known', () {
      desktop.monitors = null;
      covering((time, answer) {
        expect([for (final p in processes) p.monitor], [null]);
        // Once they are, each one has its own.
        change(time, [7, 8]);
        expect(processes.first.killed, isTrue);
        expect(running(), [0, 1]);
      });
    });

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

    test('its answer cuts the sound short, also one that was loading', () {
      late Completer<void> loading;
      alerts = LinuxAlerts(
        desktop,
        launch: (monitor, content) async {
          final process = _FakeProcess(monitor, content);
          processes.add(process);
          return process;
        },
        ring: () => (loading = Completer()).future,
        hush: () async => hushes++,
      );
      covering((time, answer) {
        processes.first.end(10);
        time.flushMicrotasks();
        expect(answer(), AlertAnswer.start);
        expect(hushes, 0);
        loading.complete();
        time.flushMicrotasks();
        expect(hushes, 1);
      });
    });

    test('a late cut never silences the next alert', () {
      final loading = <Completer<void>>[];
      alerts = LinuxAlerts(
        desktop,
        launch: (monitor, content) async {
          final process = _FakeProcess(monitor, content);
          processes.add(process);
          return process;
        },
        ring: () {
          loading.add(Completer());
          return loading.last.future;
        },
        hush: () async => hushes++,
      );
      covering((time, answer) {
        processes.first.end(10);
        time.flushMicrotasks();
        unawaited(alerts.cover(_content(id: 'english')));
        time.flushMicrotasks();
        for (final each in loading) {
          each.complete();
        }
        time.flushMicrotasks();
        expect(loading, hasLength(2));
        expect(hushes, 0);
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
        hush: () => Future.error(StateError('no sound')),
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

  test('closing all takes away every notification, also one on its way', () {
    fakeAsync((time) {
      unawaited(alerts.notify(_content()));
      time.flushMicrotasks();
      desktop.showing = const Duration(seconds: 1);
      unawaited(alerts.notify(_content(id: 'other')));
      var closed = false;
      unawaited(alerts.closeAll().then((_) => closed = true));
      time.flushMicrotasks();
      expect(desktop.closed, [1]);
      time.elapse(desktop.showing);
      expect(desktop.closed, [1, 2]);
      expect(closed, isTrue);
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

    test('says whether it was shown', () async {
      desktop.mute = true;
      expect(await alerts.notify(_content()), isFalse);
      desktop.mute = false;
      expect(await alerts.notify(_content()), isTrue);
      await alerts.quit();
      expect(await alerts.notify(_content()), isFalse);
    });

    test('those that nobody answered stay, however late they are shown', () {
      fakeAsync((time) {
        desktop.mute = true;
        for (final id in ['a', 'b']) {
          unawaited(alerts.cover(_content(id: id)));
          time.flushMicrotasks();
          processes.last.end(13);
          time.flushMicrotasks();
        }
        desktop.mute = false;
        unawaited(alerts.notify(_content(id: 'a')));
        unawaited(alerts.notify(_content(id: 'b')));
        time.flushMicrotasks();
        expect([for (final n in desktop.shown) n.stays], [true, true]);
      });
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

  test('forgets a notification that is gone', () async {
    final heard = <String>[];
    alerts.opened.listen(heard.add);
    await alerts.notify(_content());
    desktop.forgettings.add(1);
    await pumpEventQueue();
    // The number is of another one now.
    desktop.touches.add(1);
    await alerts.clear('gym');
    await pumpEventQueue();
    expect(heard, isEmpty);
    expect(desktop.closed, isEmpty);
  });

  group('quitting', () {
    test('shows nothing else, and nobody answered what was there', () {
      covering((time, answer) {
        unawaited(alerts.quit());
        time.flushMicrotasks();
        AlertAnswer? next;
        unawaited(alerts.cover(_content(id: 'b')).then((a) => next = a));
        unawaited(alerts.notify(_content(id: 'c')));
        time.elapse(const Duration(minutes: 20));
        expect(processes, hasLength(2));
        expect(desktop.shown, hasLength(1));
        expect(answer(), isNull);
        expect(next, isNull);
      });
    });

    test('leaves the alert due for the next time, with the runner', () {
      fakeAsync((time) {
        final db = AppDatabase(NativeDatabase.memory());
        final settings = SettingsRepository(db);
        final start = DateTime(2026, 12, 22, 8);
        DateTime now() => start.add(time.elapsed);
        final routines = RoutineRepository(
          db,
          now: () => DateTime(2026, 12, 21),
        );
        RoutineEntry entry(String id) => RoutineEntry(
          id: 'e-$id',
          task: Task(
            id: id,
            name: id,
            type: TaskType.other,
            closing: Closing.optionalNote,
            alert: AlertStyle.fullScreen,
            usualSchedule: const Schedule(
              weekdays: {2},
              frequency: ExactTimes([ClockTime(8, 1)]),
            ),
          ),
        );
        unawaited(() async {
          final entries = [entry('a'), entry('b')];
          for (final entry in entries) {
            await TaskRepository(db).save(entry.task);
          }
          await routines.save(Routine(id: 'r', name: 'R', entries: entries));
          await routines.play('r');
        }());
        time.elapse(Duration.zero);
        AlertRunner(
          routines: routines,
          settings: settings,
          device: alerts,
          now: now,
        ).start();
        time.elapse(const Duration(minutes: 2));
        // The other one waits.
        expect(processes, hasLength(2));
        final on = processes.first.content.id;

        unawaited(alerts.quit());
        time.elapse(const Duration(minutes: 5));
        expect(processes, hasLength(2));
        expect(desktop.shown, hasLength(1));
        expect(desktop.closed, [1]);

        late AlertLog log;
        unawaited(settings.alertLog().then((l) => log = l));
        time.elapse(Duration.zero);
        expect(log.toJson(), isNot(contains(on)));
        unawaited(db.close());
        time.elapse(Duration.zero);
      });
    });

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
