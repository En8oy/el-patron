import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../config.dart';
import '../l10n/app_texts.dart';
import 'auth_api.dart';

/// Signs in with Google in the browser, and waits for the code that it brings
/// back. One request at a time: a new one cancels the one before.
///
/// Each request has a state of its own that comes back with the code, so what
/// arrives without it, or from an older request, is ignored.
class GoogleSignIn {
  /// [_newDoor] gives where to wait for each request, and [_browse] opens the
  /// browser, or returns false.
  GoogleSignIn(
    this._newDoor,
    this._browse, {
    this._limit = const Duration(minutes: 5),
  });

  final ReturnDoor Function() _newDoor;
  final Future<bool> Function(Uri page) _browse;
  final Duration _limit;

  Completer<String>? _pending;

  /// Opens the page that [pageFor] gives for an address to come back to, and
  /// returns the code. Throws an [AuthRefused].
  Future<String> code(Future<Uri> Function(Uri back) pageFor) async {
    cancel();
    final pending = _pending = Completer<String>();
    // It may be cancelled before anyone waits for it.
    pending.future.ignore();
    final state = _newState();
    final door = _newDoor();
    Timer? limit;
    try {
      final back = await door.open((link) => _take(link, state, pending));
      final page = await pageFor(
        back.replace(queryParameters: {'state': state}),
      );
      if (!pending.isCompleted) {
        limit = Timer(_limit, () => _refuse(pending, AuthProblem.cancelled));
        unawaited(
          _browse(page).then((opened) {
            if (!opened) _refuse(pending, AuthProblem.unknown);
          }, onError: (_) => _refuse(pending, AuthProblem.unknown)),
        );
      }
      return await pending.future;
    } on AuthRefused {
      rethrow;
    } catch (error, stack) {
      Error.throwWithStackTrace(const AuthRefused(AuthProblem.unknown), stack);
    } finally {
      limit?.cancel();
      if (identical(_pending, pending)) _pending = null;
      await door.close();
    }
  }

  /// Ends the wait, as cancelled.
  void cancel() {
    if (_pending case final pending?) {
      _refuse(pending, AuthProblem.cancelled);
    }
  }

  static ReturnAnswer _take(Uri link, String state, Completer<String> pending) {
    final values = _valuesOf(link);
    if (pending.isCompleted || values['state'] != state) {
      return ReturnAnswer.ignored;
    }
    final code = values['code'] ?? '';
    if (code.isEmpty || values.containsKey('error')) {
      _refuse(pending, AuthProblem.cancelled);
      return ReturnAnswer.refused;
    }
    pending.complete(code);
    return ReturnAnswer.taken;
  }

  static Map<String, String> _valuesOf(Uri link) {
    try {
      return link.queryParameters;
    } catch (_) {
      // Anyone can write a link that cannot be read.
      return const {};
    }
  }

  static void _refuse(Completer<String> pending, AuthProblem problem) {
    if (!pending.isCompleted) pending.completeError(AuthRefused(problem));
  }

  /// Only letters and digits, as the server allows it in the address.
  static String _newState() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }
}

/// What a link was for the request that waits.
enum ReturnAnswer { taken, refused, ignored }

/// Where the browser comes back to, for one request.
abstract interface class ReturnDoor {
  /// Starts to wait and returns its address. Each link that arrives there goes
  /// to [onLink].
  Future<Uri> open(ReturnAnswer Function(Uri link) onLink);

  /// Stops waiting, once the browser has its answer.
  Future<void> close();
}

/// On Android: a link of the app, declared in `AndroidManifest.xml`.
class LinkDoor implements ReturnDoor {
  LinkDoor(this._links);

  static final address = Uri.parse('dev.elpatron.app://sign-in');

  /// Every link that opens the app.
  final Stream<Uri> _links;
  StreamSubscription<Uri>? _listening;

  @override
  Future<Uri> open(ReturnAnswer Function(Uri link) onLink) async {
    _listening = _links.listen((link) {
      if (link.scheme == address.scheme &&
          link.host == address.host &&
          (link.path.isEmpty || link.path == '/')) {
        onLink(link);
      }
    }, onError: (_) {});
    return address;
  }

  @override
  Future<void> close() async => _listening?.cancel();
}

/// On a PC: a server that only this PC can reach.
class LoopbackDoor implements ReturnDoor {
  /// [_texts] gives the language of the page that the browser shows at the end.
  LoopbackDoor(this._texts, {this._ports = ports});

  /// The server has these addresses in its list. See `supabase/config.jsonc`.
  static const ports = [47821, 47822, 47823];
  static const path = '/sign-in';

  final Future<AppTexts> Function() _texts;
  final List<int> _ports;
  final _servers = <HttpServer>[];
  final _answers = <Future<void>>[];

  @override
  Future<Uri> open(ReturnAnswer Function(Uri link) onLink) async {
    // `localhost` is either of them, as the system and the browser prefer.
    final addresses = [
      InternetAddress.loopbackIPv4,
      if (await _hasIPv6()) InternetAddress.loopbackIPv6,
    ];
    for (final port in _ports) {
      if (!await _listen(addresses, port)) continue;
      for (final server in _servers) {
        server.listen(
          (request) => _answers.add(_answer(request, onLink)),
          onError: (_) {},
        );
      }
      return Uri.parse('http://localhost:$port$path');
    }
    throw const AuthRefused(AuthProblem.unknown);
  }

  @override
  Future<void> close() async {
    // A browser that does not read its page is not waited for.
    await Future.wait(_answers)
        .timeout(const Duration(seconds: 2), onTimeout: () => const []);
    await _closeServers();
  }

  /// Takes [port] in all the [addresses], or none: another program in one of
  /// them would get what the browser brings.
  Future<bool> _listen(List<InternetAddress> addresses, int port) async {
    try {
      for (final address in addresses) {
        _servers.add(await HttpServer.bind(address, port));
      }
      return true;
    } on SocketException {
      await _closeServers();
      return false;
    }
  }

  Future<void> _closeServers() async {
    await Future.wait([
      for (final server in _servers) server.close(force: true),
    ]);
    _servers.clear();
  }

  static Future<bool> _hasIPv6() async {
    try {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv6, 0);
      await server.close();
      return true;
    } on SocketException {
      return false;
    }
  }

  Future<void> _answer(
    HttpRequest request,
    ReturnAnswer Function(Uri link) onLink,
  ) async {
    final response = request.response;
    try {
      final link = request.uri;
      final answer = request.method == 'GET' && link.path == path
          ? onLink(link)
          : ReturnAnswer.ignored;
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      if (answer == ReturnAnswer.ignored) {
        response.statusCode = HttpStatus.notFound;
      } else {
        final texts = await _texts();
        response.headers
          ..contentType = ContentType.html
          ..set('Referrer-Policy', 'no-referrer')
          ..set(
            'Content-Security-Policy',
            "default-src 'none'; style-src 'unsafe-inline'; "
                "script-src 'unsafe-inline'",
          );
        response.write(
          _page(
            texts.localeName,
            answer == ReturnAnswer.taken
                ? texts.browserSignedIn
                : texts.browserNotSignedIn,
          ),
        );
      }
      await response.close();
    } catch (_) {
      // The browser left.
    }
  }

  /// The script takes the code out of the address bar and the history.
  static String _page(String language, String text) =>
      '''
<!DOCTYPE html>
<html lang="$language">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width">
<meta name="color-scheme" content="light dark">
<title>$appName</title>
<script>history.replaceState(null, '', '$path')</script>
<style>
body { margin: 0; min-height: 100vh; display: grid; place-content: center; text-align: center; font: 1.25rem sans-serif }
p { margin: 1rem }
</style>
</head>
<body><p>${const HtmlEscape().convert(text)}</p></body>
</html>
''';
}
