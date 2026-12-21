import 'package:flutter/foundation.dart';

/// Someone with an account.
@immutable
class Person {
  const Person({required this.id, required this.email});

  final String id;
  final String email;

  @override
  bool operator ==(Object other) =>
      other is Person && other.id == id && other.email == email;

  @override
  int get hashCode => Object.hash(id, email);
}

/// Why something about the account could not be done.
enum AuthProblem {
  /// The email or the password: which of them is never known.
  wrongPassword,

  /// The right password of an email whose code was never typed. A new one can
  /// be sent with [AuthApi.resendSignUp].
  notConfirmed,

  /// The code is wrong or no longer works.
  wrongCode,

  /// No other code was sent: the last one was accepted, but what came after it
  /// failed. It can be given again.
  codeStillWorks,

  /// Shorter than [minimumPasswordLength], or longer than the server takes.
  weakPassword,
  invalidEmail,
  offline,
  tooMany,
  cancelled,

  /// The data of this device belongs to another account.
  otherAccount,

  /// The server cannot be used on this device until the app opens again.
  unavailable,
  unknown,
}

class AuthRefused implements Exception {
  const AuthRefused(this.problem);

  final AuthProblem problem;

  @override
  String toString() => 'AuthRefused(${problem.name})';
}

/// The shortest password of an account, here and on the server.
const minimumPasswordLength = 8;

/// The accounts of the server and the session of this device. What cannot be
/// done throws an [AuthRefused].
abstract interface class AuthApi {
  /// Who has a session on this device, also when it needs renewing.
  Person? get person;

  /// Emits when [person] changes. It has no errors.
  Stream<Person?> get people;

  Future<void> signIn(String email, String password);

  /// Asks for an account, which begins with [confirmSignUp]. An email that
  /// already has one looks the same, but gets no code. After an
  /// [AuthProblem.codeStillWorks], [password] is the one that the account gets.
  Future<void> signUp(String email, String password);

  /// Signs in with the code of a new account.
  Future<void> confirmSignUp(String email, String code);

  /// Sends a code to choose another password, if the email has an account.
  Future<void> sendRecovery(String email);

  /// Changes the password and signs in.
  Future<void> recover(String email, String code, String newPassword);

  /// Sends the code of [signUp] again.
  Future<void> resendSignUp(String email);

  /// Continues in the browser, and completes when it comes back.
  Future<void> signInWithGoogle();

  /// Ends the wait of [signInWithGoogle], as cancelled.
  void cancelGoogle();

  /// Forgets the session of this device, without waiting for the server. The
  /// other devices keep theirs.
  Future<void> signOut();

  /// Deletes the account and its data from the server, or finds that it was
  /// already deleted. When the session is refused, there is no [person] after.
  Future<void> deleteAccount();
}
