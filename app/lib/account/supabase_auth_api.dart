import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../sync/supabase_sync_api.dart';
import 'auth_api.dart';
import 'google_return.dart';

/// The accounts of the Supabase project.
///
/// Each way of signing in asks for its session with a client of its own, and
/// the one of the app only gets it when all went well. So an answer that comes
/// after giving up, or a step that fails, never signs anyone in.
class SupabaseAuthApi implements AuthApi {
  /// [_storage] is where the client keeps its session. [_newSession] gives a
  /// client of the same project without a session, which does not store it.
  SupabaseAuthApi(
    this._client,
    this._storage,
    this._google, {
    required this._newSession,
    this._timeout = const Duration(seconds: 30),
  });

  final SupabaseClient _client;
  final LocalStorage _storage;
  final GoogleSignIn _google;
  final GoTrueClient Function(GotrueAsyncStorage verifiers) _newSession;
  final Duration _timeout;

  /// The last code that was sent to the server, until it is refused or signs
  /// in: it may be spent.
  _Code? _code;

  /// What was typed last to create an account. The server keeps the first
  /// password that anyone gave for an email until its code arrives.
  ({String email, String password})? _newAccount;

  GoTrueClient get _auth => _client.auth;

  @override
  Person? get person => switch (_auth.currentUser) {
    final user? => Person(id: user.id, email: user.email ?? ''),
    null => null,
  };

  @override
  Stream<Person?> get people => _auth.onAuthStateChange
      // Renewing the session without internet, which is tried again.
      .handleError((_) {})
      // What it tells first already happened.
      .map((_) => person)
      .distinct();

  @override
  Future<void> signIn(String email, String password) async {
    final address = email.trim();
    try {
      await _enter(
        (session) =>
            session.signInWithPassword(email: address, password: password),
      );
    } on AuthRefused catch (refused) {
      if (refused.problem == AuthProblem.notConfirmed) {
        _newAccount = (email: address, password: password);
      }
      rethrow;
    }
  }

  @override
  Future<void> signUp(String email, String password) async {
    _checkLength(password);
    final address = email.trim();
    if (_isAccepted(address)) {
      _newAccount = (email: address, password: password);
      throw const AuthRefused(AuthProblem.codeStillWorks);
    }
    await _enter((session) async {
      try {
        await session.signUp(email: address, password: password);
      } on AuthException catch (error) {
        // The first is only said by a server that does not confirm the emails.
        if (error.code != 'user_already_exists' && !_isJustSent(error)) {
          rethrow;
        }
      }
    });
    _newAccount = (email: address, password: password);
  }

  @override
  Future<void> confirmSignUp(String email, String code) => _enterWithCode(
    email,
    code,
    OtpType.signup,
    password: _newAccount?.email == email.trim() ? _newAccount?.password : null,
  );

  @override
  Future<void> recover(String email, String code, String newPassword) async {
    _checkLength(newPassword);
    await _enterWithCode(email, code, OtpType.recovery, password: newPassword);
  }

  @override
  Future<void> sendRecovery(String email) => _send(
    email,
    OtpType.recovery,
    (session) => session.resetPasswordForEmail(email.trim()),
  );

  @override
  Future<void> resendSignUp(String email) async {
    if (_isAccepted(email.trim())) {
      throw const AuthRefused(AuthProblem.codeStillWorks);
    }
    await _send(
      email,
      OtpType.signup,
      (session) => session.resend(email: email.trim(), type: OtpType.signup),
    );
  }

  @override
  Future<void> signInWithGoogle() async {
    // The verifier stays in it, so only this request can use its code.
    final session = _newSession(_Verifiers());
    try {
      final code = await _google.code((back) async {
        final page = await session.getOAuthSignInUrl(
          provider: OAuthProvider.google,
          redirectTo: '$back',
          // Otherwise the browser repeats the last account without asking.
          queryParams: {'prompt': 'select_account'},
        );
        return Uri.parse(page.url);
      });
      await _ask(() => session.exchangeCodeForSession(code));
      await _keep(session);
    } finally {
      session.dispose();
    }
  }

  @override
  void cancelGoogle() => _google.cancel();

  @override
  Future<void> signOut() async {
    _forgetCode();
    _newAccount = null;
    // The client forgets the session at once, and then tells the server.
    unawaited(
      _auth
          .signOut(scope: SignOutScope.local)
          .timeout(_timeout)
          .catchError((_) {}),
    );
    // It also removes the stored one, but nobody can wait for that. By now it
    // has stored any session that came just before.
    await Future<void>.delayed(Duration.zero);
    await _storage.removePersistedSession();
  }

  @override
  Future<void> deleteAccount() async {
    final abort = Completer<void>();
    try {
      await requestAs(
        _client,
        person?.id,
        (authorization) => _client
            .rpc<void>('delete_account')
            .setHeader('Authorization', authorization)
            .abortSignal(abort.future),
      ).timeout(_timeout);
    } catch (error) {
      if (error is TimeoutException) abort.complete();
      if (isAccountDeleted(error)) return;
      if (isSessionRefused(error)) await signOut();
      throw AuthRefused(_toProblem(error));
    }
  }

  static void _checkLength(String password) {
    if (password.runes.length < minimumPasswordLength) {
      throw const AuthRefused(AuthProblem.weakPassword);
    }
  }

  /// Signs in with the session that [request] leaves in its client, if any.
  Future<void> _enter(
    Future<void> Function(GoTrueClient session) request,
  ) async {
    final session = _newSession(_Verifiers());
    try {
      await _ask(() => request(session));
      await _keep(session);
    } finally {
      session.dispose();
    }
  }

  /// Signs in with the [code] of an email, after giving the account its
  /// [password]. When the second fails nobody is signed in, and the same code
  /// can be given again, although the server only takes it once.
  Future<void> _enterWithCode(
    String email,
    String code,
    OtpType type, {
    required String? password,
  }) async {
    final address = email.trim();
    final digits = code.replaceAll(RegExp(r'\s'), '');
    var given = _code;
    if (given == null ||
        !given.isFor(address, type) ||
        given.digits != digits) {
      _forgetCode();
      given = _code = _Code(address, type, digits, _newSession(_Verifiers()));
    }
    final session = given.session;
    try {
      if (session.currentSession == null) {
        await _ask(
          () => session.verifyOTP(email: address, token: digits, type: type),
          // The server says it of an empty code.
          invalid: AuthProblem.wrongCode,
        );
      }
      if (password != null) {
        await _ask(() => _setPassword(session, password));
      }
    } on AuthRefused catch (refused) {
      if (refused.problem == AuthProblem.wrongCode) _forgetCode();
      rethrow;
    }
    await _keep(session);
    _forgetCode();
    _newAccount = null;
  }

  static Future<void> _setPassword(
    GoTrueClient session,
    String password,
  ) async {
    try {
      await session.updateUser(UserAttributes(password: password));
    } on AuthException catch (error) {
      // They already had it.
      if (error.code == 'same_password') return;
      if (error.statusCode case '401' || '403') {
        // The session of the code ended.
        throw const AuthRefused(AuthProblem.wrongCode);
      }
      rethrow;
    }
  }

  /// Gives the session of another client to the one of the app.
  Future<void> _keep(GoTrueClient from) async {
    if (from.currentSession case final session?) {
      await _auth.setInitialSession(jsonEncode(session.toJson()));
    }
  }

  /// Whether the server took the code of a new account, but nobody is signed in
  /// yet. The account exists since then, so the server sends it no other code,
  /// and does not say so.
  bool _isAccepted(String address) {
    final given = _code;
    return given != null &&
        given.isFor(address, OtpType.signup) &&
        given.session.currentSession != null;
  }

  void _forgetCode() {
    _code?.session.dispose();
    _code = null;
  }

  /// Sends an email with a code. When the server refuses because it sent one
  /// less than a minute ago, that one is on its way: saying more would tell
  /// that the email has an account. Unless it may be spent already.
  Future<void> _send(
    String email,
    OtpType type,
    Future<void> Function(GoTrueClient session) request,
  ) async {
    final isSpent = _code?.isFor(email.trim(), type) ?? false;
    await _enter((session) async {
      try {
        await request(session);
        // It replaces the one before.
        if (isSpent) _forgetCode();
      } on AuthException catch (error) {
        if (isSpent || !_isJustSent(error)) rethrow;
      }
    });
  }

  /// Whether the server refuses because it sent an email to that address less
  /// than a minute ago, and not because it sent too many in all.
  static bool _isJustSent(AuthException error) =>
      error.code == 'over_email_send_rate_limit' &&
      error.message.contains(RegExp(r'after \d+ second'));

  Future<void> _ask(
    Future<void> Function() request, {
    AuthProblem invalid = AuthProblem.invalidEmail,
  }) async {
    try {
      await request().timeout(_timeout);
    } on AuthRefused {
      rethrow;
    } catch (error) {
      throw AuthRefused(_toProblem(error, invalid: invalid));
    }
  }

  /// [invalid] is the problem when the server cannot read what it was given.
  static AuthProblem _toProblem(
    Object error, {
    AuthProblem invalid = AuthProblem.unknown,
  }) {
    if (isOffline(error)) return AuthProblem.offline;
    switch (error) {
      case AuthWeakPasswordException():
        return AuthProblem.weakPassword;
      case AuthException(statusCode: '429'):
        return AuthProblem.tooMany;
      case AuthException(:final code, :final message):
        switch (code) {
          case 'invalid_credentials':
            return AuthProblem.wrongPassword;
          // Only said with the right password.
          case 'email_not_confirmed':
            return AuthProblem.notConfirmed;
          case 'otp_expired':
            return AuthProblem.wrongCode;
          case 'email_address_invalid':
            return AuthProblem.invalidEmail;
          case 'validation_failed':
            // One that is too long.
            return message.startsWith('Password')
                ? AuthProblem.weakPassword
                : invalid;
        }
    }
    log('The server refused', name: 'account', error: error);
    return AuthProblem.unknown;
  }
}

/// A code that was given to the server, and the client that gets its session.
class _Code {
  _Code(this._email, this._type, this.digits, this.session);

  final String _email;
  final OtpType _type;
  final String digits;
  final GoTrueClient session;

  bool isFor(String email, OtpType type) => _email == email && _type == type;
}

/// Keeps the PKCE verifiers of one client only while it lives.
class _Verifiers extends GotrueAsyncStorage {
  final _values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> removeItem({required String key}) async => _values.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _values[key] = value;
}
