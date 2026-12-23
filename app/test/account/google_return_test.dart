import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:el_patron/account/auth_api.dart';
import 'package:el_patron/account/google_return.dart';
import 'package:el_patron/l10n/app_texts.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the person does in the browser with the page that opened.
class _Browser {
  final pages = <Uri>[];
  bool opens = true;
  var _opened = Completer<Uri>();

  Future<bool> open(Uri page) async {
    pages.add(page);
    if (opens) _opened.complete(page);
    return opens;
  }

  /// The address to come back to of the next page that opens.
  Future<Uri> next() async {
    final page = await _opened.future;
    _opened = Completer();
    return Uri.parse(page.queryParameters['redirect_to']!);
  }
}

/// The page of the server, which only carries the address to come back to.
Future<Uri> _pageFor(Uri back) async =>
    Uri.https('server.test', '/authorize', {'redirect_to': '$back'});

extension on Uri {
  Uri and(Map<String, String> more) =>
      replace(queryParameters: {...queryParameters, ...more});
}

Matcher _refuses(AuthProblem problem) =>
    throwsA(isA<AuthRefused>().having((e) => e.problem, 'problem', problem));

void main() {
  late _Browser browser;
  setUp(() => browser = _Browser());

  group('on a PC', () {
    var locale = const Locale('es');
    late bool hasIPv6;
    late List<int> ports;

    /// The addresses of localhost on this PC.
    List<InternetAddress> loopbacks() => [
      InternetAddress.loopbackIPv4,
      if (hasIPv6) InternetAddress.loopbackIPv6,
    ];

    setUp(() async {
      try {
        await (await ServerSocket.bind(
          InternetAddress.loopbackIPv6,
          0,
        )).close();
        hasIPv6 = true;
      } on SocketException {
        hasIPv6 = false;
      }
      // Three that nobody uses.
      final taken = <int, List<ServerSocket>>{};
      while (taken.length < 3) {
        final first = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final sockets = taken[first.port] = [first];
        if (!hasIPv6) continue;
        try {
          sockets.add(
            await ServerSocket.bind(InternetAddress.loopbackIPv6, first.port),
          );
        } on SocketException {
          await first.close();
          taken.remove(first.port);
        }
      }
      for (final socket in taken.values.expand((sockets) => sockets)) {
        await socket.close();
      }
      ports = [...taken.keys];
    });

    GoogleSignIn google({Duration limit = const Duration(minutes: 5)}) =>
        GoogleSignIn(
          () => LoopbackDoor(() async => lookupAppTexts(locale), ports: ports),
          browser.open,
          limit: limit,
        );

    Future<({int status, String body, HttpHeaders headers})> visit(
      Uri address,
    ) async {
      final client = HttpClient();
      try {
        final response = await (await client.getUrl(address)).close();
        final body = await response.transform(utf8.decoder).join();
        return (
          status: response.statusCode,
          body: body,
          headers: response.headers,
        );
      } finally {
        client.close(force: true);
      }
    }

    Future<void> expectFree(int port) async {
      for (final address in loopbacks()) {
        await (await ServerSocket.bind(address, port)).close();
      }
    }

    for (final host in ['localhost', '127.0.0.1', '[::1]']) {
      test('the browser brings the code through $host', () async {
        if (host == '[::1]' && !hasIPv6) return markTestSkipped('No IPv6');
        final code = google().code(_pageFor);
        final back = await browser.next();
        expect(back.host, 'localhost');
        expect(back.port, ports[0]);
        expect(back.path, '/sign-in');
        final page = await visit(
          Uri.parse(
            '${back.and({'code': 'the-code'})}'.replaceFirst('localhost', host),
          ),
        );
        expect(await code, 'the-code');
        expect(page.status, 200);
        expect(page.body, contains('Listo'));
        expect(page.body, contains('lang="es"'));
        expect(page.body, isNot(contains('the-code')));
        expect(page.headers.value('cache-control'), 'no-store');
        await expectFree(ports.first);
      });
    }

    test('the page is in the language of the person', () async {
      locale = const Locale('en');
      addTearDown(() => locale = const Locale('es'));
      final code = google().code(_pageFor);
      final page = await visit((await browser.next()).and({'code': 'c'}));
      await code;
      expect(page.body, contains('Done'));
    });

    test('an error is cancelled', () async {
      final refused = expectLater(
        google().code(_pageFor),
        _refuses(AuthProblem.cancelled),
      );
      final page = await visit(
        (await browser.next()).and({
          'error': 'access_denied',
          'error_description': '<b>The person said no</b>',
        }),
      );
      await refused;
      expect(page.status, 200);
      expect(page.body, contains('No iniciaste sesión'));
      expect(page.body, isNot(contains('said no')));
      await expectFree(ports.first);
    });

    test('cancelling frees the port, and it can start again', () async {
      final signIn = google();
      final refused = expectLater(
        signIn.code(_pageFor),
        _refuses(AuthProblem.cancelled),
      );
      final old = await browser.next();
      signIn.cancel();
      await refused;
      await expectFree(ports.first);

      final code = signIn.code(_pageFor);
      final back = await browser.next();
      expect(back.port, ports[0]);
      expect(back, isNot(old));
      // The tab of the first request, in the same address.
      expect((await visit(old.and({'code': 'old'}))).status, 404);
      expect((await visit(old.and({'error': 'old'}))).status, 404);
      await visit(back.and({'code': 'new'}));
      expect(await code, 'new');
    });

    test('a second request cancels the first', () async {
      final signIn = google();
      final refused = expectLater(
        signIn.code(_pageFor),
        _refuses(AuthProblem.cancelled),
      );
      await browser.next();
      final code = signIn.code(_pageFor);
      await refused;
      await visit((await browser.next()).and({'code': 'second'}));
      expect(await code, 'second');
      await expectFree(ports.first);
    });

    test('cancelling before the browser opens does not open it', () async {
      final signIn = google();
      final refused = expectLater(
        signIn.code((back) {
          signIn.cancel();
          return _pageFor(back);
        }),
        _refuses(AuthProblem.cancelled),
      );
      await refused;
      expect(browser.pages, isEmpty);
      await expectFree(ports.first);
    });

    test('no answer is cancelled', () async {
      await expectLater(
        google(limit: const Duration(milliseconds: 50)).code(_pageFor),
        _refuses(AuthProblem.cancelled),
      );
      await expectFree(ports.first);
    });

    test('what is not the return is ignored', () async {
      final code = google().code(_pageFor);
      final back = await browser.next();
      final withCode = back.and({'code': 'c'});
      for (final other in [
        withCode.replace(path: '/'),
        withCode.replace(path: '/sign-in/more'),
        withCode.replace(path: '/favicon.ico'),
        back.replace(queryParameters: {'code': 'c'}),
        back.replace(queryParameters: {'code': 'c', 'state': 'guess'}),
        back.replace(queryParameters: {'error': 'e'}),
        Uri.parse('${back.replace(query: '')}state=%FF&code=c'),
      ]) {
        expect((await visit(other)).status, 404, reason: '$other');
      }
      await visit(withCode);
      expect(await code, 'c');
    });

    test('takes the next port when one is in use', () async {
      final other = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        ports[0],
      );
      addTearDown(other.close);
      // Only in one of the addresses of localhost.
      final half = await ServerSocket.bind(loopbacks().last, ports[1]);
      addTearDown(half.close);
      final code = google().code(_pageFor);
      final back = await browser.next();
      expect(back.port, ports[2]);
      await visit(back.and({'code': 'c'}));
      expect(await code, 'c');
    });

    test('fails when no port is free', () async {
      for (final port in ports) {
        final other = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          port,
        );
        addTearDown(other.close);
      }
      await expectLater(google().code(_pageFor), _refuses(AuthProblem.unknown));
      expect(browser.pages, isEmpty);
    });

    test('fails when there is no browser', () async {
      browser.opens = false;
      await expectLater(google().code(_pageFor), _refuses(AuthProblem.unknown));
      await expectFree(ports.first);
    });
  });

  group('on Android', () {
    late StreamController<Uri> links;
    late GoogleSignIn google;
    setUp(() {
      links = StreamController.broadcast(sync: true);
      google = GoogleSignIn(() => LinkDoor(links.stream), browser.open);
    });

    test('the link brings the code', () async {
      final code = google.code(_pageFor);
      final back = await browser.next();
      expect('$back', startsWith('dev.elpatron.app://sign-in?state='));
      links
        ..add(Uri.parse('dev.elpatron.app://other?${back.query}&code=no'))
        ..add(Uri.parse('https://sign-in?${back.query}&code=no'))
        ..add(Uri.parse('dev.elpatron.app://sign-in/x?${back.query}&code=no'))
        ..add(Uri.parse('dev.elpatron.app://sign-in?code=no'))
        ..add(back.and({'code': 'yes'}));
      expect(await code, 'yes');
      expect(links.hasListener, isFalse);
    });

    test('a link that nobody waits for is ignored', () async {
      final refused = expectLater(
        google.code(_pageFor),
        _refuses(AuthProblem.cancelled),
      );
      final old = await browser.next();
      google.cancel();
      await refused;
      links.add(old.and({'code': 'old'}));

      final code = google.code(_pageFor);
      final back = await browser.next();
      links
        ..add(old.and({'code': 'old'}))
        ..add(back.and({'code': 'new'}));
      expect(await code, 'new');
    });
  });
}
