import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/routine_repository.dart';
import '../domain/activation.dart';
import '../domain/day.dart';
import '../domain/playing.dart';
import '../domain/routine.dart';

/// What plays at the moment [now], among all the [routines], and the [history]
/// that decides it.
typedef PlayingNow = ({
  DateTime now,
  List<Routine> routines,
  List<Activation> history,
  Playing? playing,
});

/// Builds with what plays now, and again when that or the day changes.
///
/// It sleeps until the next moment when something is different: an alert
/// passes, a block ends or the day changes. It also looks at the clock when the
/// app comes back, and every minute, because nobody tells when the clock is
/// changed or the computer was asleep.
class PlayingBuilder extends StatefulWidget {
  const PlayingBuilder({
    super.key,
    required this.routines,
    required this.now,
    required this.builder,
  });

  final RoutineRepository routines;
  final DateTime Function() now;

  /// The snapshot has no data while loading, and an error when the routines or
  /// what plays could not be read.
  final AsyncWidgetBuilder<PlayingNow> builder;

  @override
  State<PlayingBuilder> createState() => _PlayingBuilderState();
}

class _PlayingBuilderState extends State<PlayingBuilder>
    with WidgetsBindingObserver {
  static const _longestSleep = Duration(minutes: 1);

  late final StreamSubscription<List<Routine>> _routinesChanges;
  late final StreamSubscription<List<Activation>> _historyChanges;
  var _routines = const AsyncSnapshot<List<Routine>>.waiting();
  var _history = const AsyncSnapshot<List<Activation>>.waiting();

  var _shown = const AsyncSnapshot<PlayingNow>.waiting();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _routinesChanges = _listen(
      widget.routines.watchAll(),
      (snapshot) => _routines = snapshot,
    );
    _historyChanges = _listen(
      widget.routines.watchActivations(),
      (snapshot) => _history = snapshot,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _routinesChanges.cancel();
    _historyChanges.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _update();
  }

  StreamSubscription<T> _listen<T>(
    Stream<T> stream,
    void Function(AsyncSnapshot<T> snapshot) keep,
  ) => stream.listen(
    (data) {
      keep(AsyncSnapshot.withData(ConnectionState.active, data));
      _update();
    },
    onError: (Object error) {
      keep(AsyncSnapshot.withError(ConnectionState.active, error));
      _update();
    },
  );

  void _update() {
    _timer?.cancel();
    setState(() => _shown = _read());
  }

  AsyncSnapshot<PlayingNow> _read() {
    const active = ConnectionState.active;
    if (_routines.error ?? _history.error case final error?) {
      return AsyncSnapshot.withError(active, error);
    }
    final routines = _routines.data;
    final history = _history.data;
    if (routines == null || history == null) {
      return const AsyncSnapshot.waiting();
    }
    final now = widget.now();
    final playing = playingAt(history, routines, now);
    final sleep = nextChange(playing?.routine, now).difference(now);
    _timer = Timer(sleep < _longestSleep ? sleep : _longestSleep, _update);
    return AsyncSnapshot.withData(active, (
      now: now,
      routines: routines,
      history: history,
      playing: playing,
    ));
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _shown);
}
