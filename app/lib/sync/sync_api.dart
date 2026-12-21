import '../data/sync_store.dart';

/// The version of the data that this app understands, which goes with each
/// request. The same as the schema version of the database.
const dataVersion = 4;

/// A page of what is new on the server.
class Pulled {
  const Pulled({
    required this.rows,
    required this.revision,
    required this.more,
    required this.now,
  });

  final SyncRows rows;

  /// The number of the last change in [rows]: where the next page starts.
  final int revision;

  /// Whether there is another page.
  final bool more;

  /// The time of the server when the request arrived.
  final DateTime now;
}

/// The server, as the sync sees it. The requests throw a [SyncFailure].
abstract interface class SyncApi {
  /// Sends [changes], which are stored whole or not at all. Returns the rows
  /// that the server kept instead of the ones sent.
  Future<SyncRows> push(SyncRows changes);

  /// The changes after the one with the number [since], in order.
  Future<Pulled> pull(int since);

  /// Emits when something may have moved on the server. It may stay silent, and
  /// has no errors.
  Stream<void> get changes;
}

/// Why a sync could not end.
sealed class SyncFailure implements Exception {
  const SyncFailure();
}

/// The server cannot be reached.
class Offline extends SyncFailure {
  const Offline();
}

/// The person has to sign in again.
class SessionEnded extends SyncFailure {
  const SessionEnded();
}

/// The account of the session no longer exists. Unlike [SessionEnded], it is
/// the server who says it.
class AccountDeleted extends SyncFailure {
  const AccountDeleted();
}

/// The server no longer accepts the [dataVersion] of this app.
class AppTooOld extends SyncFailure {
  const AppTooOld();
}

/// Anything else that went wrong, there or here.
class ServerFailure extends SyncFailure {
  const ServerFailure(this.cause);

  final Object cause;

  @override
  String toString() => 'ServerFailure($cause)';
}
