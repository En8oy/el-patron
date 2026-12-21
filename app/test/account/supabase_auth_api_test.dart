import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:el_patron/account/auth_api.dart';
import 'package:el_patron/account/google_return.dart';
import 'package:el_patron/account/supabase_auth_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../sync/supabase_sync_api_test.dart'
    show renewedSession, renewedToken, storedSession;

/// The return of a browser that always says yes.
class _Door implements ReturnDoor {
  late ReturnAnswer Function(Uri link) onLink;

  @override
  Future<Uri> open(ReturnAnswer Function(Uri link) onLink) async {
    this.onLink = onLink;
    return LinkDoor.address;
  }

  @override
  Future<void> close() async {}
}

class _Storage extends EmptyLocalStorage {
  bool removed = false;

  @override
  Future<void> removePersistedSession() async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    removed = true;
  }
}

void main() {
  late List<Request> requests;
  late List<Uri> pages;
  late SupabaseClient client;
  late _Storage storage;

  Future<SupabaseAuthApi> api(
    FutureOr<Response> Function(Request request) answer, {
    bool signedIn = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    requests = [];
    pages = [];
    storage = _Storage();
    final network = MockClient((request) async {
      requests.add(request);
      final response = await answer(request);
      return Response.bytes(
        response.bodyBytes,
        response.statusCode,
        headers: response.headers,
        request: request,
      );
    });
    client = SupabaseClient(
      'http://server.test',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: network,
    );
    addTearDown(client.dispose);
    if (signedIn) {
      await client.auth.setInitialSession(
        storedSession(DateTime.now().add(const Duration(hours: 1))),
      );
    }
    final door = _Door();
    return SupabaseAuthApi(
      client,
      storage,
      GoogleSignIn(() => door, (page) async {
        pages.add(page);
        final back = Uri.parse(page.queryParameters['redirect_to']!);
        door.onLink(
          back.replace(
            queryParameters: {...back.queryParameters, 'code': 'the-code'},
          ),
        );
        return true;
      }),
      newSession: (verifiers) => GoTrueClient(
        url: 'http://server.test/auth/v1',
        headers: const {'apikey': 'key'},
        autoRefreshToken: false,
        httpClient: network,
        asyncStorage: verifiers,
      ),
      timeout: timeout,
    );
  }

  Response json(Object body, [int status = 200]) => Response(
    jsonEncode(body),
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'x-supabase-api-version': '2024-01-01',
    },
  );

  Response refusal(int status, String code, [String message = 'No']) =>
      json({'code': code, 'message': message}, status);

  Response session() => Response(
    storedSession(DateTime.now().add(const Duration(hours: 1))),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Matcher refuses(AuthProblem problem) =>
      throwsA(isA<AuthRefused>().having((e) => e.problem, 'problem', problem));

  final problems = <String, (FutureOr<Response> Function(), AuthProblem)>{
    'a wrong password': (
      () => refusal(400, 'invalid_credentials'),
      AuthProblem.wrongPassword,
    ),
    'an email without its code': (
      () => refusal(400, 'email_not_confirmed'),
      AuthProblem.notConfirmed,
    ),
    'an invalid email': (
      () => refusal(400, 'validation_failed', 'Unable to validate email'),
      AuthProblem.invalidEmail,
    ),
    'too many attempts': (
      () => refusal(429, 'over_request_rate_limit'),
      AuthProblem.tooMany,
    ),
    'no connection': (
      () => throw const SocketException('unreachable'),
      AuthProblem.offline,
    ),
    'a broken server': (() => Response('Broken', 500), AuthProblem.unknown),
    'the page of another network': (
      () => Response('<html>Sign in to the Wi-Fi</html>', 200),
      AuthProblem.offline,
    ),
  };
  for (final MapEntry(key: name, value: (answer, problem))
      in problems.entries) {
    test('signing in with $name', () async {
      final auth = await api((_) => answer());
      await expectLater(auth.signIn('a@b.c', 'password'), refuses(problem));
      expect(auth.person, isNull);
    });
  }

  test('an answer that takes too long is offline', () async {
    final auth = await api(
      (_) => Completer<Response>().future,
      timeout: const Duration(milliseconds: 20),
    );
    await expectLater(
      auth.signIn('a@b.c', 'password'),
      refuses(AuthProblem.offline),
    );
  });

  test('a short password asks nothing', () async {
    final auth = await api((_) => json({}));
    await expectLater(
      auth.signUp('a@b.c', '1234567'),
      refuses(AuthProblem.weakPassword),
    );
    await expectLater(
      auth.recover('a@b.c', '123456', '1234567'),
      refuses(AuthProblem.weakPassword),
    );
    expect(requests, isEmpty);
  });

  test('a password that is too long is weak, not a wrong email', () async {
    final auth = await api(
      (_) => refusal(
        400,
        'validation_failed',
        'Password cannot be longer than 72 characters',
      ),
    );
    await expectLater(
      auth.signUp('a@b.c', 'password' * 10),
      refuses(AuthProblem.weakPassword),
    );
  });

  test('a code sent less than a minute ago counts as sent', () async {
    final auth = await api(
      (_) => refusal(
        429,
        'over_email_send_rate_limit',
        'For security purposes, you can only request this after 59 seconds.',
      ),
    );
    await auth.sendRecovery('a@b.c');
    await auth.resendSignUp('a@b.c');
    await auth.signUp('a@b.c', 'password');
  });

  test('the limit of emails of the project is told', () async {
    final auth = await api(
      (_) => refusal(
        429,
        'over_email_send_rate_limit',
        'email rate limit exceeded',
      ),
    );
    await expectLater(auth.sendRecovery('a@b.c'), refuses(AuthProblem.tooMany));
  });

  group('an answer that comes too late', () {
    for (final (name, ask) in <(String, Future<void> Function(AuthApi))>[
      ('signing in', (auth) => auth.signIn('a@b.c', 'password')),
      ('a new account', (auth) => auth.confirmSignUp('a@b.c', '123456')),
      ('recovering', (auth) => auth.recover('a@b.c', '123456', 'password')),
      ('Google', (auth) => auth.signInWithGoogle()),
    ]) {
      test('signs nobody in, $name', () async {
        final late = Completer<Response>();
        final auth = await api(
          (_) => late.future,
          timeout: const Duration(milliseconds: 20),
        );
        final people = <Person?>[];
        final listening = auth.people.listen(people.add);
        addTearDown(listening.cancel);
        await expectLater(ask(auth), refuses(AuthProblem.offline));
        late.complete(session());
        await pumpEventQueue();
        expect(auth.person, isNull);
        expect(people.whereType<Person>(), isEmpty);
      });
    }
  });

  group('a new account', () {
    test('ends with the password that was typed last', () async {
      final auth = await api(
        (request) => switch (request.url.path) {
          '/auth/v1/verify' => session(),
          '/auth/v1/user' => json({'id': 'person'}),
          _ => refusal(
            429,
            'over_email_send_rate_limit',
            'For security purposes, you can only request this after 9 seconds.',
          ),
        },
      );
      await auth.signUp('a@b.c', 'password 1');
      await auth.signUp('a@b.c', 'password 2');
      await auth.confirmSignUp('a@b.c', '123456');
      expect(jsonDecode(requests.last.body), {'password': 'password 2'});
      expect(auth.person?.id, 'person');
    });
  });

  group('a code that was accepted before its password was set', () {
    late bool offline;
    Future<SupabaseAuthApi> accepted() async {
      offline = true;
      final auth = await api(
        (request) => switch (request.url.path) {
          '/auth/v1/verify' => session(),
          '/auth/v1/user' =>
            offline
                ? throw const SocketException('unreachable')
                : json({'id': 'person'}),
          // The account exists by now: the server says yes and sends nothing.
          _ => json({}),
        },
      );
      await auth.signUp('a@b.c', 'password 1');
      await expectLater(
        auth.confirmSignUp('a@b.c', '123456'),
        refuses(AuthProblem.offline),
      );
      requests.clear();
      return auth;
    }

    test('stays when another is asked for, which is not sent', () async {
      final auth = await accepted();
      await expectLater(
        auth.resendSignUp(' a@b.c '),
        refuses(AuthProblem.codeStillWorks),
      );
      expect(requests, isEmpty);
      offline = false;
      await auth.confirmSignUp('a@b.c', '123456');
      expect(requests.map((r) => r.url.path), ['/auth/v1/user']);
      expect(jsonDecode(requests.single.body), {'password': 'password 1'});
      expect(auth.person?.id, 'person');
    });

    test('stays when the account is asked for again', () async {
      final auth = await accepted();
      await expectLater(
        auth.signUp('a@b.c', 'password 2'),
        refuses(AuthProblem.codeStillWorks),
      );
      expect(requests, isEmpty);
      offline = false;
      await auth.confirmSignUp('a@b.c', '123456');
      expect(jsonDecode(requests.single.body), {'password': 'password 2'});
    });

    test('is not of another email', () async {
      final auth = await accepted();
      await auth.resendSignUp('other@b.c');
      expect(requests.single.url.path, '/auth/v1/resend');
    });
  });

  group('recovering', () {
    Future<SupabaseAuthApi> recovering(Response Function() change) => api(
      (request) => switch (request.url.path) {
        '/auth/v1/verify' => session(),
        '/auth/v1/user' => change(),
        '/auth/v1/recover' => refusal(
          429,
          'over_email_send_rate_limit',
          'For security purposes, you can only request this after 9 seconds.',
        ),
        _ => json({}),
      },
    );

    test('can be tried again with the same code', () async {
      var offline = true;
      final auth = await recovering(
        () => offline
            ? throw const SocketException('unreachable')
            : json({'id': 'person'}),
      );
      await expectLater(
        auth.recover('a@b.c', '123456', 'password'),
        refuses(AuthProblem.offline),
      );
      // That code is spent, and no other is on its way.
      await expectLater(
        auth.sendRecovery('a@b.c'),
        refuses(AuthProblem.tooMany),
      );
      offline = false;
      await auth.recover('a@b.c', '123456', 'password');
      expect(auth.person?.id, 'person');
      final codes = requests.where((r) => r.url.path == '/auth/v1/verify');
      expect(codes, hasLength(1));
    });

    test('needs another code when its session ended', () async {
      final auth = await recovering(() => refusal(403, 'session_not_found'));
      await expectLater(
        auth.recover('a@b.c', '123456', 'password'),
        refuses(AuthProblem.wrongCode),
      );
      expect(auth.person, isNull);
    });

    test('with the password they already had signs in', () async {
      final auth = await recovering(() => refusal(422, 'same_password'));
      await auth.recover('a@b.c', ' 123 456 ', 'password');
      expect(jsonDecode(requests.first.body)['token'], '123456');
      expect(auth.person?.id, 'person');
    });

    test('signs nobody in when the password did not change', () async {
      final auth = await recovering(
        () => throw const SocketException('unreachable'),
      );
      await expectLater(
        auth.recover('a@b.c', '123456', 'password'),
        refuses(AuthProblem.offline),
      );
      expect(auth.person, isNull);
    });
  });

  group('Google', () {
    test('changes the code for a session, with its own verifier', () async {
      final auth = await api((_) => session());
      await auth.signInWithGoogle();
      expect(auth.person?.id, 'person');
      final page = pages.single;
      expect(page.path, '/auth/v1/authorize');
      expect(page.queryParameters['provider'], 'google');
      expect(page.queryParameters['code_challenge_method'], 's256');
      expect(
        page.queryParameters['redirect_to'],
        startsWith('dev.elpatron.app://sign-in?state='),
      );
      final request = requests.single;
      expect(request.url.queryParameters['grant_type'], 'pkce');
      final sent = jsonDecode(request.body) as Map<String, dynamic>;
      expect(sent['auth_code'], 'the-code');
      expect(sent['code_verifier'], isNotEmpty);
      expect('$page', isNot(contains(sent['code_verifier'] as String)));
    });

    test('a code that is refused signs nobody in', () async {
      final auth = await api((_) => refusal(400, 'bad_code_verifier'));
      await expectLater(auth.signInWithGoogle(), refuses(AuthProblem.unknown));
      expect(auth.person, isNull);
    });
  });

  test('signing out does not wait for the server', () async {
    final auth = await api(
      (_) => Completer<Response>().future,
      signedIn: true,
      timeout: const Duration(milliseconds: 100),
    );
    final people = <Person?>[];
    final listening = auth.people.listen(people.add);
    addTearDown(listening.cancel);
    await auth.signOut();
    expect(auth.person, isNull);
    expect(storage.removed, isTrue);
    await pumpEventQueue();
    expect(people.last, isNull);
    expect(requests.single.url.queryParameters['scope'], 'local');
    // Its end does not come out anywhere.
    await Future<void>.delayed(const Duration(milliseconds: 150));
  });

  group('deleting the account', () {
    test('that was already deleted is done', () async {
      final auth = await api(
        (_) => refusal(401, 'PT401', 'unknown_person'),
        signedIn: true,
      );
      await auth.deleteAccount();
    });

    test('renews a token that only the server finds expired', () async {
      final auth = await api(
        (request) => switch (request) {
          _ when request.url.path == '/auth/v1/token' => json(
            jsonDecode(renewedSession) as Object,
          ),
          _ when request.headers['Authorization'] == 'Bearer $renewedToken' =>
            Response('', 204),
          _ => refusal(401, 'PGRST303', 'JWT expired'),
        },
        signedIn: true,
      );
      await auth.deleteAccount();
      expect(requests, hasLength(3));
    });

    test('with a session that cannot be renewed drops it', () async {
      final auth = await api(
        (request) => request.url.path == '/auth/v1/token'
            ? refusal(400, 'refresh_token_not_found')
            : refusal(401, 'PGRST303', 'JWT expired'),
        signedIn: true,
      );
      await expectLater(auth.deleteAccount(), refuses(AuthProblem.unknown));
      expect(auth.person, isNull);
    });

    test('without internet keeps the session', () async {
      final auth = await api(
        (_) => throw const SocketException('unreachable'),
        signedIn: true,
      );
      await expectLater(auth.deleteAccount(), refuses(AuthProblem.offline));
      expect(auth.person, isNotNull);
    });
  });
}
