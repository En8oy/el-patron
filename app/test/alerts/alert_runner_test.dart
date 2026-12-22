import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart'
    show
        ApplyInterceptor,
        QueryExecutor,
        QueryInterceptor,
        Value,
        driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/alerts/alert_device.dart';
import 'package:el_patron/alerts/alert_runner.dart';
import 'package:el_patron/components/boss_lines.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/alert.dart';
import 'package:el_patron/domain/appearance.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../components/harness.dart';
import 'fake_alert_device.dart';

/// A task at [hour]:[minute] of every day.
RoutineEntry _entry(
  String id,
  int hour,
  int minute, {
  AlertStyle alert = AlertStyle.fullScreen,
  List<String> messages = const [],
  List<ClockTime>? more,
}) => RoutineEntry(
  id: 'e-$id',
  task: Task(
    id: id,
    name: id,
    type: TaskType.other,
    closing: Closing.optionalNote,
    alert: alert,
    messages: messages,
    usualSchedule: Schedule(
      weekdays: const {1, 2, 3, 4, 5, 6, 7},
      frequency: ExactTimes([ClockTime(hour, minute), ...?more]),
    ),
  ),
);

class _FaultySettings extends SettingsRepository {
  _FaultySettings(super.db);

  bool failing = false;

  /// While it is not null, a write of the log waits for it.
  Completer<void>? holding;

  @override
  Future<AlertLog> alertLog() =>
      failing ? Future.error(StateError('read')) : super.alertLog();

  @override
  Future<void> setAlertLog(AlertLog log) async {
    await holding?.future;
    if (failing) throw StateError('write');
    await super.setAlertLog(log);
  }
}

/// What the runner watches, told apart by the query that reads it.
enum _Watched { routines, activations, alertsOn, language, appearance, look }

/// Makes the reads of what is [failing] fail, and counts all of them.
class _Faults extends QueryInterceptor {
  final failing = <_Watched>{};
  final reads = <_Watched, int>{};

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    final watched = statement.contains('FROM "routines"')
        ? _Watched.routines
        : statement.contains('FROM "activations"')
        ? _Watched.activations
        : args.contains('alerts_on')
        ? _Watched.alertsOn
        : args.contains('language')
        ? _Watched.language
        : args.contains('appearance')
        ? _Watched.appearance
        : args.contains('style')
        ? _Watched.look
        : null;
    if (watched != null) {
      reads[watched] = (reads[watched] ?? 0) + 1;
      if (failing.contains(watched)) {
        return Future.error(StateError('read ${watched.name}'));
      }
    }
    return super.runSelect(executor, statement, args);
  }
}

const _minute = Duration(minutes: 1);

/// A Tuesday.
final _eight = DateTime(2026, 12, 22, 8);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // Each test has its own.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeAsync async;
  late AppDatabase db;
  late RoutineRepository routines;
  late _FaultySettings settings;
  late _Faults faults;
  late FakeAlertDevice device;
  late AlertRunner runner;
  late List<Alert> started;

  /// What the clock was changed by.
  late Duration jump;
  DateTime now() => _eight.add(async.elapsed + jump);

  void settle() => async.elapse(Duration.zero);

  void run(Future<void> Function() change) {
    unawaited(change());
    settle();
  }

  T read<T>(Future<T> future) {
    late T value;
    unawaited(future.then((v) => value = v));
    settle();
    return value;
  }

  /// Saves the routine of [entries] and plays it since the day before.
  void play(List<RoutineEntry> entries) {
    run(() async {
      for (final entry in entries) {
        await TaskRepository(db).save(entry.task);
      }
      await routines.save(Routine(id: 'r', name: 'R', entries: entries));
      await RoutineRepository(db, now: () => DateTime(2026, 12, 21)).play('r');
    });
  }

  AlertRunner newRunner() {
    final made = AlertRunner(
      routines: routines,
      settings: settings,
      device: device,
      now: now,
    );
    made.started.listen(started.add);
    return made;
  }

  void start() {
    runner.start();
    settle();
  }

  /// Lets the time pass until [hour]:[minute] of today.
  void until(int hour, int minute) =>
      async.elapse(DateTime(2026, 12, 22, hour, minute).difference(now()));

  void answer(AlertAnswer answer) {
    device.answer(answer);
    settle();
  }

  List<String> covered() => [for (final c in device.covered) c.title];
  List<String> notified() => [for (final c in device.notified) c.title];

  void scenario(String name, void Function() body) {
    test(name, () {
      fakeAsync((fake) {
        async = fake;
        jump = Duration.zero;
        faults = _Faults();
        db = AppDatabase(NativeDatabase.memory().interceptWith(faults));
        routines = RoutineRepository(db, now: now);
        settings = _FaultySettings(db);
        device = FakeAlertDevice();
        started = [];
        runner = newRunner();
        body();
        unawaited(runner.stop().then((_) => db.close()));
        async.elapse(_minute);
        expect(async.pendingTimers, isEmpty);
      });
    });
  }

  scenario('covers the screen at the time of the task', () {
    play([_entry('a', 8, 10)]);
    start();
    until(8, 9);
    expect(covered(), isEmpty);
    until(8, 10);
    expect(covered(), ['a']);
    final content = device.covered.single;
    expect(content.at, DateTime(2026, 12, 22, 8, 10));
    expect(content.canSnooze, isTrue);
    expect(content.language, AppLanguage.english);
    expect(content.look, const Look());
    expect(content.brightness, Brightness.light);
  });

  scenario('notifies a task that only notifies, once', () {
    play([_entry('a', 8, 10, alert: AlertStyle.notification)]);
    start();
    until(8, 20);
    expect(notified(), ['a']);
    expect(covered(), isEmpty);
  });

  scenario('shows one at a time, however long the wait', () {
    play([
      _entry('a', 8, 10),
      _entry('b', 8, 10),
      _entry('c', 8, 20),
      _entry('n', 8, 30, alert: AlertStyle.notification),
    ]);
    start();
    until(9, 30);
    expect(covered(), ['a']);
    // Notifications do not wait.
    expect(notified(), ['n']);
    answer(AlertAnswer.skip);
    expect(covered(), ['a', 'b']);
    answer(AlertAnswer.skip);
    expect(covered(), ['a', 'b', 'c']);
    answer(AlertAnswer.skip);
    until(10, 0);
    expect(covered(), ['a', 'b', 'c']);
  });

  scenario('a snoozed one comes back twice, 5 minutes later', () {
    play([_entry('a', 8, 10)]);
    start();
    until(8, 10);
    answer(AlertAnswer.snooze);
    until(8, 14);
    expect(covered(), hasLength(1));
    until(8, 15);
    expect(covered(), hasLength(2));
    expect(device.covered.last.canSnooze, isTrue);
    answer(AlertAnswer.snooze);
    until(8, 20);
    expect(covered(), hasLength(3));
    expect(device.covered.last.canSnooze, isFalse);
    // A device that snoozes anyway does not get it again.
    answer(AlertAnswer.snooze);
    until(9, 0);
    expect(covered(), hasLength(3));
  });

  for (final given in [AlertAnswer.skip, AlertAnswer.start]) {
    scenario('one answered with ${given.name} stays answered, also for a new '
        'runner', () {
      play([_entry('a', 8, 10)]);
      start();
      until(8, 10);
      answer(given);
      until(8, 20);
      run(runner.stop);
      runner = newRunner();
      start();
      async.elapse(_minute);
      expect(covered(), ['a']);
      expect(notified(), isEmpty);
    });
  }

  scenario('a new runner keeps a snooze', () {
    play([_entry('a', 8, 10)]);
    start();
    until(8, 10);
    answer(AlertAnswer.snooze);
    run(runner.stop);
    runner = newRunner();
    start();
    until(8, 15);
    expect(covered(), ['a', 'a']);
  });

  scenario('tells which one was started', () {
    play([_entry('a', 8, 10), _entry('b', 8, 20)]);
    start();
    until(8, 10);
    answer(AlertAnswer.skip);
    expect(started, isEmpty);
    until(8, 20);
    answer(AlertAnswer.start);
    expect(started.single.entry.task.name, 'b');
  });

  for (final given in [AlertAnswer.timeout, AlertAnswer.failed]) {
    scenario('${given.name} leaves a notification', () {
      play([_entry('a', 8, 10)]);
      start();
      until(8, 10);
      answer(given);
      expect(notified(), ['a']);
      expect(device.notified.single.message, device.covered.single.message);
      until(9, 0);
      expect(covered(), ['a']);
      expect(notified(), ['a']);
    });
  }

  scenario('an error of the device counts as failed', () {
    play([_entry('a', 8, 10), _entry('b', 8, 20)]);
    start();
    until(8, 9);
    device.broken = true;
    until(8, 10);
    expect(notified(), ['a']);
    device.broken = false;
    until(8, 11);
    device.broken = true;
    until(8, 20);
    device.broken = false;
    until(9, 0);
    expect(covered(), ['a', 'b']);
    // Each one again until it was shown.
    expect(notified(), ['a', 'a', 'b', 'b']);
  });

  /// The ids of the alerts that are written as answered.
  List<String> written() {
    final row = read(db.select(db.deviceSettings).get())
        .where((row) => row.key == 'alert_log')
        .firstOrNull;
    return [...?(row == null ? null : jsonDecode(row.value) as Map)?.keys];
  }

  scenario('one that could not be shown is tried again each minute', () {
    device.mute = true;
    play([_entry('a', 8, 10, alert: AlertStyle.notification)]);
    start();
    until(8, 12);
    expect(notified(), ['a', 'a', 'a']);
    expect(written(), isEmpty);
    device.mute = false;
    until(8, 13);
    expect(notified(), hasLength(4));
    expect(written(), hasLength(1));
    until(9, 0);
    expect(notified(), hasLength(4));
  });

  scenario('one that could not be shown is given up after 30 minutes', () {
    device.mute = true;
    play([_entry('a', 8, 10, alert: AlertStyle.notification)]);
    start();
    until(8, 40);
    expect(notified(), hasLength(31));
    device.mute = false;
    until(9, 0);
    expect(notified(), hasLength(31));
  });

  scenario('one on its way is not sent twice, nor covers the screen', () {
    device.showing = Completer();
    play([_entry('a', 8, 10)]);
    runner.supervising = true;
    start();
    until(8, 10);
    runner.supervising = false;
    until(8, 15);
    expect(notified(), ['a']);
    expect(covered(), isEmpty);
    expect(written(), isEmpty);
    device.showing!.complete();
    device.showing = null;
    until(9, 0);
    expect(notified(), ['a']);
    expect(covered(), isEmpty);
    expect(written(), hasLength(1));
  });

  scenario('the notice of an unanswered one is tried again, and does not cover '
      'the screen twice', () {
    device.mute = true;
    play([_entry('a', 8, 10), _entry('b', 8, 10)]);
    start();
    // Its own 30 minutes are over by then.
    until(8, 45);
    answer(AlertAnswer.timeout);
    // The next one does not wait for it.
    expect(covered(), ['a', 'b']);
    expect(written(), isEmpty);
    until(8, 47);
    expect(notified(), ['a', 'a', 'a']);
    device.mute = false;
    until(8, 48);
    expect(notified(), hasLength(4));
    expect(written(), hasLength(1));
    until(9, 30);
    expect(notified(), hasLength(4));
    expect(covered(), ['a', 'b']);
    expect({for (final c in device.notified) c.message}, hasLength(1));
  });

  scenario('the notice of an unanswered one is given up after 30 minutes', () {
    device.mute = true;
    play([_entry('a', 8, 10)]);
    start();
    until(8, 20);
    answer(AlertAnswer.timeout);
    until(10, 0);
    expect(notified(), hasLength(31));
    expect(covered(), ['a']);
  });

  scenario('turning alerts off takes away what there is, once', () {
    play([_entry('a', 8, 10), _entry('b', 8, 20)]);
    start();
    until(8, 10);
    expect(device.closed, 0);
    run(() => settings.setAlertsOn(false));
    until(8, 30);
    expect(device.closed, 1);
    expect(device.covering, isFalse);
    // Nobody left it without an answer.
    expect(notified(), isEmpty);
    run(() => settings.setAlertsOn(true));
    run(() => settings.setAlertsOn(false));
    expect(device.closed, 2);
  });

  scenario('during a supervision everything notifies', () {
    play([_entry('a', 8, 10), _entry('b', 8, 20)]);
    runner.supervising = true;
    start();
    until(8, 10);
    expect(notified(), ['a']);
    expect(covered(), isEmpty);
    runner.supervising = false;
    until(8, 20);
    expect(covered(), ['b']);
  });

  scenario('one that waited notifies when a supervision began meanwhile', () {
    play([_entry('a', 8, 10), _entry('b', 8, 10)]);
    start();
    until(8, 10);
    // Set by whoever opens the supervision, as soon as it hears of it.
    runner.started.listen((_) => runner.supervising = true);
    answer(AlertAnswer.start);
    expect(covered(), ['a']);
    expect(notified(), ['b']);
  });

  scenario('off, nothing is shown', () {
    run(() => settings.setAlertsOn(false));
    play([
      _entry('a', 8, 10),
      _entry('n', 8, 10, alert: AlertStyle.notification),
    ]);
    start();
    until(9, 0);
    expect(covered(), isEmpty);
    expect(notified(), isEmpty);
  });

  scenario('turned off, those that wait are not shown', () {
    play([_entry('a', 8, 10), _entry('b', 8, 10)]);
    start();
    until(8, 10);
    run(() => settings.setAlertsOn(false));
    expect(device.covering, isFalse);
    until(9, 0);
    expect(covered(), ['a']);
  });

  scenario('after sleeping, only the last 30 minutes appear', () {
    play([
      _entry('old', 8, 10),
      _entry('a', 9, 45),
      _entry('b', 9, 50),
      _entry('n', 9, 55, alert: AlertStyle.notification),
    ]);
    start();
    jump = const Duration(hours: 2);
    async.elapse(_minute);
    expect(covered(), ['a']);
    expect(notified(), ['n']);
    answer(AlertAnswer.skip);
    expect(covered(), ['a', 'b']);
    answer(AlertAnswer.skip);
    async.elapse(const Duration(minutes: 10));
    expect(covered(), ['a', 'b']);
  });

  final changes = <String, Future<void> Function()>{
    'edited': () => routines.save(
      Routine(id: 'r', name: 'R', entries: [_entry('b', 12, 0)]),
    ),
    'paused': () => routines.pause(),
    'deleted': () => routines.delete('r'),
  };
  for (final MapEntry(key: what, value: change) in changes.entries) {
    scenario('the routine is $what while its alert is on the screen', () {
      run(() => TaskRepository(db).save(_entry('b', 12, 0).task));
      play([_entry('a', 8, 10)]);
      start();
      until(8, 10);
      run(change);
      answer(AlertAnswer.snooze);
      until(9, 0);
      expect(covered(), ['a']);
      final row = read(db.select(db.deviceSettings).get())
          .singleWhere((row) => row.key == 'alert_log');
      expect(jsonDecode(row.value), contains(device.covered.single.id));
    });

    scenario('the routine is $what while its alert is snoozed', () {
      run(() => TaskRepository(db).save(_entry('b', 12, 0).task));
      play([_entry('a', 8, 10)]);
      start();
      until(8, 10);
      answer(AlertAnswer.snooze);
      run(change);
      until(9, 0);
      expect(covered(), ['a']);
      expect(notified(), isEmpty);
    });

    scenario('the routine is $what while an alert waits', () {
      run(() => TaskRepository(db).save(_entry('b', 12, 0).task));
      play([_entry('a', 8, 10), _entry('w', 8, 10)]);
      start();
      until(8, 10);
      run(change);
      answer(AlertAnswer.start);
      expect(covered(), ['a']);
      expect(started.single.entry.task.name, 'a');
      expect(started.single.entry.task.supervision, isNull);
    });
  }

  scenario('plans again when the day changes', () {
    play([_entry('a', 8, 10)]);
    start();
    jump = const Duration(days: 30);
    async.elapse(_minute);
    async.elapse(const Duration(minutes: 10));
    expect(covered(), ['a']);
  });

  scenario('speaks the language and follows the look of the app', () {
    run(() => settings.setLanguage(AppLanguage.spanish));
    run(() => settings.setAppearance(Appearance.dark));
    run(() => settings.setStyle(PatronStyle.pixel));
    play([_entry('a', 8, 10)]);
    start();
    until(8, 10);
    final content = device.covered.single;
    expect(content.language, AppLanguage.spanish);
    expect(content.brightness, Brightness.dark);
    expect(content.look.style, PatronStyle.pixel);
    expect(content.message, isIn(bossLines(BossMood.alert, textsIn('es'))));
  });

  scenario('without a choice it follows the system', () {
    binding.platformDispatcher.localesTestValue = [const Locale('es', 'MX')];
    binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(binding.platformDispatcher.clearAllTestValues);
    play([_entry('a', 8, 10)]);
    start();
    until(8, 10);
    expect(device.covered.single.language, AppLanguage.spanish);
    expect(device.covered.single.brightness, Brightness.dark);
  });

  scenario('does not repeat the last message of a task', () {
    // Schedules 5 minutes apart at least.
    final times = [for (var m = 10; m < 60; m += 5) ClockTime(8, m)];
    play([
      _entry('a', 8, 10, messages: ['x', 'y'], more: times),
    ]);
    start();
    for (final time in times) {
      until(time.hour, time.minute);
      answer(AlertAnswer.skip);
    }
    final messages = [for (final c in device.covered) c.message];
    expect(messages, hasLength(times.length));
    for (var i = 1; i < messages.length; i++) {
      expect(messages[i], isNot(messages[i - 1]));
    }
  });

  scenario('a failing database does not end it', () {
    play([_entry('a', 8, 10), _entry('b', 8, 20), _entry('c', 8, 30)]);
    settings.failing = true;
    start();
    until(8, 15);
    // Without what was answered, nothing is shown yet.
    expect(covered(), isEmpty);
    settings.failing = false;
    async.elapse(_minute);
    expect(covered(), ['a']);
    settings.failing = true;
    answer(AlertAnswer.skip);
    until(8, 20);
    expect(covered(), ['a', 'b']);
    answer(AlertAnswer.skip);
    settings.failing = false;
    until(8, 30);
    expect(covered(), ['a', 'b', 'c']);
    answer(AlertAnswer.skip);
    // All of it is written, also what could not be.
    run(runner.stop);
    runner = newRunner();
    start();
    async.elapse(_minute);
    expect(covered(), ['a', 'b', 'c']);
  });

  scenario('once stopped, nothing is shown, written or emitted', () {
    device.stuck = true;
    play([_entry('a', 8, 10), _entry('b', 8, 10), _entry('c', 8, 20)]);
    start();
    until(8, 10);
    run(runner.stop);
    expect(device.closed, 1);
    answer(AlertAnswer.start);
    until(9, 0);
    expect(covered(), ['a']);
    expect(notified(), isEmpty);
    expect(started, isEmpty);
    expect(
      read((db.select(db.deviceSettings)).get())
          .where((row) => row.key == 'alert_log'),
      isEmpty,
    );
  });

  /// Listens to the streams as the app also does, so that Drift shares them
  /// with the runner and keeps them open. Give what it returns to [cancel].
  List<StreamSubscription<Object?>> listenElsewhere() {
    final others = [
      for (final stream in <Stream<Object?>>[
        routines.watchAll(),
        routines.watchActivations(),
        settings.watchAlertsOn(),
      ])
        stream.listen((_) {}, onError: (Object _) {}),
    ];
    settle();
    return others;
  }

  void cancel(List<StreamSubscription<Object?>> subscriptions) {
    for (final subscription in subscriptions) {
      unawaited(subscription.cancel());
    }
    settle();
  }

  for (final watched in [
    _Watched.routines,
    _Watched.activations,
    _Watched.alertsOn,
  ]) {
    for (final shared in [false, true]) {
      scenario('a first read of ${watched.name} that fails is made again'
          '${shared ? ', also of a shared stream' : ''}', () {
        play([_entry('a', 8, 0)]);
        faults.failing.add(watched);
        final others = shared
            ? listenElsewhere()
            : <StreamSubscription<Object?>>[];
        start();
        // Nothing is shown without it, whatever else is read.
        expect(covered(), isEmpty);
        final before = faults.reads[watched]!;
        faults.failing.clear();
        async.elapse(_minute);
        expect(faults.reads[watched], greaterThan(before));
        expect(covered(), ['a']);
        cancel(others);
      });
    }
  }

  scenario('a read that keeps failing is made again once a minute', () {
    play([_entry('a', 8, 10)]);
    faults
      ..failing.addAll([_Watched.routines, _Watched.language])
      // Saving the routine read too.
      ..reads.clear();
    start();
    async.elapse(const Duration(minutes: 5));
    expect(faults.reads[_Watched.routines], 6);
    expect(faults.reads[_Watched.language], 6);
  });

  scenario('nothing is read again once stopped', () {
    faults.failing.add(_Watched.routines);
    start();
    run(runner.stop);
    async.elapse(const Duration(minutes: 5));
    expect(faults.reads[_Watched.routines], 1);
  });

  for (final watched in [
    _Watched.language,
    _Watched.appearance,
    _Watched.look,
  ]) {
    scenario('a failed ${watched.name} holds no alert back, and is read '
        'again', () {
      run(() => settings.setLanguage(AppLanguage.spanish));
      run(() => settings.setAppearance(Appearance.dark));
      run(() => settings.setStyle(PatronStyle.pixel));
      play([_entry('a', 8, 0), _entry('b', 8, 10)]);
      faults.failing.add(watched);
      start();
      expect(covered(), ['a']);
      answer(AlertAnswer.skip);
      faults.failing.clear();
      until(8, 10);
      final content = device.covered.last;
      expect(content.language, AppLanguage.spanish);
      expect(content.brightness, Brightness.dark);
      expect(content.look.style, PatronStyle.pixel);
    });
  }

  scenario('routines that fail to be read again are kept, then read', () {
    play([_entry('a', 8, 10), _entry('b', 8, 20)]);
    start();
    faults.failing.add(_Watched.routines);
    // Written without reading, and no other change follows.
    run(
      () => db
          .update(db.tasks)
          .write(const TasksCompanion(name: Value('renamed'))),
    );
    until(8, 10);
    expect(covered(), ['a']);
    answer(AlertAnswer.skip);
    faults.failing.clear();
    until(8, 20);
    expect(covered(), ['a', 'renamed']);
  });

  scenario('a history that fails to be read again is kept, then read', () {
    play([_entry('a', 8, 10), _entry('b', 8, 20)]);
    start();
    faults.failing.add(_Watched.activations);
    run(() => db.delete(db.activations).go());
    until(8, 10);
    expect(covered(), ['a']);
    answer(AlertAnswer.skip);
    faults.failing.clear();
    until(8, 20);
    expect(covered(), ['a']);
  });

  scenario('a choice that fails to be read again is kept, then read', () {
    play([_entry('a', 8, 10), _entry('b', 8, 20)]);
    start();
    faults.failing.add(_Watched.alertsOn);
    run(() => settings.setAlertsOn(false));
    until(8, 10);
    expect(covered(), ['a']);
    answer(AlertAnswer.skip);
    faults.failing.clear();
    until(8, 20);
    expect(covered(), ['a']);
  });

  scenario('a supervised task whose time was edited is still supervised', () {
    final entry = _entry('a', 8, 10);
    const supervision = Supervision(
      restSeconds: 15,
      parts: [Part(reps: 10, seconds: 40)],
    );
    play([
      RoutineEntry(
        id: entry.id,
        task: entry.task.copyWith(supervision: supervision),
      ),
    ]);
    start();
    until(8, 10);
    run(
      () => routines.save(
        Routine(
          id: 'r',
          name: 'R',
          entries: [
            RoutineEntry(
              id: entry.id,
              task: entry.task.copyWith(supervision: supervision),
              ownSchedule: _entry('a', 12, 0).task.usualSchedule,
            ),
          ],
        ),
      ),
    );
    answer(AlertAnswer.start);
    expect(started.single.entry.task.supervision, supervision);
  });

  scenario('stopped while an answer is written, nothing follows', () {
    play([_entry('a', 8, 10), _entry('b', 8, 10)]);
    start();
    until(8, 10);
    settings.holding = Completer<void>();
    answer(AlertAnswer.start);
    run(runner.stop);
    settings.holding!.complete();
    settle();
    expect(started, isEmpty);
    expect(covered(), ['a']);
    expect(notified(), isEmpty);
  });

  scenario('stopped while a notice is on its way, nothing is written', () {
    play([_entry('a', 8, 10)]);
    start();
    until(8, 10);
    device.showing = Completer<void>();
    answer(AlertAnswer.timeout);
    run(runner.stop);
    device.showing!.complete();
    settle();
    expect(notified(), ['a']);
    expect(written(), isEmpty);
  });
}
