import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:el_patron/account/account.dart';
import 'package:el_patron/app.dart';
import 'package:el_patron/components/boss.dart';
import 'package:el_patron/components/problem_notice.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/sync_store.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/screens/home_screen.dart';
import 'package:el_patron/screens/sign_in_screen.dart';
import 'package:el_patron/sync/sync_runner.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../account/fake_auth_api.dart';
import '../components/harness.dart';
import '../sync/device.dart' show task;
import '../sync/fake_sync_api.dart';
import 'signed_in_app.dart' show FakeSync;

const phone = Size(390, 844);
const narrow = Size(320, 568);
const spanish = Locale('es', 'MX');
const english = Locale('en', 'US');
const email = 'ana@example.com';

/// Finds its data only when [failure] is null.
class _Store extends SyncStore {
  _Store(super.db);

  Object? failure;

  @override
  Future<String?> owner() async {
    if (failure case final failure?) throw failure;
    return super.owner();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    await loadTitleFont();
    await loadBodyFont();
  });

  late AppDatabase db;
  late FakeAccounts accounts;
  late FakeAuthApi auth;
  late _Store store;
  late Account account;

  /// Opens the app without an account, on a system in the language of [locale].
  void testSignIn(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    Locale locale = english,
    Size size = phone,
    double textScale = 1,
    Future<void> Function()? before,
    Person? session,
    bool emailCodes = true,
  }) => testWidgets(name, (tester) async {
    setView(tester, size: size, textScale: textScale);
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    db = AppDatabase(NativeDatabase.memory());
    accounts = FakeAccounts();
    auth = FakeAuthApi(accounts, FakeSessionFile()..person = session);
    store = _Store(db);
    account = Account(
      auth,
      store,
      SyncRunner(store, FakeSyncApi(FakeServer())),
    );
    await tester.runAsync(() async {
      await SettingsRepository(db).setOnboardingSeen();
      await before?.call();
    });
    await tester.pumpWidget(
      ElPatronApp(
        database: db,
        account: account,
        now: () => tester.binding.clock.now(),
        emailCodes: emailCodes,
      ),
    );
    await tester.pumpAndSettle();
    await body(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
    await tester.runAsync(() async {
      unawaited(account.dispose());
      await db.close();
    });
    await tester.pump(const Duration(seconds: 1));
  });

  Future<void> tapText(WidgetTester tester, String text) =>
      tapOn(tester, find.text(text));
  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  void expectHome() {
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(SignInScreen), findsNothing);
  }

  /// The only problem on the page.
  void expectProblem(WidgetTester tester, String text) => expect(
    tester.widget<ProblemNotice>(find.byType(ProblemNotice)).message,
    text,
  );

  Future<void> signIn(
    WidgetTester tester, {
    String password = 'password',
  }) async {
    await type(tester, 'Email', email);
    await type(tester, 'Password', password);
    await tapText(tester, 'Sign in');
  }

  /// Goes to the code of a new account.
  Future<void> create(WidgetTester tester) async {
    await tapText(tester, 'Create an account');
    await type(tester, 'Email', email);
    await type(tester, 'Password', 'password');
    await tapText(tester, 'Create account');
  }

  testSignIn('shows the boss, and keeps its fields', (tester) async {
    expect(find.byType(Boss), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(field('Email'), findsOneWidget);
    expect(field('Password'), findsOneWidget);
  });

  group('the whole path in Spanish', () {
    testSignIn('creating an account', locale: spanish, (tester) async {
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.bySemanticsLabel('El Patrón'), findsOneWidget);
      expect(
        find.text(
          'Con una cuenta, tus tareas y rutinas son las mismas en tu celular '
          'y en tu PC.',
        ),
        findsOneWidget,
      );
      await tapText(tester, 'Crear una cuenta');
      await type(tester, 'Correo', email);
      await type(tester, 'Contraseña', 'password');
      await tapText(tester, 'Crear cuenta');
      expect(auth.sent, [email]);
      expect(
        find.text('Escribe el código que llegue a $email.'),
        findsOneWidget,
      );
      expect(
        find.text(
          '¿No llega el código? Quizá ya tienes una cuenta: entra con Google '
          'o recupera tu contraseña.',
        ),
        findsOneWidget,
      );
      await type(tester, 'Código', FakeAuthApi.code);
      await tapText(tester, 'Confirmar');
      expectHome();
      expect(account.state.value, isA<SignedIn>());
    });

    testSignIn(
      'signing in',
      locale: spanish,
      before: () async => accounts.create(email),
      (tester) async {
        await type(tester, 'Correo', email);
        await type(tester, 'Contraseña', 'password');
        await tapText(tester, 'Iniciar sesión');
        expectHome();
      },
    );

    testSignIn(
      'recovering the password',
      locale: spanish,
      before: () async => accounts.create(email, password: 'forgotten'),
      (tester) async {
        await type(tester, 'Correo', email);
        await tapText(tester, '¿Olvidaste tu contraseña?');
        expect(textIn(tester, 'Correo'), email);
        await tapText(tester, 'Enviar código');
        expect(auth.sent, [email]);
        await type(tester, 'Código', FakeAuthApi.code);
        await type(tester, 'Contraseña nueva', 'new password');
        await tapText(tester, 'Guardar y entrar');
        expectHome();
        await tester.runAsync(() => auth.signIn(email, 'new password'));
      },
    );
  });

  group('a problem says what to do', () {
    const inSignIn = {
      AuthProblem.wrongPassword:
          'That email or password is not right. Check both, or recover your '
          'password.',
      AuthProblem.weakPassword: 'Use a password of 8 to 72 characters.',
      AuthProblem.invalidEmail:
          'Check your email. It should look like name@example.com.',
      AuthProblem.wrongCode:
          'That code is wrong or no longer works. Check the last email, or '
          'ask for another code.',
      AuthProblem.codeStillWorks:
          'Your code was accepted and still works, so no other was sent. Type '
          'it again.',
      AuthProblem.offline:
          'The server cannot be reached. Check your internet and try again.',
      AuthProblem.tooMany:
          'Too many attempts. Wait a few minutes and try again.',
      AuthProblem.cancelled:
          'You did not finish signing in with Google. Try again, or use your '
          'email.',
      AuthProblem.otherAccount:
          'The data on this device belongs to another account. Sign out of '
          'that one first.',
      AuthProblem.unavailable:
          'Signing in does not work on this device right now. Your data is '
          'safe here. Close the app and open it again later.',
      AuthProblem.unknown:
          'Something failed. Try again. If it keeps failing, close the app '
          'and open it again.',
    };
    for (final MapEntry(key: problem, value: text) in inSignIn.entries) {
      testSignIn(problem.name, (tester) async {
        auth.problem = problem;
        await signIn(tester);
        expectProblem(tester, text);
        expect(find.byType(HomeScreen), findsNothing);
        // It goes away with the next try.
        auth.problem = null;
        accounts.create(email);
        await tapText(tester, 'Sign in');
        expectHome();
      });
    }

    test('every one has a text', () {
      expect({
        ...inSignIn.keys,
        AuthProblem.notConfirmed,
      }, AuthProblem.values.toSet());
    });

    testSignIn('what is missing asks nothing of the server', (tester) async {
      await tapText(tester, 'Sign in');
      expect(find.text(inSignIn[AuthProblem.invalidEmail]!), findsOneWidget);
      await type(tester, 'Email', email);
      await tapText(tester, 'Sign in');
      expect(find.text('Type your password.'), findsOneWidget);
      await tapText(tester, 'Create an account');
      expect(find.byType(ProblemNotice), findsNothing);
      await type(tester, 'Password', 'password');
      await tapText(tester, 'Create account');
      final asked = auth.requests;
      await tapText(tester, 'Confirm');
      expect(find.text('Type the code from the email.'), findsOneWidget);
      expect(auth.requests, asked);
      expect(asked, 1);
    });
  });

  group('an email that was never confirmed', () {
    testSignIn('gets another code and goes on', (tester) async {
      await create(tester);
      await back(tester);
      await back(tester);
      await signIn(tester);
      expect(auth.sent, [email, email]);
      expect(
        find.text('This email was never confirmed, so we sent it a new code.'),
        findsOneWidget,
      );
      await type(tester, 'Code', FakeAuthApi.code);
      await tapText(tester, 'Confirm');
      expectHome();
    });

    testSignIn('also when the code cannot be sent yet', (tester) async {
      await create(tester);
      await back(tester);
      await back(tester);
      auth.resendProblem = AuthProblem.tooMany;
      await signIn(tester);
      expect(
        find.text('Too many attempts. Wait a few minutes and try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('we sent it'), findsNothing);
      // The one before may still work.
      await type(tester, 'Code', FakeAuthApi.code);
      await tapText(tester, 'Confirm');
      expectHome();
    });
  });

  group('without email codes', () {
    testSignIn(
      'signs in with an email and its password, or with Google',
      emailCodes: false,
      before: () async => accounts.create(email),
      (tester) async {
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Create an account'), findsNothing);
        expect(find.text('Forgot your password?'), findsNothing);
        await signIn(tester);
        expectHome();
      },
    );

    testSignIn('a wrong password offers no recovery', emailCodes: false, (
      tester,
    ) async {
      await signIn(tester);
      expectProblem(
        tester,
        'That email or password is not right. Check both, or continue with '
        'Google.',
      );
      expect(find.text('Forgot your password?'), findsNothing);
    });

    testSignIn(
      'an email that was never confirmed gets no code',
      emailCodes: false,
      before: () => auth.signUp(email, 'password'),
      (tester) async {
        await signIn(tester);
        expect(auth.sent, [email]);
        expectProblem(
          tester,
          'This email was never confirmed. Continue with Google using this '
          'email.',
        );
        expect(find.text('Code'), findsNothing);
        expect(find.byType(HomeScreen), findsNothing);
      },
    );

    testSignIn(
      'signing in again offers no recovery',
      emailCodes: false,
      before: () async {
        accounts.create(email);
        await store.setOwner('person-1', email);
      },
      (tester) async {
        await tapText(tester, 'Sign in again to sync');
        expect(find.text('Forgot your password?'), findsNothing);
        await type(tester, 'Password', 'password');
        await tapText(tester, 'Sign in');
        expect(account.state.value, isA<SignedIn>());
      },
    );

    for (final locale in [english, spanish]) {
      testSignIn(
        'fits at 320 px and 2.0 text in ${locale.languageCode}',
        emailCodes: false,
        locale: locale,
        size: narrow,
        textScale: 2,
        before: () => auth.signUp(email, 'password'),
        (tester) async {
          final semantics = tester.ensureSemantics();
          final t = textsIn(locale.languageCode);
          await expectFits(tester);
          await type(tester, t.email, email);
          await type(tester, t.password, 'wrong');
          await tapText(tester, t.signIn);
          await expectFits(tester);
          await type(tester, t.password, 'password');
          await tapText(tester, t.signIn);
          expect(find.byType(ProblemNotice).hitTestable(), findsOneWidget);
          await expectFits(tester);
          semantics.dispose();
        },
      );
    }
  });

  group('two quick touches send one request', () {
    Future<void> touchTwice(WidgetTester tester, String label) async {
      final asked = auth.requests;
      auth.answer = Completer();
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      final at = tester.getCenter(find.text(label));
      await tester.tapAt(at);
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(auth.requests, asked + 1);
      expect(find.text('One moment…'), findsOneWidget);
      // Nothing leaves before the answer.
      await back(tester);
      auth.answer!.complete();
      auth.answer = null;
      await tester.pumpAndSettle();
      expect(auth.requests, asked + 1);
    }

    testSignIn('creating an account', (tester) async {
      await tapText(tester, 'Create an account');
      await type(tester, 'Email', email);
      await type(tester, 'Password', 'password');
      await touchTwice(tester, 'Create account');
      await tester.pump(const Duration(seconds: 61));
      await touchTwice(tester, 'Send another code');
      expect(auth.sent, hasLength(2));
      await type(tester, 'Code', FakeAuthApi.code);
      await touchTwice(tester, 'Confirm');
      expectHome();
    });

    testSignIn('recovering', before: () async => accounts.create(email), (
      tester,
    ) async {
      await tapText(tester, 'Forgot your password?');
      await type(tester, 'Email', email);
      await touchTwice(tester, 'Send code');
      await type(tester, 'Code', FakeAuthApi.code);
      await type(tester, 'New password', 'new password');
      await touchTwice(tester, 'Save and sign in');
      expectHome();
    });

    testSignIn('signing in', before: () async => accounts.create(email), (
      tester,
    ) async {
      await type(tester, 'Email', email);
      await type(tester, 'Password', 'password');
      await touchTwice(tester, 'Sign in');
      expectHome();
    });
  });

  group('Google', () {
    const waiting =
        'Continue in the browser, and come back here when you finish.';

    testSignIn('is cancelled and tried again', (tester) async {
      final ana = accounts.create(email);
      await type(tester, 'Email', 'typed@example.com');
      await tapText(tester, 'Continue with Google');
      expect(find.text(waiting), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);
      expect(auth.googleRequests, 1);

      await tapText(tester, 'Cancel');
      expect(find.text(waiting), findsNothing);
      // The person knows.
      expect(find.byType(ProblemNotice), findsNothing);
      expect(textIn(tester, 'Email'), 'typed@example.com');

      await tapText(tester, 'Continue with Google');
      expect(auth.googleRequests, 2);
      auth.returnFromGoogle(ana);
      await tester.pumpAndSettle();
      expectHome();
    });

    testSignIn('is cancelled by the back button', (tester) async {
      await tapText(tester, 'Continue with Google');
      await back(tester);
      expect(find.text(waiting), findsNothing);
      expect(find.text('Sign in'), findsOneWidget);
    });

    testSignIn('says so when it was cancelled in the browser', (tester) async {
      await tapText(tester, 'Continue with Google');
      auth.cancelGoogle();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('You did not finish signing in with Google.'),
        findsOneWidget,
      );
    });

    testSignIn('is offered to who gets no code', (tester) async {
      await create(tester);
      await tapText(tester, 'Continue with Google');
      expect(find.text(waiting), findsOneWidget);
      auth.returnFromGoogle(accounts.create('google@example.com'));
      await tester.pumpAndSettle();
      expectHome();
    });
  });

  group('the code', () {
    testSignIn('can be sent again after a minute', (tester) async {
      await create(tester);
      expect(find.text('You can ask for another code in 60 s'), findsOneWidget);
      expect(find.text('Send another code'), findsNothing);
      await tester.pump(const Duration(seconds: 15));
      expect(find.text('You can ask for another code in 45 s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 45));
      await tapText(tester, 'Send another code');
      expect(auth.sent, hasLength(2));
      expect(
        find.textContaining('Only the last one works').hitTestable(),
        findsOneWidget,
      );
      expect(find.textContaining('another code in'), findsOneWidget);
    });

    testSignIn('is not said to be sent when it was not', (tester) async {
      await create(tester);
      await type(tester, 'Code', FakeAuthApi.code);
      await tester.pump(const Duration(seconds: 60));
      auth.resendProblem = AuthProblem.codeStillWorks;
      await tapText(tester, 'Send another code');
      expect(find.textContaining('so no other was sent'), findsOneWidget);
      expect(find.textContaining('Only the last one works'), findsNothing);
      expect(textIn(tester, 'Code'), FakeAuthApi.code);
      await tapText(tester, 'Confirm');
      expectHome();
    });

    testSignIn('that still works is typed after creating it again', (
      tester,
    ) async {
      await tapText(tester, 'Create an account');
      await type(tester, 'Email', email);
      await type(tester, 'Password', 'password');
      auth.problem = AuthProblem.codeStillWorks;
      await tapText(tester, 'Create account');
      expect(find.text('Code'), findsOneWidget);
      expect(find.textContaining('so no other was sent'), findsOneWidget);
      expect(find.textContaining('another code in'), findsNothing);
    });

    testSignIn('typed stays when the account is created again', (tester) async {
      await create(tester);
      await type(tester, 'Code', FakeAuthApi.code);
      await back(tester);
      auth.problem = AuthProblem.codeStillWorks;
      await tapText(tester, 'Create account');
      expect(find.textContaining('so no other was sent'), findsOneWidget);
      expect(textIn(tester, 'Code'), FakeAuthApi.code);
      auth.problem = null;
      await tapText(tester, 'Confirm');
      expectHome();
    });

    testSignIn('of a new account is not mixed with one to recover', (
      tester,
    ) async {
      await create(tester);
      await tapText(tester, 'Recover password');
      await type(tester, 'Email', 'other@example.com');
      await tapText(tester, 'Send code');
      expect(find.textContaining('other@example.com has'), findsOneWidget);
      await back(tester);
      expect(find.text('Send code'), findsOneWidget);
      await back(tester);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('Confirm'), findsNothing);
    });

    testSignIn('takes ten digits at most', (tester) async {
      await create(tester);
      await type(tester, 'Code', '1234 5678 9012');
      expect(textIn(tester, 'Code'), '1234567890');
    });

    testSignIn('takes only digits, also pasted with spaces', (tester) async {
      await create(tester);
      await type(tester, 'Code', 'a 123 456\n');
      expect(textIn(tester, 'Code'), '123456');
    });

    testSignIn('looks the same for an email that has an account', (
      tester,
    ) async {
      Iterable<String?> texts() =>
          tester.widgetList<Text>(find.byType(Text)).map((text) => text.data);
      await create(tester);
      final withoutAccount = texts().toList();
      await back(tester);
      accounts.create(email);
      await tapText(tester, 'Create account');
      expect(texts(), withoutAccount);
      expect(auth.sent, hasLength(1));
    });
  });

  testSignIn('going back keeps the email', (tester) async {
    await create(tester);
    await tapText(tester, 'Recover password');
    expect(textIn(tester, 'Email'), email);
    await back(tester);
    expect(find.text('Confirm'), findsOneWidget);
    await back(tester);
    expect(textIn(tester, 'Email'), email);
    await back(tester);
    await tapText(tester, 'Forgot your password?');
    await tapText(tester, 'Send code');
    for (final step in ['Send code', 'Sign in']) {
      await tapText(tester, 'Back');
      expect(find.text(step), findsOneWidget);
      expect(textIn(tester, 'Email'), email);
    }
  });

  testSignIn('the password can be shown and hidden', (tester) async {
    final semantics = tester.ensureSemantics();
    await type(tester, 'Password', 'my password');
    EditableText password() => tester.widget<EditableText>(field('Password'));
    expect(password().obscureText, isTrue);
    await tapOn(tester, find.bySemanticsLabel('Show password'));
    expect(password().obscureText, isFalse);
    expect(password().autocorrect, isFalse);
    expect(password().enableSuggestions, isFalse);
    expect(password().enableIMEPersonalizedLearning, isFalse);
    expect(textIn(tester, 'Password'), 'my password');
    await tapOn(tester, find.bySemanticsLabel('Hide password'));
    expect(password().obscureText, isTrue);
    semantics.dispose();
  });

  testSignIn('Enter moves on and then sends', (tester) async {
    accounts.create(email);
    await type(tester, 'Email', email);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(hasFocus(tester, 'Password'), isTrue);
    await type(tester, 'Password', 'password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expectHome();
  });

  testSignIn('the password managers know each field', (tester) async {
    Iterable<String>? hints(String name) =>
        tester.widget<EditableText>(field(name)).autofillHints;
    expect(hints('Email'), contains(AutofillHints.username));
    expect(hints('Password'), [AutofillHints.password]);
    await tapText(tester, 'Create an account');
    expect(hints('Password'), [AutofillHints.newPassword]);

    Iterable<Object?> saved() => tester.testTextInput.log
        .where((call) => call.method == 'TextInput.finishAutofillContext')
        .map((call) => call.arguments);
    await type(tester, 'Email', email);
    await type(tester, 'Password', 'password');
    await tapText(tester, 'Create account');
    expect(saved(), contains(true));
    tester.testTextInput.log.clear();
    expect(hints('Code'), [AutofillHints.oneTimeCode]);
    await tapText(tester, 'Recover password');
    // What was not accepted is not saved.
    expect(saved(), everyElement(isFalse));
  });

  group('the app', () {
    testSignIn(
      'opens at home when the session expired',
      before: () => store.setOwner('person-1', email),
      (tester) async {
        expect(account.state.value, const SessionExpired(email));
        expectHome();
      },
    );

    testSignIn(
      'opens at home with a session',
      session: const Person(id: 'person-1', email: email),
      (tester) async => expectHome(),
    );

    testSignIn(
      'can be opened again after a failure',
      before: () async {
        await store.setOwner('person-1', email);
        store.failure = Exception('no disk');
      },
      (tester) async {
        expect(find.byType(HomeScreen), findsNothing);
        expect(find.byType(SignInScreen), findsNothing);
        expect(
          find.textContaining('Your data could not be opened.'),
          findsOneWidget,
        );
        await tapText(tester, 'Try again');
        expect(find.text('Try again'), findsOneWidget);
        store.failure = null;
        await tapText(tester, 'Try again');
        expectHome();
      },
    );

    testSignIn(
      'signing in again after the session expired goes back home',
      before: () async {
        accounts.create(email);
        await store.setOwner('person-1', email);
      },
      (tester) async {
        await tapText(tester, 'Sign in again to sync');
        expect(textIn(tester, 'Email'), email);
        await type(tester, 'Password', 'password');
        await tapText(tester, 'Sign in');
        expect(account.state.value, isA<SignedIn>());
        expectHome();
        expect(find.text('Sign in again to sync'), findsNothing);
      },
    );

    testSignIn(
      'signing in again with another account says to sign out first',
      before: () async {
        accounts.create(email);
        accounts.create('bea@example.com');
        await store.setOwner('person-1', email);
      },
      (tester) async {
        await tapText(tester, 'Sign in again to sync');
        await type(tester, 'Email', 'bea@example.com');
        await type(tester, 'Password', 'password');
        await tapText(tester, 'Sign in');
        expectProblem(
          tester,
          'The data on this device belongs to another account. Sign out of '
          'that one first.',
        );
        expect(account.state.value, const SessionExpired(email));
        await tapText(tester, 'Back');
        expectHome();
      },
    );

    testSignIn('goes back to signing in, over any page', (tester) async {
      accounts.create(email);
      await tester.runAsync(() => TaskRepository(db).save(task('gym')));
      await signIn(tester);
      await tapOn(tester, find.byKey(const ValueKey('go to library')));
      await tapOn(tester, find.text('gym'));
      expect(find.byType(HomeScreen), findsNothing);
      unawaited(account.signOut());
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.text('Sign in').hitTestable(), findsOneWidget);
      expect(textIn(tester, 'Email'), isEmpty);
    });
  });

  testWidgets('only the background shows until the account opens', (
    tester,
  ) async {
    setView(tester);
    final opened = Completer<void>();
    db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(SettingsRepository(db).setOnboardingSeen);
    final slow = _SlowAccount(opened.future);
    await tester.pumpWidget(ElPatronApp(database: db, account: slow));
    await tester.pumpAndSettle();
    expect(find.byType(Text), findsNothing);
    opened.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
    await tester.runAsync(db.close);
  });

  for (final (size, textScale, locale) in inEveryLanguage([
    (narrow, 2.0),
    (const Size(900, 412), 2.0),
    (const Size(1200, 800), 1.0),
  ])) {
    testSignIn(
      'every step fits at ${size.width} px and $textScale text in $locale',
      locale: locale,
      size: size,
      textScale: textScale,
      (tester) async {
        final semantics = tester.ensureSemantics();
        final t = textsIn('$locale');

        /// The keyboard of a phone covers the lower part.
        Future<void> expectStep() async {
          await expectFits(tester);
          expectWholeWords(
            tester,
            find.byType(RichText),
            names: [email, '$email.'],
          );
          tester.view.viewInsets = const FakeViewPadding(bottom: 250);
          await tester.pumpAndSettle();
          await expectFits(tester);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
        }

        Future<void> fail(String action) async {
          auth.problem = AuthProblem.unknown;
          await tapText(tester, action);
          expect(
            find.byType(ProblemNotice).hitTestable(),
            findsOneWidget,
            reason: 'the problem is in view',
          );
          await expectStep();
          auth.problem = null;
        }

        await expectStep();
        await type(tester, t.email, email);
        await type(tester, t.password, 'password');
        await fail(t.signIn);
        await tapText(tester, t.continueWithGoogle);
        await expectStep();
        await tapText(tester, t.cancel);

        await tapText(tester, t.createAnAccount);
        await fail(t.createAccount);
        await tapText(tester, t.createAccount);
        await expectStep();
        await type(tester, t.code, FakeAuthApi.code);
        await fail(t.confirm);
        await tester.pump(const Duration(seconds: 61));
        await tapText(tester, t.sendAnotherCode);
        expect(find.text(t.anotherCodeAsked).hitTestable(), findsOneWidget);
        await expectStep();

        await tapText(tester, t.recoverPassword);
        await fail(t.sendCode);
        await tapText(tester, t.sendCode);
        await type(tester, t.code, FakeAuthApi.code);
        await type(tester, t.newPassword, 'new password');
        await fail(t.saveAndSignIn);
        semantics.dispose();
      },
    );
  }

  testSignIn(
    'a failed opening fits',
    size: narrow,
    textScale: 2,
    locale: spanish,
    before: () async => store.failure = Exception('no disk'),
    (tester) async {
      final semantics = tester.ensureSemantics();
      await expectFits(tester);
      semantics.dispose();
    },
  );

  testSignIn(
    'a failed opening is as wide as the form',
    size: const Size(1200, 800),
    before: () async => store.failure = Exception('no disk'),
    (tester) async {
      expect(tester.getSize(find.byType(ProblemNotice)).width, 480);
    },
  );
}

/// Signed out, once [_opened].
class _SlowAccount implements Account {
  _SlowAccount(this._opened);

  final Future<void> _opened;

  @override
  final state = ValueNotifier<AccountState>(const SignedOut());

  @override
  AuthApi get auth => FakeAuthApi(FakeAccounts(), FakeSessionFile());

  @override
  Future<void> open() => _opened;

  @override
  bool get hasServer => true;

  @override
  final sync = FakeSync();

  @override
  Future<int> tryToEmpty() async => 0;

  @override
  Future<void> signOut({int? expectedPending}) async {}

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<void> dispose() async {}
}
