import 'dart:async';

import 'package:el_patron/account/auth_api.dart';

/// The accounts of the server.
class FakeAccounts {
  final _accounts = <String, ({Person person, String password})>{};
  int _created = 0;

  Person create(String email, {String password = 'password'}) {
    final person = Person(id: 'person-${++_created}', email: email);
    _accounts[email] = (person: person, password: password);
    return person;
  }

  bool has(Person? person) =>
      _accounts.values.any((account) => account.person.id == person?.id);

  void delete(Person person) => _accounts.remove(person.email);
}

/// What stays on a device when the app closes, apart from its database.
class FakeSessionFile {
  Person? person;
}

/// A device in front of the [FakeAccounts], which counts each step that it
/// takes with [onStep].
class FakeAuthApi implements AuthApi {
  FakeAuthApi(this.accounts, this.file) : _person = file.person;

  final FakeAccounts accounts;
  final FakeSessionFile file;

  /// Run before and after each change on the server or on the device.
  Future<void> Function()? onStep;

  /// Thrown instead of reaching the server, while it is not null.
  AuthProblem? problem;

  /// Like [problem], only when the code of a new account is asked again.
  AuthProblem? resendProblem;

  /// Whether the server does what it is asked but its answer is lost.
  bool loseAnswers = false;

  /// Whether the server no longer accepts the session.
  bool refuseSession = false;

  static const code = '123456';

  /// The emails that got a code.
  final sent = <String>[];

  /// The passwords of the accounts whose code was never typed.
  final _unconfirmed = <String, String>{};

  /// What was asked of the server, except with Google.
  int requests = 0;

  /// While it is not null, the answers wait for it.
  Completer<void>? answer;

  final _people = StreamController<Person?>.broadcast();
  Completer<void>? _google;
  int googleRequests = 0;
  Person? _person;

  @override
  Person? get person => _person;

  @override
  Stream<Person?> get people => _people.stream;

  /// A session that arrives or ends by itself.
  void change(Person? person) {
    _person = file.person = person;
    _people.add(person);
  }

  Future<void> _reach() async {
    requests++;
    await answer?.future;
    if (problem case final problem?) throw AuthRefused(problem);
  }

  @override
  Future<void> signIn(String email, String password) async {
    await _reach();
    if (_unconfirmed[email] == password) {
      throw const AuthRefused(AuthProblem.notConfirmed);
    }
    final account = accounts._accounts[email];
    if (account?.password != password) {
      throw const AuthRefused(AuthProblem.wrongPassword);
    }
    change(account!.person);
  }

  @override
  Future<void> signUp(String email, String password) async {
    await _reach();
    if (accounts._accounts.containsKey(email)) return;
    _unconfirmed[email] = password;
    sent.add(email);
  }

  @override
  Future<void> confirmSignUp(String email, String code) async {
    await _reach();
    if (code != FakeAuthApi.code || !sent.contains(email)) {
      throw const AuthRefused(AuthProblem.wrongCode);
    }
    final password = _unconfirmed.remove(email)!;
    change(accounts.create(email, password: password));
  }

  @override
  Future<void> sendRecovery(String email) async {
    await _reach();
    if (accounts._accounts.containsKey(email)) sent.add(email);
  }

  @override
  Future<void> resendSignUp(String email) async {
    await _reach();
    if (resendProblem case final problem?) throw AuthRefused(problem);
    if (_unconfirmed.containsKey(email)) sent.add(email);
  }

  @override
  Future<void> recover(String email, String code, String newPassword) async {
    await _reach();
    if (code != FakeAuthApi.code || !sent.contains(email)) {
      throw const AuthRefused(AuthProblem.wrongCode);
    }
    final person = accounts._accounts[email]!.person;
    accounts._accounts[email] = (person: person, password: newPassword);
    change(person);
  }

  @override
  Future<void> signInWithGoogle() async {
    googleRequests++;
    final google = _google = Completer();
    await google.future;
  }

  /// The browser comes back with [person].
  void returnFromGoogle(Person person) {
    change(person);
    _google!.complete();
    _google = null;
  }

  @override
  void cancelGoogle() {
    _google?.completeError(const AuthRefused(AuthProblem.cancelled));
    _google = null;
  }

  @override
  Future<void> signOut() async {
    await onStep?.call();
    change(null);
  }

  @override
  Future<void> deleteAccount() async {
    await onStep?.call();
    await _reach();
    if (refuseSession) {
      change(null);
      throw const AuthRefused(AuthProblem.unknown);
    }
    accounts.delete(_person!);
    await onStep?.call();
    if (loseAnswers) throw const AuthRefused(AuthProblem.offline);
  }
}
