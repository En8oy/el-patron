import 'dart:async';

import 'package:alert/alert_args.dart';
import 'package:alert/alert_supervisor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fake alert process: exits with [code], or when kill() is called.
class FakeProcess implements AlertProcess {
  FakeProcess([int? code]) {
    if (code != null) _exit.complete(code);
  }

  final _exit = Completer<int>();
  bool killed = false;

  void finish(int code) => _exit.complete(code);

  @override
  Future<int> get exitCode => _exit.future;

  @override
  void kill() {
    killed = true;
    if (!_exit.isCompleted) _exit.complete(-15);
  }
}

/// Lets pending work run, including relaunches with no delay.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  late List<AlertArgs> launched;
  late List<FakeProcess> processes;

  AlertSupervisor supervisor(FakeProcess Function(AlertArgs args) create) {
    launched = [];
    processes = [];
    return AlertSupervisor((args) async {
      final process = create(args);
      launched.add(args);
      processes.add(process);
      return process;
    }, relaunchDelay: Duration.zero);
  }

  test('launches one alert per monitor', () async {
    final s = supervisor((_) => FakeProcess());
    final result = s.show('hello', monitorCount: 2);
    await settle();
    expect(launched.map((a) => a.monitor), [0, 1]);
    expect(launched.map((a) => a.message), ['hello', 'hello']);
    processes.first.finish(10);
    await result;
  });

  test('one action closes the others', () async {
    final s = supervisor((_) => FakeProcess());
    final result = s.show('hello', monitorCount: 2);
    await settle();
    processes[0].finish(10);
    expect(await result, AlertAction.start);
    await settle();
    expect(processes[1].killed, isTrue);
    expect(launched, hasLength(2));
  });

  test('relaunches when closed any other way', () async {
    final codes = [0, 11];
    final s = supervisor((_) => FakeProcess(codes.removeAt(0)));
    expect(await s.show('hello', monitorCount: 1), AlertAction.skip);
    expect(launched, hasLength(2));
  });

  test('stops relaunching a monitor after 5 attempts', () async {
    final s = supervisor(
      (args) => args.monitor == 1 ? FakeProcess(1) : FakeProcess(),
    );
    final result = s.show('hello', monitorCount: 2);
    await settle();
    expect(launched.where((a) => a.monitor == 1), hasLength(6));
    final first = processes[launched.indexWhere((a) => a.monitor == 0)];
    expect(first.killed, isFalse);
    first.finish(10);
    expect(await result, AlertAction.start);
  });

  test('returns null when no monitor can show it', () async {
    final s = supervisor((_) => FakeProcess(1));
    expect(await s.show('hello', monitorCount: 2), isNull);
  });
}
