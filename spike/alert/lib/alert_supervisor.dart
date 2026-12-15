import 'dart:async';

import 'alert_args.dart';

abstract class AlertProcess {
  Future<int> get exitCode;
  void kill();
}

typedef Launch = Future<AlertProcess> Function(AlertArgs args);

/// Keeps one alert process per monitor until the person picks an action.
class AlertSupervisor {
  AlertSupervisor(
    this._launch, {
    this.relaunchDelay = const Duration(seconds: 2),
    this.maxRelaunches = 5,
  });

  final Launch _launch;
  final Duration relaunchDelay;
  final int maxRelaunches;

  /// Returns the chosen action, or null if no monitor could show the alert.
  Future<AlertAction?> show(String message, {required int monitorCount}) async {
    final result = Completer<AlertAction?>();
    final running = <AlertProcess>{};

    Future<void> watch(int monitor) async {
      final args = AlertArgs(monitor: monitor, message: message);
      for (var attempt = 0; attempt <= maxRelaunches; attempt++) {
        if (attempt > 0) await Future<void>.delayed(relaunchDelay);
        if (result.isCompleted) return;

        final process = await _launch(args);
        if (result.isCompleted) {
          process.kill();
          return;
        }
        running.add(process);
        final action = AlertAction.fromCode(await process.exitCode);
        running.remove(process);

        if (result.isCompleted) return;
        if (action != null) {
          result.complete(action);
          for (final other in running.toList()) {
            other.kill();
          }
          return;
        }
      }
    }

    unawaited(
      Future.wait([for (var i = 0; i < monitorCount; i++) watch(i)]).then(
        (_) {
          if (!result.isCompleted) result.complete(null);
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
      ),
    );
    return result.future;
  }
}
