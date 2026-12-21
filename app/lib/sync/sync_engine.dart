import 'dart:async';

import '../data/sync_store.dart';
import 'sync_api.dart';

/// How many times a sync sends what its own repairs changed.
const _maxRounds = 5;

/// Longer than any request may take.
const _longestRequest = Duration(minutes: 1);

/// Takes the changes of this device to the server, and those of the server to
/// this device.
class SyncEngine {
  /// [repair] fixes what a mix of changes can break, after each download. What
  /// it leaves waiting is sent in the same sync. It tells whether it changed
  /// something. [now] is the clock of the device.
  SyncEngine(this._store, this._api, {this._repair, this._now = DateTime.now});

  final SyncStore _store;
  final SyncApi _api;
  final Future<bool> Function()? _repair;
  final DateTime Function() _now;

  Future<void>? _running;
  bool _stopped = false;

  /// Ends the wait for the request under way.
  void Function()? _abandon;

  /// The time of the device minus the one of the server, as measured by the last
  /// download. Negative when the clock is behind, or looks so because the
  /// request was slow.
  Duration _offset = Duration.zero;

  /// The latest time that [_correctClock] gave to a row.
  DateTime? _corrected;

  /// Downloads what is new and sends what waits. Two calls at once share one
  /// run. Throws a [SyncFailure], also when the repairs never settle.
  ///
  /// After [stop] it does nothing, and a run under way ends without an error.
  Future<void> sync() =>
      _running ??= _run().whenComplete(() => _running = null);

  /// Stops for good. A run under way ends without waiting for the network, and
  /// writes nothing from its current step on.
  void stop() {
    _stopped = true;
    _abandon?.call();
    _abandon = null;
  }

  Future<void> _run() async {
    if (_stopped) return;
    try {
      await _download();
      for (var round = 0; round < _maxRounds; round++) {
        // Without changes of ours, what was just downloaded is still the last.
        if (await _send()) await _download();
        final repair = _repair;
        if (repair == null) break;
        final repaired = await _write(repair);
        if (await _store.pending() == 0) break;
        // What a person saved meanwhile waits for the next sync.
        if (repaired && round == _maxRounds - 1) throw const RepairsUnsettled();
      }
      await _write(() => _store.setLastSync(_now()));
    } on _Stopped {
      return;
    } on SyncFailure {
      rethrow;
    } catch (error, stack) {
      Error.throwWithStackTrace(ServerFailure(error), stack);
    }
  }

  /// Gathers every page before writing, so that nobody sees or edits half of a
  /// download.
  Future<void> _download() async {
    final since = await _store.revision();
    final rows = <String, List<SyncRow>>{};
    var revision = since;
    Duration? offset;
    for (var more = true; more;) {
      final asked = _now();
      final page = await _answer(() => _api.pull(revision));
      // Counted from before the request left, so the time it takes is never
      // taken for a clock that is ahead. The quickest request is the closest.
      final measured = asked.difference(page.now);
      if (offset == null || measured > offset) offset = measured;
      // Only a clock that jumped can have given a time this late.
      if (_corrected case final corrected?
          when corrected.isAfter(page.now.add(_longestRequest))) {
        _corrected = null;
      }

      for (final MapEntry(key: table, value: ofTable) in page.rows.entries) {
        rows.putIfAbsent(table, () => []).addAll(ofTable);
      }
      if (page.more && page.revision <= revision) {
        throw StateError('More changes after $revision, but none came');
      }
      revision = page.revision;
      more = page.more;
    }
    _offset = offset!;
    if (revision == since) return;
    await _write(() => _store.applyDownloaded(rows, revision: revision));
  }

  /// Sends until nothing waits. Returns whether something did.
  Future<bool> _send() async {
    for (var sent = false; ; sent = true) {
      await _correctClock();
      final changes = await _store.nextToSend();
      if (changes.isEmpty) return sent;
      final kept = await _answer(() => _api.push(changes));
      await _write(() async {
        await _store.applyDownloaded(kept);
        await _store.markSent(changes);
      });
    }
  }

  /// Takes the waiting rows out of the future before they are sent.
  Future<void> _correctClock() async {
    // Never before the time of the server. With a clock that is behind, an edit
    // is stamped just after the row it changes, which is later than the time of
    // the device but not in the future.
    var now = _now().toUtc().subtract(_offset);
    // A slower request may have given a later time before. Those rows may be on
    // the server already, so they must not move again.
    if (_corrected case final corrected? when corrected.isAfter(now)) {
      now = corrected;
    }
    final ahead = _offset.isNegative ? Duration.zero : _offset;
    await _write(() => _store.correctClock(ahead: ahead, now: now));
    _corrected = now;
  }

  /// Waits for the answer of [request], but no longer than until [stop].
  Future<T> _answer<T>(Future<T> Function() request) {
    _checkStopped();
    final stopped = Completer<T>();
    _abandon = () => stopped.completeError(const _Stopped());
    return Future.any([request(), stopped.future])
        .whenComplete(() => _abandon = null);
  }

  /// Runs [action] in a transaction that is undone if [stop] comes before its
  /// end.
  Future<T> _write<T>(Future<T> Function() action) =>
      _store.transaction(() async {
        _checkStopped();
        final result = await action();
        _checkStopped();
        return result;
      });

  void _checkStopped() {
    if (_stopped) throw const _Stopped();
  }
}

/// Ends a run after [SyncEngine.stop].
class _Stopped implements Exception {
  const _Stopped();
}

/// The repairs still changed something in the last round of a sync. The cause
/// of a [ServerFailure].
class RepairsUnsettled implements Exception {
  const RepairsUnsettled();
}
