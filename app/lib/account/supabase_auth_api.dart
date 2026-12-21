import 'dart:async';
import 'dart:developer';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../sync/supabase_sync_api.dart';
import 'auth_api.dart';
import 'google_return.dart';

/// The accounts of the Supabase project.
class SupabaseAuthApi implements AuthApi {
  /// [_storage] is where the client keeps its session.
  SupabaseAuthApi(
    this._client,
    this._storage,
    this._google, {
    this._timeout = const Duration(seconds: 30),
  });

  final SupabaseClient _client;
  final LocalStorage _storage;
  final GoogleSignIn _google;
  final Duration _timeout;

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
  Future<void> signIn(String email, String password) => _ask(
    () => _auth.signInWithPassword(email: email.trim(), password: password),
  );

  @override
  Future<void> signUp(String email, String password) async {
    _checkLength(password);
    await _ask(() async {
      try {
        await _auth.signUp(email: email.trim(), password: password);
      } on AuthException catch (error) {
        // The server only says it when it does not confirm the emails.
        if (error.code != 'user_already_exists') rethrow;
      }
    });
  }

  @override
  Future<void> confirmSignUp(String email, String code) =>
      _verify(email, code, OtpType.signup);

  @override
  Future<void> sendRecovery(String email) =>
      _send(() => _auth.resetPasswordForEmail(email.trim()));

  @override
  Future<void> resendSignUp(String email) =>
      _send(() => _auth.resend(email: email.trim(), type: OtpType.signup));

  @override
  Future<void> recover(String email, String code, String newPassword) async {
    _checkLength(newPassword);
    await _verify(email, code, OtpType.recovery);
    try {
      await _ask(() async {
        try {
          await _auth.updateUser(UserAttributes(password: newPassword));
        } on AuthException catch (error) {
          // They remembered it.
          if (error.code != 'same_password') rethrow;
        }
      });
    } catch (_) {
      // Without the new password it did not work, so nobody is signed in.
      await signOut();
      rethrow;
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    final code = await _google.code((back) async {
      final page = await _auth.getOAuthSignInUrl(
        provider: OAuthProvider.google,
        redirectTo: '$back',
        // Otherwise the browser repeats the last account without asking.
        queryParams: {'prompt': 'select_account'},
      );
      return Uri.parse(page.url);
    });
    await _ask(() => _auth.exchangeCodeForSession(code));
  }

  @override
  void cancelGoogle() => _google.cancel();

  @override
  Future<void> signOut() async {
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
    try {
      await _client.rpc<void>('delete_account').timeout(_timeout);
    } on PostgrestException catch (error) {
      if (error.message == 'unknown_person') return;
      if (isSessionRefused(error)) await signOut();
      throw AuthRefused(_toProblem(error));
    } catch (error) {
      throw AuthRefused(_toProblem(error));
    }
  }

  static void _checkLength(String password) {
    if (password.runes.length < minimumPasswordLength) {
      throw const AuthRefused(AuthProblem.weakPassword);
    }
  }

  Future<void> _verify(String email, String code, OtpType type) => _ask(
    () => _auth.verifyOTP(
      email: email.trim(),
      token: code.replaceAll(RegExp(r'\s'), ''),
      type: type,
    ),
    // The server says it of an empty code.
    invalid: AuthProblem.wrongCode,
  );

  /// Sends an email. When the server refuses because it sent one less than a
  /// minute ago, there is a code on its way already. Saying more would tell
  /// that the email has an account.
  Future<void> _send(Future<void> Function() request) => _ask(() async {
    try {
      await request();
    } on AuthException catch (error) {
      final justSent =
          error.code == 'over_email_send_rate_limit' &&
          error.message.contains(RegExp(r'after \d+ second'));
      if (!justSent) rethrow;
    }
  });

  /// [invalid] is the problem when the server cannot read what it was given.
  Future<void> _ask(
    Future<void> Function() request, {
    AuthProblem invalid = AuthProblem.invalidEmail,
  }) async {
    try {
      await request().timeout(_timeout);
    } catch (error) {
      throw AuthRefused(_toProblem(error, invalid: invalid));
    }
  }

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
          // The second one only comes with the right password. Its way out is
          // the same: to recover the password, or to create the account again.
          case 'invalid_credentials' || 'email_not_confirmed':
            return AuthProblem.wrongPassword;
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
