import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:el_patron/sync/supabase_sync_api.dart';
import 'package:el_patron/sync/sync_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A session of [person] as the client stores it, that ends at [expiresAt].
String storedSession(DateTime expiresAt, {String person = 'person'}) {
  final seconds = expiresAt.millisecondsSinceEpoch ~/ 1000;
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return jsonEncode({
    'access_token': '${part({'alg': 'HS256'})}.${part({'exp': seconds})}.x',
    'token_type': 'bearer',
    'refresh_token': 'refresh',
    'expires_in': 3600,
    'expires_at': seconds,
    'user': {
      'id': person,
      'aud': 'authenticated',
      'app_metadata': <String, Object>{},
      'user_metadata': <String, Object>{},
      'created_at': '2026-01-01T00:00:00Z',
    },
  });
}

void main() {
  late List<Request> requests;
  late SupabaseClient client;

  /// The api of a person, with a network that answers with [answer].
  Future<SupabaseSyncApi> api(
    FutureOr<Response> Function(Request request) answer, {
    bool signedIn = true,
    Duration session = const Duration(hours: 1),
    Duration timeout = const Duration(seconds: 30),
    Future<String?> Function()? owner,
  }) async {
    requests = [];
    client = SupabaseClient(
      'http://server.test',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request);
        final response = await answer(request);
        return Response.bytes(
          response.bodyBytes,
          response.statusCode,
          headers: response.headers,
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    if (signedIn) {
      await client.auth.setInitialSession(
        storedSession(DateTime.now().add(session)),
      );
    }
    return SupabaseSyncApi(client, owner: owner, timeout: timeout);
  }

  Response json(Object body, [int status = 200]) => Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  test('pull reads a page', () async {
    final sync = await api(
      (request) => json({
        'revision': 7,
        'more': true,
        'now': '2026-12-21T10:00:00.123456+00:00',
        'rows': {
          'tasks': [
            {'id': 't', 'name': 'Ñandú'},
          ],
          'schedules': <Object>[],
        },
      }),
    );
    final page = await sync.pull(3);
    expect(requests.single.url.path, '/rest/v1/rpc/pull_changes');
    expect(jsonDecode(requests.single.body), {'p_version': 4, 'p_since': 3});
    expect(page.revision, 7);
    expect(page.more, isTrue);
    expect(page.now, DateTime.utc(2026, 12, 21, 10, 0, 0, 123, 456));
    expect(page.rows['tasks'], [
      {'id': 't', 'name': 'Ñandú'},
    ]);
    expect(page.rows['schedules'], isEmpty);
  });

  test('push sends the rows and reads those kept instead', () async {
    final sync = await api(
      (request) => json({
        'tasks': [
          {'id': 't', 'name': 'Theirs'},
        ],
      }),
    );
    final kept = await sync.push({
      'tasks': [
        {'id': 't', 'name': 'Ours'},
      ],
    });
    expect(requests.single.url.path, '/rest/v1/rpc/push_changes');
    expect(jsonDecode(requests.single.body), {
      'p_version': 4,
      'p_changes': {
        'tasks': [
          {'id': 't', 'name': 'Ours'},
        ],
      },
    });
    expect(kept, {
      'tasks': [
        {'id': 't', 'name': 'Theirs'},
      ],
    });
  });

  final cases = <String, (FutureOr<Response> Function(), TypeMatcher)>{
    'no connection': (
      () => throw const SocketException('unreachable'),
      isA<Offline>(),
    ),
    'a connection that is cut': (
      () => throw ClientException('closed while receiving'),
      isA<Offline>(),
    ),
    '401 of the functions': (
      () => json({'code': 'PT401', 'message': 'unknown_person'}, 401),
      isA<SessionEnded>(),
    ),
    '401 for an expired token': (
      () => json({'code': 'PGRST303', 'message': 'JWT expired'}, 401),
      isA<SessionEnded>(),
    ),
    '401 without a code': (
      () => json({'message': 'Unauthorized'}, 401),
      isA<SessionEnded>(),
    ),
    '426': (
      () => json({'code': 'PT426', 'message': 'app_too_old'}, 426),
      isA<AppTooOld>(),
    ),
    '500': (() => json({'message': 'broken'}, 500), isA<ServerFailure>()),
    'a refused row': (
      () => json({'code': '22023', 'message': 'needs an id'}, 400),
      isA<ServerFailure>(),
    ),
    'the page of another network': (
      () => Response('<html>Sign in to the Wi-Fi</html>', 200),
      isA<ServerFailure>(),
    ),
    'an answer of another shape': (
      () => json({'revision': 'one'}),
      isA<ServerFailure>(),
    ),
  };
  for (final MapEntry(key: name, value: (answer, failure)) in cases.entries) {
    test('the failure of $name', () async {
      final sync = await api((_) => answer());
      await expectLater(sync.pull(0), throwsA(failure));
    });
  }

  test('an answer that takes too long is Offline', () async {
    final sync = await api(
      (_) => Completer<Response>().future,
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(sync.pull(0), throwsA(isA<Offline>()));
  });

  test('without a session it asks nothing', () async {
    final sync = await api((_) => json({}), signedIn: false);
    await expectLater(sync.pull(0), throwsA(isA<SessionEnded>()));
    expect(requests, isEmpty);
  });

  test('an expired session that is refused has ended', () async {
    final sync = await api(
      (_) => json({'code': 'refresh_token_not_found', 'message': 'No'}, 400),
      session: const Duration(hours: -1),
    );
    await expectLater(sync.pull(0), throwsA(isA<SessionEnded>()));
    expect(requests.single.url.path, '/auth/v1/token');
  });

  test('an expired session without internet is Offline', () async {
    final sync = await api(
      (_) => throw const SocketException('unreachable'),
      session: const Duration(hours: -1),
      timeout: const Duration(seconds: 1),
    );
    await expectLater(sync.pull(0), throwsA(isA<Offline>()));
  });

  test('the session of someone who is not the owner sends nothing', () async {
    final sync = await api((_) => json({}), owner: () async => 'other');
    await expectLater(sync.push({}), throwsA(isA<SessionEnded>()));
    expect(requests, isEmpty);
  });

  test('a request that waited for its session never takes the one of who '
      'signed in meanwhile', () async {
    final refused = Completer<Response>();
    final sync = await api(
      (_) => refused.future,
      session: const Duration(hours: -1),
    );
    final pushed = expectLater(sync.push({}), throwsA(isA<SessionEnded>()));
    await pumpEventQueue();
    await client.auth.setInitialSession(
      storedSession(
        DateTime.now().add(const Duration(hours: 1)),
        person: 'next',
      ),
    );
    refused.complete(
      json({'code': 'refresh_token_not_found', 'message': 'No'}, 400),
    );
    await pushed;
    expect(requests.single.url.path, '/auth/v1/token');
  });
}
