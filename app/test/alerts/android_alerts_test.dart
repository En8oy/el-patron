import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/alerts/alert_content.dart';
import 'package:el_patron/alerts/alert_options.dart';
import 'package:el_patron/alerts/android_alerts.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/task_repository.dart';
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
import 'fake_android.dart';

/// A task at 8:10 of every day.
RoutineEntry _entry(
  String id, {
  AlertStyle alert = AlertStyle.fullScreen,
  List<String> messages = const [],
  int? reminder,
  Supervision? supervision,
}) => RoutineEntry(
  id: 'e-$id',
  task: Task(
    id: id,
    name: id,
    type: TaskType.other,
    closing: Closing.optionalNote,
    alert: alert,
    messages: messages,
    supervision: supervision,
    usualSchedule: Schedule(
      weekdays: const {1, 2, 3, 4, 5, 6, 7},
      frequency: const ExactTimes([ClockTime(8, 10)]),
      reminderMinutes: reminder,
    ),
  ),
);

const _supervision = Supervision(
  restSeconds: 15,
  parts: [Part(reps: 10, seconds: 40)],
);

const _second = Duration(seconds: 1);

/// A Tuesday.
final _eight = DateTime(2026, 12, 22, 8);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // Each test has its own.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('AlertPlanner', () {
    late FakeAsync async;
    late AppDatabase db;
    late RoutineRepository routines;
    late SettingsRepository settings;
    late FakeAndroid android;
    late AlertPlanner planner;
    late List<RoutineEntry?> opened;

    DateTime now() => _eight.add(async.elapsed);

    void run(Future<void> Function() change) {
      unawaited(change());
      async.elapse(Duration.zero);
    }

    void save(List<RoutineEntry> entries) => run(() async {
      for (final entry in entries) {
        await TaskRepository(db).save(entry.task);
      }
      await routines.save(Routine(id: 'r', name: 'R', entries: entries));
    });

    /// Saves the routine of [entries] and plays it since the day before.
    void play(List<RoutineEntry> entries, {DateTime? until}) {
      save(entries);
      run(
        () => RoutineRepository(
          db,
          now: () => DateTime(2026, 12, 21),
        ).play('r', until: until),
      );
    }

    void start() {
      planner.start();
      async.elapse(_second);
    }

    /// What the last list has, without the notice of when it ends.
    List<SentAlert> sent() => [
      for (final alert in android.lists.last)
        if (!alert.id.startsWith('renew')) alert,
    ];

    /// Those that are still to come.
    List<SentAlert> coming() => [
      for (final alert in sent())
        if (alert.at.isAfter(now())) alert,
    ];

    void scenario(String name, void Function() body) {
      test(name, () {
        fakeAsync((fake) {
          async = fake;
          android = FakeAndroid(binding);
          db = AppDatabase(NativeDatabase.memory());
          routines = RoutineRepository(db, now: now);
          settings = SettingsRepository(db);
          opened = [];
          planner = AlertPlanner(
            routines: routines,
            settings: settings,
            alerts: AndroidAlerts(),
            now: now,
          );
          planner.opened.listen(opened.add);
          body();
          unawaited(planner.stop().then((_) => db.close()));
          async.elapse(const Duration(minutes: 1));
          expect(async.pendingTimers, isEmpty);
          android.close();
        });
      });
    }

    scenario('sends 14 days, each with what it shows', () {
      play([
        _entry('a', messages: ['x']),
        _entry('n', alert: AlertStyle.notification, supervision: _supervision),
      ]);
      start();
      expect(android.lists, hasLength(1));
      expect(coming(), hasLength(28));
      final [first, second, ...] = coming();
      expect(first.at, DateTime(2026, 12, 22, 8, 10));
      expect(first.covers, isTrue);
      expect(first.task, 'a');
      expect(first.supervises, isNull);
      expect(first.content.title, 'a');
      expect(first.content.message, 'x');
      expect(first.content.canSnooze, isTrue);
      expect(second.covers, isFalse);
      expect(second.supervises, 'e-n');
      expect(coming().last.at, DateTime(2027, 1, 4, 8, 10));
      // Those of the last 2 days keep what was answered to them.
      expect(sent().first.at, DateTime(2026, 12, 21, 8, 10));
    });

    final changes = <String, Future<void> Function()>{
      'the routine': () =>
          routines.save(Routine(id: 'r', name: 'R', entries: [_entry('b')])),
      'what plays': () => routines.pause(),
      'the language': () => settings.setLanguage(AppLanguage.spanish),
      'the appearance': () => settings.setAppearance(Appearance.dark),
      'the look': () => settings.setStyle(PatronStyle.pixel),
    };
    for (final MapEntry(key: what, value: change) in changes.entries) {
      scenario('sends them again when $what changes', () {
        run(() => TaskRepository(db).save(_entry('b').task));
        play([_entry('a')]);
        start();
        final before = android.lists.single;
        run(change);
        async.elapse(_second);
        expect(android.lists, hasLength(2));
        expect([
          for (final a in android.lists.last) '${a.id} ${a.sent}',
        ], isNot([for (final a in before) '${a.id} ${a.sent}']));
      });
    }

    scenario('leaves to Android whether each one is light or dark, unless the '
        'person chose', () {
      Set<Brightness?> looks() => {
        for (final alert in android.lists.last) alert.content.brightness,
      };
      play([_entry('a')]);
      start();
      expect(looks(), {null});
      run(() => settings.setAppearance(Appearance.light));
      async.elapse(_second);
      expect(looks(), {Brightness.light});
    });

    scenario('sends them once for several changes in a second', () {
      play([_entry('a')]);
      start();
      for (final style in PatronStyle.values) {
        run(() => settings.setStyle(style));
        async.elapse(const Duration(milliseconds: 100));
      }
      run(() => settings.setLanguage(AppLanguage.spanish));
      async.elapse(const Duration(seconds: 5));
      expect(android.lists, hasLength(2));
      final content = sent().last.content;
      expect(content.look.style, PatronStyle.values.last);
      expect(content.language, AppLanguage.spanish);
      expect(android.alarmChannel, textsIn('es').alertsChannel);
    });

    scenario('sends them when the app comes back to the front', () {
      play([_entry('a')]);
      start();
      async.elapse(const Duration(days: 1));
      expect(android.lists, hasLength(1));
      planner.didChangeAppLifecycleState(AppLifecycleState.hidden);
      planner.didChangeAppLifecycleState(AppLifecycleState.resumed);
      async.elapse(_second);
      expect(android.lists, hasLength(2));
      expect(coming().last.at, DateTime(2027, 1, 5, 8, 10));
    });

    scenario('turning alerts off clears them, and on sends them', () {
      play([_entry('a')]);
      start();
      expect(android.cleared, 0);
      run(() => settings.setAlertsOn(false));
      async.elapse(_second);
      expect(android.cleared, 1);
      // Only once, or it would take away a trial.
      planner.didChangeAppLifecycleState(AppLifecycleState.resumed);
      async.elapse(_second);
      expect(android.cleared, 1);
      expect(android.lists, hasLength(1));
      run(() => settings.setAlertsOn(true));
      async.elapse(_second);
      expect(android.lists, hasLength(2));
    });

    scenario('stopping clears them, and nothing is sent after it', () {
      play([_entry('a')]);
      start();
      run(() => settings.setStyle(PatronStyle.neon));
      run(planner.stop);
      async.elapse(const Duration(minutes: 5));
      expect(android.cleared, 1);
      expect(android.lists, hasLength(1));
      expect(android.calls.last.method, 'clearAll');
    });

    scenario('stopped while it asks, it sends nothing', () {
      play([_entry('a')]);
      final asked = android.holding = Completer<void>();
      start();
      run(planner.stop);
      asked.complete();
      async.elapse(_second);
      expect(android.lists, isEmpty);
      expect(android.cleared, 1);
    });

    scenario('tries again a minute after Android fails', () {
      play([_entry('a')]);
      android.failing = true;
      start();
      expect(android.lists, isEmpty);
      android.failing = false;
      async.elapse(const Duration(minutes: 1));
      expect(android.lists, hasLength(1));
    });

    scenario('has a notice for when 2 days are left', () {
      play([_entry('a')]);
      start();
      final notice = android.lists.last.singleWhere(
        (a) => a.id.startsWith('renew'),
      );
      final sentAt = _eight.add(_second);
      expect(notice.at, DateTime(2027, 1, 3, 8, sentAt.minute, sentAt.second));
      expect(notice.covers, isFalse);
      expect(notice.content.title, textsIn('en').renewTitle);
      expect(notice.content.message, textsIn('en').renewMessage);
    });

    scenario('has no such notice when nothing comes after them', () {
      start();
      expect(android.lists.last, isEmpty);
      play([_entry('a')], until: DateTime(2026, 12, 30));
      async.elapse(_second);
      expect(coming(), hasLength(9));
      expect(android.lists.last, hasLength(sent().length));
    });

    scenario('a warning counts from when it appears', () {
      play([_entry('a', reminder: 3)]);
      start();
      final warning = coming().first;
      expect(warning.at, DateTime(2026, 12, 22, 8, 7));
      expect(warning.covers, isFalse);
      expect(warning.task, isNull);
      final texts = textsIn('en');
      expect(warning.content.message, texts.alertIn(3));
      // On time, and each minute later.
      expect(warning.later, [for (var m = 3; m >= 0; m--) texts.alertIn(m)]);
      expect(coming()[1].later, isEmpty);
    });

    scenario('a task does not say the same twice in a row', () {
      play([
        _entry('a', messages: ['x', 'y', 'z']),
      ]);
      for (final last in ['x', 'y', 'z']) {
        android.last['a'] = last;
        if (last == 'x') {
          start();
        } else {
          planner.didChangeAppLifecycleState(AppLifecycleState.resumed);
          async.elapse(_second);
        }
        final messages = [last, for (final a in coming()) a.content.message];
        expect(messages, hasLength(15));
        for (var i = 1; i < messages.length; i++) {
          expect(messages[i], isNot(messages[i - 1]));
        }
      }
    });

    scenario('an alert that was shown keeps its message, and the next one says '
        'another', () {
      play([
        _entry('a', messages: ['x', 'y', 'z']),
      ]);
      start();
      final shown = coming().first;
      async.elapse(const Duration(minutes: 15));
      for (var i = 0; i < 20; i++) {
        android.lastContents['a'] = jsonEncode({
          ...jsonDecode(shown.sent['content']! as String) as Map,
          'message': 'y',
        });
        planner.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.elapse(_second);
        final again = sent().singleWhere((a) => a.id == shown.id);
        expect(again.content.message, 'y');
        expect(coming().first.content.message, isNot('y'));
      }
      // It does not keep one in another language.
      run(() => settings.setLanguage(AppLanguage.spanish));
      async.elapse(_second);
      final again = sent().singleWhere((a) => a.id == shown.id);
      expect(again.content.message, isNot('y'));
    });

    scenario('one that is due and was not shown yet counts as said', () {
      play([
        _entry('a', messages: ['x', 'y', 'z']),
      ]);
      start();
      async.elapse(const Duration(minutes: 15));
      android.last['a'] = 'x';
      for (var i = 0; i < 20; i++) {
        planner.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.elapse(_second);
        final today = DateTime(2026, 12, 22, 8, 10);
        final due = sent().singleWhere((a) => a.at == today);
        expect(due.content.message, isNot('x'));
        expect(coming().first.content.message, isNot(due.content.message));
      }
    });

    scenario('tells the entry to supervise, as it is now', () {
      play([_entry('a', supervision: _supervision)]);
      android.opened = 'e-a';
      // Closed until now.
      start();
      expect(opened.single!.task.supervision, _supervision);
      android.open('e-a');
      async.elapse(_second);
      expect(opened, hasLength(2));
      run(routines.pause);
      android.open('e-a');
      async.elapse(_second);
      // Not in what plays any more.
      expect(opened.last, isNull);
      android.open('');
      async.elapse(_second);
      expect(opened, hasLength(4));
      expect(opened.last, isNull);
    });
  });

  group('AndroidAlerts', () {
    late FakeAndroid android;
    late AndroidAlerts alerts;
    setUp(() {
      android = FakeAndroid(binding);
      alerts = AndroidAlerts();
    });
    tearDown(() => android.close());

    final content = AlertContent(
      id: 'trial',
      at: _eight,
      title: 'Alerta de prueba',
      message: 'm',
      canSnooze: false,
      language: AppLanguage.spanish,
      look: const Look(),
      brightness: Brightness.dark,
    );

    test('the trial goes to Android, which waits', () async {
      expect(await alerts.trial(content), isTrue);
      final call = android.calls.single;
      expect(call.method, 'tryIn');
      final sent = call.arguments as Map;
      expect(sent['delayMs'], 10000);
      expect(AlertContent.fromJson(sent['content'] as String).id, 'trial');
      expect(android.alarmChannel, textsIn('es').alertsChannel);
    });

    test('a trial while an alert is on the screen is a StateError', () {
      android.showing = true;
      expect(alerts.trial(content), throwsStateError);
    });

    test('names the permissions as Android does', () async {
      android.missing = [
        'notifications',
        'fullScreen',
        'overlay',
        'battery',
        'exactAlarms',
      ];
      expect(await alerts.missing(), AlertPermission.values);
      // One that this version does not know.
      android.missing = ['overlay', 'other'];
      expect(await alerts.missing(), [AlertPermission.overlay]);
      await alerts.open(AlertPermission.fullScreen);
      expect(android.calls.last.method, 'open');
      expect(android.calls.last.arguments, 'fullScreen');
    });

    test('a last message that cannot be read counts as none', () async {
      android.last['a'] = 'x';
      android.lastContents['b'] = '{}';
      final last = await alerts.lastContents();
      expect(last.keys, ['a']);
      expect(last['a']!.message, 'x');
    });

    test('sends the local date and time, whatever the zone', () async {
      final random = Random(1);
      for (var i = 0; i < 50; i++) {
        final at = DateTime(2026, 1, 1 + random.nextInt(365), i % 24, 30);
        await alerts.replaceAll([
          ScheduledAlert(
            content: AlertContent(
              id: 'a',
              at: at,
              title: 'a',
              message: 'm',
              canSnooze: true,
              language: AppLanguage.english,
              look: const Look(),
              brightness: Brightness.light,
            ),
            style: AlertStyle.fullScreen,
          ),
        ]);
        expect(android.lists.last.single.at, at);
        expect(android.lists.last.single.second, isFalse);
      }
    });

    // Only where the clock changes, as in one of the runs of GitHub Actions.
    test('says which pass it is of an hour that repeats', () async {
      final seen = <String>{};
      final hours = [
        for (var h = 0; h < 366 * 24; h++)
          DateTime(2026, 6).add(Duration(hours: h)),
      ];
      await alerts.replaceAll([
        for (final at in hours)
          ScheduledAlert(
            content: AlertContent(
              id: 'a',
              at: at,
              title: 'a',
              message: 'm',
              canSnooze: true,
              language: AppLanguage.english,
              look: const Look(),
              brightness: Brightness.light,
            ),
            style: AlertStyle.notification,
          ),
      ]);
      for (final (i, sent) in android.lists.single.indexed) {
        final wall = '${hours[i]}';
        expect(sent.second, !seen.add(wall), reason: wall);
      }
    });
  });
}
