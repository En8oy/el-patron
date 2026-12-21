import '../data/sync_store.dart';
import '../sync/sync_api.dart';
import 'auth_api.dart';

/// The accounts when the client of the server cannot start: nobody has a
/// session, and nothing can be asked.
class UnavailableAuthApi implements AuthApi {
  const UnavailableAuthApi();

  static Future<void> _refuse() async =>
      throw const AuthRefused(AuthProblem.unavailable);

  @override
  Person? get person => null;

  @override
  Stream<Person?> get people => const Stream.empty();

  @override
  Future<void> signIn(String email, String password) => _refuse();

  @override
  Future<void> signUp(String email, String password) => _refuse();

  @override
  Future<void> confirmSignUp(String email, String code) => _refuse();

  @override
  Future<void> sendRecovery(String email) => _refuse();

  @override
  Future<void> recover(String email, String code, String newPassword) =>
      _refuse();

  @override
  Future<void> resendSignUp(String email) => _refuse();

  @override
  Future<void> signInWithGoogle() => _refuse();

  @override
  void cancelGoogle() {}

  /// The stored session, if any, is still there.
  @override
  Future<void> signOut() => _refuse();

  @override
  Future<void> deleteAccount() => _refuse();
}

/// The sync beside [UnavailableAuthApi]. It never starts without a session.
class UnavailableSyncApi implements SyncApi {
  const UnavailableSyncApi();

  @override
  Future<SyncRows> push(SyncRows changes) async => throw const SessionEnded();

  @override
  Future<Pulled> pull(int since) async => throw const SessionEnded();

  @override
  Stream<void> get changes => const Stream.empty();
}

/// Keeps written whose session is left to drop, for an opening that can do it.
class UnavailableSyncStore extends SyncStore {
  UnavailableSyncStore(super.db);

  @override
  Future<void> forgetLeaving() async {}
}
