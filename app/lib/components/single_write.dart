import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../data/refusals.dart';
import '../l10n/texts.dart';
import 'entry_problem.dart';

/// For pages that save or delete: one write at a time, and the page stays
/// until it ends.
mixin SingleWrite<T extends StatefulWidget> on State<T> {
  bool _busy = false;

  /// Whether a write is under way, or the question that comes before it.
  bool get isBusy => _busy;

  /// Runs [action] and returns its result. Returns null when another write is
  /// still running, and when [action] fails, which shows [failure].
  Future<R?> write<R>(String failure, Future<R?> Function() action) async {
    if (_busy) return null;
    setState(() => _busy = true);
    try {
      return await action();
    } on Exception catch (exception) {
      if (!mounted) return null;
      final texts = context.texts;
      ShadToaster.of(context).show(
        ShadToast.destructive(
          // Away from the Save button.
          alignment: Alignment.topCenter,
          title: Text(failure),
          description: Text(switch (exception) {
            RoutineGone() => texts.routineGone,
            BlockInUse(:final taskName, :final routines) => blockInUseText(
              taskName,
              routines,
              texts,
            ),
            _ => texts.nothingIsLost,
          }),
        ),
      );
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Closes the page this is on with [result], whatever is on top of it.
  void closePage([Object? result]) {
    if (!mounted) return;
    final page = ModalRoute.of(context)!;
    if (page.isCurrent) {
      Navigator.pop(context, result);
    } else if (page.isActive) {
      Navigator.removeRoute(context, page, result);
    }
  }
}
