import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart';

import '../data/sync_store.dart';
import '../sync/sync_runner.dart';
import 'auth_api.dart';

export 'auth_api.dart';

/// Whose the data of this device is, and whether it can sync.
@immutable
sealed class AccountState {
  const AccountState();
}

class SignedOut extends AccountState {
  const SignedOut();
}

class SignedIn extends AccountState {
  const SignedIn(this.person);

  final Person person;

  @override
  bool operator ==(Object other) => other is SignedIn && other.person == person;

  @override
  int get hashCode => Object.hash(SignedIn, person);
}

/// The data stays and can change, but [email] has to sign in again to sync.
class SessionExpired extends AccountState {
  const SessionExpired(this.email);

  final String email;

  @override
  bool operator ==(Object other) =>
      other is SessionExpired && other.email == email;

  @override
  int get hashCode => Object.hash(SessionExpired, email);
}

/// Joins the session, the data of this device and its sync, so that the data of
/// a person is never under the session of another.
///
/// The session and the data are stored apart, and the app may close between
/// both. What cannot be left half done is written down with the data before it
/// starts, and [open] finishes it.
class Account {
  Account(this._auth, this._store, this.sync);

  final AuthApi _auth;
  final SyncStore _store;

  /// Started and stopped by the account.
  final SyncRunner sync;

  final _state = ValueNotifier<AccountState>(const SignedOut());
  StreamSubscription<Person?>? _people;
  Future<void>? _opened;

  /// The end of what was asked last. See [_inTurn].
  Future<void> _last = Future.value();

  /// Moves when Google is cancelled.
  int _googleTurn = 0;

  bool _syncing = false;

  /// Whether the server was asked to delete the account and its answer is not
  /// known. The next sync finds out.
  bool _mayBeDeleted = false;

  /// [SignedOut] until [open] ends.
  ValueListenable<AccountState> get state => _state;

  /// The ways to sign in, that also take care of the data of this device.
  late final AuthApi auth = _AccountAuth(this);

  /// Finds how the device was left. Needs no internet.
  Future<void> open() => _opened ??= _open();

  Future<void> _open() {
    final opened = _inTurn(() async {
      if (await _store.leaving() case final id?) {
        if (_auth.person?.id == id) await _auth.signOut();
        await _store.forgetLeaving();
      }
      _mayBeDeleted = await _store.isDeleting();
      await _settle();
    });
    _people = _auth.people.listen((_) => _later(_settle));
    sync.status.addListener(_onSync);
    return opened;
  }

  /// Syncs, and returns how many changes are left to send.
  Future<int> tryToEmpty() async {
    await sync.syncNow();
    return _store.pending();
  }

  /// Deletes the data of the account from this device and signs out, with or
  /// without internet.
  Future<void> signOut() {
    _cancelGoogle();
    return _inTurn(() async {
      await _stopSync();
      try {
        await _leave();
      } catch (_) {
        await _settle();
        rethrow;
      }
    });
  }

  /// Deletes the account from the server, and then its data from this device.
  /// Without the first, nothing changes here.
  Future<void> deleteAccount() {
    _cancelGoogle();
    return _inTurn(() async {
      if (_auth.person == null) throw const AuthRefused(AuthProblem.unknown);
      await _stopSync();
      final before = _mayBeDeleted;
      try {
        await _setMayBeDeleted(true);
        await _auth.deleteAccount();
        await _leave();
      } catch (_) {
        // A refused session deleted nothing. After any other failure, such as a
        // lost answer, it may be done: the sync that starts now will tell.
        if (_auth.person == null) await _setMayBeDeleted(before);
        await _settle();
        if (_state.value is SignedOut) return;
        rethrow;
      }
    });
  }

  /// Stops everything, without signing out.
  Future<void> dispose() async {
    _cancelGoogle();
    await _people?.cancel();
    sync.status.removeListener(_onSync);
    await _inTurn(_stopSync);
  }

  /// Runs [action], which may bring a session.
  Future<void> _signIn(Future<void> Function() action) {
    _cancelGoogle();
    return _inTurn(() async {
      // Nothing may be sent while it is not known whose the session is.
      await _stopSync();
      try {
        await action();
      } catch (_) {
        await _settle();
        rethrow;
      }
      if (!await _settle()) throw const AuthRefused(AuthProblem.otherAccount);
    });
  }

  Future<void> _signInWithGoogle() {
    late final int turn;
    final signedIn = _signIn(() async {
      // It may have been cancelled before this began.
      if (turn != _googleTurn) throw const AuthRefused(AuthProblem.cancelled);
      await _auth.signInWithGoogle();
    });
    turn = _googleTurn;
    return signedIn;
  }

  void _cancelGoogle() {
    _googleTurn++;
    _auth.cancelGoogle();
  }

  /// Makes the state and the sync follow the session and the owner of the data.
  /// Returns false when the session was of another person, and was dropped.
  Future<bool> _settle() async {
    final person = _auth.person;
    final owner = await _store.owner();
    if (person == null || (owner != null && owner != person.id)) {
      await _stopSync();
      if (person != null) await _auth.signOut();
      if (owner == null) {
        _state.value = const SignedOut();
      } else if (person == null && _mayBeDeleted) {
        await _leave();
      } else {
        _state.value = SessionExpired(await _store.ownerEmail() ?? '');
      }
      return person == null;
    }
    if (owner == null || await _store.ownerEmail() != person.email) {
      await _store.setOwner(person.id, person.email);
    }
    _state.value = SignedIn(person);
    if (!_syncing) {
      _syncing = true;
      sync.start();
    }
    return true;
  }

  /// Empties this device and drops the session. The data goes first, and with
  /// it stays written whose session is left to drop.
  Future<void> _leave() async {
    final id = await _store.owner() ?? _auth.person?.id;
    await _store.clearAccount(leaving: id);
    _mayBeDeleted = false;
    try {
      await _auth.signOut();
      await _store.forgetLeaving();
    } catch (error, stack) {
      // The next opening finishes it.
      _log(error, stack);
    }
    _state.value = const SignedOut();
  }

  Future<void> _stopSync() {
    _syncing = false;
    return sync.stop();
  }

  Future<void> _setMayBeDeleted(bool value) async {
    await _store.setDeleting(value);
    _mayBeDeleted = value;
  }

  void _onSync() {
    switch (sync.status.value) {
      case SignInAgain():
        _later(() async {
          // Someone may have signed in meanwhile.
          if (sync.status.value is! SignInAgain) return;
          await _stopSync();
          // The server refuses it, so it would only fail again.
          await _auth.signOut();
          await _settle();
        });
      case Synced(at: _?) when _mayBeDeleted:
        // The account is still there.
        _later(() => _setMayBeDeleted(false));
      case _:
    }
  }

  /// Runs one [action] after another: each has several steps, and needs what
  /// the one before left.
  Future<T> _inTurn<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// The same for what nobody waits for.
  void _later(Future<void> Function() action) =>
      unawaited(_inTurn(action).catchError(_log));

  static void _log(Object error, StackTrace stack) =>
      log('The account', name: 'account', error: error, stackTrace: stack);
}

/// Lets a session in only through [Account._signIn].
class _AccountAuth implements AuthApi {
  _AccountAuth(this._account);

  final Account _account;

  AuthApi get _auth => _account._auth;

  @override
  Person? get person => _auth.person;

  @override
  Stream<Person?> get people => _auth.people;

  @override
  Future<void> signIn(String email, String password) =>
      _account._signIn(() => _auth.signIn(email, password));

  @override
  Future<void> signUp(String email, String password) =>
      _account._signIn(() => _auth.signUp(email, password));

  @override
  Future<void> confirmSignUp(String email, String code) =>
      _account._signIn(() => _auth.confirmSignUp(email, code));

  @override
  Future<void> sendRecovery(String email) =>
      _account._signIn(() => _auth.sendRecovery(email));

  @override
  Future<void> recover(String email, String code, String newPassword) =>
      _account._signIn(() => _auth.recover(email, code, newPassword));

  @override
  Future<void> resendSignUp(String email) =>
      _account._signIn(() => _auth.resendSignUp(email));

  @override
  Future<void> signInWithGoogle() => _account._signInWithGoogle();

  @override
  void cancelGoogle() => _account._cancelGoogle();

  @override
  Future<void> signOut() => _account.signOut();

  @override
  Future<void> deleteAccount() => _account.deleteAccount();
}
