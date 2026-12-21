import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/components/growing_button.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/l10n/texts.dart';
import 'package:el_patron/screens/entry_screen.dart';
import 'package:el_patron/screens/sign_in_screen.dart';
import 'package:el_patron/sync/sync_runner.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';
import 'signed_in_app.dart';

const phone = Size(390, 844);
const narrow = Size(320, 568);
const desktop = Size(1200, 800);
const english = Locale('en', 'US');

/// The email as Settings shows it, which may break after the @.
const shownEmail = 'ana@\u200Bexample.com';

/// Noon on a Monday, the time of the app in these tests.
final noon = DateTime(2026, 12, 21, 12);

/// The item of the navigation bar for the section with this key name.
Finder item(String section) => find.byKey(ValueKey('go to $section'));

const _sections = ['today', 'routines', 'library', 'settings'];

const workdays = {1, 2, 3, 4, 5};
const evenings = Schedule(
  weekdays: workdays,
  frequency: ExactTimes([ClockTime(17, 30)]),
);

Task task(String id, String name, {Schedule? usual}) => Task(
  id: id,
  name: name,
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: usual,
);

/// A task that never says when it happens.
final reading = task('reading', 'Reading');
final gym = task('gym', 'Gym', usual: evenings);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    await loadTitleFont();
    await loadBodyFont();
  });

  late AppDatabase db;
  late TaskRepository tasks;
  late RoutineRepository routines;
  late FakeAccount account;
  late DateTime clock;

  /// Opens the app as [state] says, on a system in the language of [locale].
  void testAccount(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    AccountState state = const SignedIn(ana),
    bool hasServer = true,
    SyncStatus status = const Synced(null),
    Size size = phone,
    double textScale = 1,
    Locale locale = english,
    Future<void> Function()? before,
    bool inSettings = true,
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    db = AppDatabase(NativeDatabase.memory());
    tasks = TaskRepository(db);
    routines = RoutineRepository(db);
    account = FakeAccount(state: state, hasServer: hasServer);
    account.sync.status.value = status;
    clock = noon;
    await tester.runAsync(() async => before?.call());
    await tester.pumpWidget(
      signedInApp(db, account: account, now: () => clock),
    );
    await tester.pumpAndSettle();
    if (inSettings) await tapOn(tester, item('settings'));
    await body(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
    await tester.runAsync(db.close);
  });

  Future<void> tapText(WidgetTester tester, String text) =>
      tapOn(tester, find.text(text));

  Future<void> show(WidgetTester tester, SyncStatus status) async {
    account.sync.status.value = status;
    await tester.pumpAndSettle();
  }

  /// The button called [label], which may be off.
  GrowingButton button(WidgetTester tester, String label) => tester
      .widget<GrowingButton>(find.widgetWithText(GrowingButton, label).last);

  group('the account in Settings', () {
    testAccount('comes first, with the email', (tester) async {
      expect(find.text('Account'), findsOneWidget);
      expect(find.text(shownEmail), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Account')).dy,
        lessThan(tester.getTopLeft(find.text('Language')).dy),
      );
    });

    for (final (status, text) in [
      (const Synced(null), 'Not synced yet'),
      (Synced(noon.subtract(const Duration(seconds: 20))), 'Synced just now'),
      (Synced(noon.subtract(const Duration(minutes: 2))), 'Synced 2 min ago'),
      (Synced(noon.subtract(const Duration(hours: 3))), 'Synced 3 hours ago'),
      (Synced(noon.subtract(const Duration(days: 2))), 'Synced 2 days ago'),
      (const Syncing(), 'Syncing…'),
      (const WaitingForInternet(0), 'Waiting for internet'),
      (const WaitingForInternet(1), 'Waiting for internet, 1 change to send'),
      (const WaitingForInternet(3), 'Waiting for internet, 3 changes to send'),
      (const SignInAgain(), 'Sign in again to sync'),
      (const UpdateApp(), 'Update the app to sync'),
      (const SyncFailed(), 'The sync failed. It tries again by itself.'),
    ]) {
      testAccount('says "$text"', status: status, (tester) async {
        expect(find.text(text), findsOneWidget);
      });
    }

    testAccount(
      'the time of the last sync moves on',
      status: Synced(noon.subtract(const Duration(minutes: 2))),
      (tester) async {
        clock = noon.add(const Duration(minutes: 3));
        await tester.pump(const Duration(minutes: 1));
        expect(find.text('Synced 5 min ago'), findsOneWidget);
      },
    );

    testAccount('a long email breaks after the @', size: narrow, textScale: 2, (
      tester,
    ) async {
      final email = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text(shownEmail),
          matching: find.byType(RichText),
        ),
      );
      int lineOf(String part) {
        final start = shownEmail.indexOf(part);
        final boxes = email.getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + part.length),
        );
        final lines = {for (final box in boxes) box.top.round()};
        expect(lines, hasLength(1), reason: '"$part" is split');
        return lines.single;
      }

      expect(lineOf('ana@'), lessThan(lineOf('example.com')));
    });

    testAccount('syncs now when asked', (tester) async {
      await tapText(tester, 'Sync now');
      expect(account.sync.asked, 1);
    });

    testAccount(
      'a failed sync can be tried again',
      status: const SyncFailed(),
      (tester) async {
        expect(find.text('Sync now'), findsNothing);
        await tapText(tester, 'Try again');
        expect(account.sync.asked, 1);
      },
    );

    testAccount(
      'while it syncs, it cannot be asked to sync',
      status: const Syncing(),
      (tester) async {
        expect(find.text('Sync now'), findsNothing);
      },
    );

    testAccount(
      'after the session ended, it offers to sign in again and not to delete',
      state: const SessionExpired('ana@example.com'),
      (tester) async {
        expect(find.text(shownEmail), findsOneWidget);
        expect(find.text('Sign out'), findsOneWidget);
        expect(find.text('Delete account'), findsNothing);
        expect(find.text('Sync now'), findsNothing);
        // Here and in the notice of the section.
        expect(find.text('Sign in again to sync'), findsNWidgets(2));
      },
    );

    testAccount(
      'without a server, it says that the sync waits for another opening',
      state: const SessionExpired('ana@example.com'),
      hasServer: false,
      (tester) async {
        expect(find.text('Sign in again to sync'), findsNothing);
        expect(
          find.text(
            'Sync is off on this device until the app opens again. Your data '
            'stays here.',
          ),
          findsNWidgets(2),
        );
        expect(find.text('Sign out'), findsOneWidget);
      },
    );
  });

  group('signing out', () {
    testAccount('first sends what is left, then asks', (tester) async {
      await tapText(tester, 'Sign out');
      expect(account.asked, ['tryToEmpty']);
      expect(find.text('Sign out?'), findsOneWidget);
      expect(find.textContaining('would be lost'), findsNothing);
      expect(
        find.textContaining('deleted from this device. It stays in your'),
        findsOneWidget,
      );
      await tapOn(tester, find.widgetWithText(GrowingButton, 'Sign out').last);
      expect(account.asked, ['tryToEmpty', 'signOut']);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testAccount('with changes left, says how many would be lost', (
      tester,
    ) async {
      account.pending = 2;
      await tapText(tester, 'Sign out');
      expect(
        find.textContaining(
          '2 changes could not be sent, and they would be lost.',
        ),
        findsOneWidget,
      );
      await tapText(tester, 'Stay signed in');
      expect(account.asked, ['tryToEmpty']);
      expect(find.text(shownEmail), findsOneWidget);
    });

    testAccount('with one change left, says it', (tester) async {
      account.pending = 1;
      await tapText(tester, 'Sign out');
      expect(
        find.textContaining(
          '1 change could not be sent, and it would be lost.',
        ),
        findsOneWidget,
      );
    });

    testAccount('keeps the person in Settings while it sends', (tester) async {
      account.emptying = Completer();
      await tapText(tester, 'Sign out');
      expect(find.text('One moment…'), findsOneWidget);
      expect(button(tester, 'One moment…').onPressed, isNull);
      expect(button(tester, 'Delete account').onPressed, isNull);
      await tapOn(tester, item('today'));
      expect(find.text('Account'), findsOneWidget);
      account.emptying!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Sign out?'), findsOneWidget);
    });

    testAccount('asks again when more changes were left meanwhile', (
      tester,
    ) async {
      account.pending = 1;
      await tapText(tester, 'Sign out');
      expect(find.textContaining('1 change could not be sent'), findsOneWidget);
      account.pending = 2;
      await tapOn(tester, find.widgetWithText(GrowingButton, 'Sign out').last);
      expect(account.asked, ['tryToEmpty', 'signOut refused']);
      expect(
        find.textContaining('2 changes could not be sent'),
        findsOneWidget,
      );
      await tapOn(tester, find.widgetWithText(GrowingButton, 'Sign out').last);
      expect(account.asked.last, 'signOut');
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testAccount('says so when it fails', (tester) async {
      account.failure = Exception('no disk');
      await tapText(tester, 'Sign out');
      await tapOn(tester, find.widgetWithText(GrowingButton, 'Sign out').last);
      expect(find.text('You were not signed out'), findsOneWidget);
      expect(find.text(shownEmail), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 10));
    });
  });

  group('deleting the account', () {
    Finder confirmation() => field('Type ana@example.com to confirm');

    testAccount('warns, and needs the email', (tester) async {
      await tapText(tester, 'Delete account');
      expect(find.text('Delete your account?'), findsOneWidget);
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(find.textContaining('Google'), findsOneWidget);
      expect(button(tester, 'Delete').onPressed, isNull);

      await type(tester, 'Type ana@example.com to confirm', 'ana@example.co');
      expect(button(tester, 'Delete').onPressed, isNull);
      await tester.tap(find.widgetWithText(GrowingButton, 'Delete').last);
      await tester.pumpAndSettle();
      expect(account.asked, isEmpty);
      expect(confirmation(), findsOneWidget);
    });

    testAccount('with the right email, deletes it', (tester) async {
      await tapText(tester, 'Delete account');
      // As the server compares them.
      await type(
        tester,
        'Type ana@example.com to confirm',
        ' Ana@Example.COM ',
      );
      expect(button(tester, 'Delete').onPressed, isNotNull);
      await tapOn(tester, find.widgetWithText(GrowingButton, 'Delete').last);
      expect(account.asked, ['deleteAccount']);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testAccount('can be cancelled', (tester) async {
      await tapText(tester, 'Delete account');
      await tapText(tester, 'Keep it');
      expect(account.asked, isEmpty);
      expect(find.text('Delete your account?'), findsNothing);
    });

    testAccount('without internet, says so and keeps everything', (
      tester,
    ) async {
      account.failure = const AuthRefused(AuthProblem.offline);
      await tapText(tester, 'Delete account');
      await type(tester, 'Type ana@example.com to confirm', 'ana@example.com');
      await tapOn(tester, find.widgetWithText(GrowingButton, 'Delete').last);
      expect(find.text('The account was not deleted'), findsOneWidget);
      expect(
        find.text(
          'The server cannot be reached. Check your internet and try again.',
        ),
        findsOneWidget,
      );
      expect(find.text(shownEmail), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 30));
    });
  });

  group('after the session ended', () {
    const expired = SessionExpired('ana@example.com');

    for (final section in _sections) {
      testAccount(
        '$section says to sign in again',
        state: expired,
        inSettings: false,
        (tester) async {
          await tapOn(tester, item(section));
          expect(
            find.widgetWithText(GrowingButton, 'Sign in again to sync'),
            // Settings also has it in the account.
            findsNWidgets(section == 'settings' ? 2 : 1),
          );
          expect(find.textContaining('Your session ended.'), findsOneWidget);
        },
      );
    }

    testAccount(
      'the notice opens signing in, with the email and a way back',
      state: expired,
      inSettings: false,
      (tester) async {
        await tapText(tester, 'Sign in again to sync');
        expect(find.byType(SignInScreen), findsOneWidget);
        expect(textIn(tester, 'Email'), 'ana@example.com');
        // Another account would not be accepted.
        expect(find.text('Create an account'), findsNothing);
        await tapText(tester, 'Back');
        expect(find.byType(SignInScreen), findsNothing);
        expect(find.text('Today'), findsWidgets);
      },
    );

    testAccount(
      'the notice goes once signed in again',
      state: expired,
      inSettings: false,
      (tester) async {
        await tapText(tester, 'Sign in again to sync');
        account.state.value = const SignedIn(ana);
        await tester.pumpAndSettle();
        expect(find.byType(SignInScreen), findsNothing);
        expect(find.text('Sign in again to sync'), findsNothing);
      },
    );

    testAccount('signed in, there is no notice', inSettings: false, (
      tester,
    ) async {
      expect(find.textContaining('Your session ended.'), findsNothing);
    });
  });

  group('tasks left without days or hours', () {
    Future<void> sync(
      WidgetTester tester,
      Future<void> Function() download,
    ) async {
      account.sync.status.value = const Syncing();
      await tester.pumpAndSettle();
      await tester.runAsync(download);
      await tester.pumpAndSettle();
      account.sync.status.value = Synced(noon);
      await tester.pumpAndSettle();
    }

    Future<void> saveWeek(List<RoutineEntry> entries) async {
      await tasks.save(reading);
      await tasks.save(gym);
      await routines.save(Routine(id: 'week', name: 'Week', entries: entries));
    }

    testAccount(
      'after a sync, one notice says how many are new',
      inSettings: false,
      before: () => saveWeek([RoutineEntry(id: 'old', task: reading)]),
      (tester) async {
        expect(find.textContaining('without days or hours'), findsNothing);
        await sync(
          tester,
          () => saveWeek([
            RoutineEntry(id: 'old', task: reading),
            RoutineEntry(id: 'new-1', task: reading),
            RoutineEntry(
              id: 'new-2',
              task: gym,
              ownSchedule: const Schedule(
                weekdays: {},
                frequency: ExactTimes([ClockTime(9, 0)]),
              ),
            ),
            RoutineEntry(id: 'fine', task: gym),
          ]),
        );
        await tester.pumpAndSettle();
        const text =
            'After a sync, 2 tasks in Week were left without days or hours. '
            'They will not alert until you choose when.';
        expect(find.text(text), findsOneWidget);
        await tapOn(tester, item('settings'));
        expect(find.text(text), findsOneWidget);

        await tapText(tester, 'Got it');
        expect(find.text(text), findsNothing);
        await tapOn(tester, item('today'));
        expect(find.text(text), findsNothing);
      },
    );

    testAccount(
      'a sync that leaves none new says nothing',
      inSettings: false,
      before: () => saveWeek([RoutineEntry(id: 'old', task: reading)]),
      (tester) async {
        await sync(
          tester,
          () => saveWeek([
            RoutineEntry(id: 'old', task: reading),
            RoutineEntry(id: 'fine', task: gym),
          ]),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('without days or hours'), findsNothing);
      },
    );

    testAccount(
      'one chosen meanwhile is no longer counted',
      inSettings: false,
      before: () => saveWeek([]),
      (tester) async {
        await sync(
          tester,
          () => saveWeek([
            RoutineEntry(id: 'new-1', task: reading),
            RoutineEntry(id: 'new-2', task: reading),
          ]),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('2 tasks in Week'), findsOneWidget);
        await tester.runAsync(
          () => saveWeek([
            RoutineEntry(id: 'new-1', task: reading),
            RoutineEntry(id: 'new-2', task: reading, ownSchedule: evenings),
          ]),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('1 task in Week was left'), findsOneWidget);
      },
    );

    testAccount(
      'the notice is not in the pages over the sections',
      inSettings: false,
      before: () => saveWeek([]),
      (tester) async {
        await sync(
          tester,
          () => saveWeek([RoutineEntry(id: 'new-1', task: reading)]),
        );
        await tester.pumpAndSettle();
        await tapOn(tester, item('routines'));
        await tapText(tester, 'Week');
        expect(find.textContaining('without days or hours'), findsNothing);
        await tapText(tester, 'Choose when');
        expect(find.byType(EntryScreen), findsOneWidget);
      },
    );
  });

  group('fits', () {
    final statuses = <SyncStatus>[
      const Synced(null),
      Synced(noon.subtract(const Duration(minutes: 2))),
      const Syncing(),
      const WaitingForInternet(12),
      const UpdateApp(),
      const SyncFailed(),
    ];

    for (final (size, textScale, locale) in inEveryLanguage([
      (narrow, 2),
      (phone, 1),
      (desktop, 1),
    ])) {
      final where = '${locale.languageCode} at $size x$textScale';

      testAccount(
        'every status in $where',
        size: size,
        textScale: textScale,
        locale: locale,
        (tester) async {
          for (final status in statuses) {
            await show(tester, status);
            await expectFits(tester);
          }
        },
      );

      testAccount(
        'the session ended in $where',
        state: const SessionExpired('ana@example.com'),
        size: size,
        textScale: textScale,
        locale: locale,
        (tester) async {
          await expectFits(tester);
          for (final section in _sections) {
            await tapOn(tester, item(section));
            await expectFits(tester);
          }
          final texts = lookupAppTexts(locale);
          await tapOn(tester, find.text(texts.signInAgainToSync).first);
          await expectFits(tester);
        },
      );

      testAccount(
        'the dialogs in $where',
        size: size,
        textScale: textScale,
        locale: locale,
        (tester) async {
          final texts = lookupAppTexts(locale);
          account.pending = 3;
          await tapText(tester, texts.signOut);
          await expectFits(tester);
          await tapText(tester, texts.staySignedIn);
          await tapText(tester, texts.deleteAccount);
          await expectFits(tester);
          await tapOn(tester, find.byType(ShadInput));
          await expectFits(tester);
        },
      );
    }
  });
}
