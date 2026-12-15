import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../data/refusals.dart';
import '../l10n/texts.dart';
import 'entry_problem.dart';

/// The space around the text of a toast, the same as the theme's. The close
/// button sits in it, at the end.
const _toastPadding = EdgeInsetsDirectional.fromSTEB(24, 24, 32, 24);

/// What a toast leaves free above and below, beyond the safe area.
const _toastMargin = 16.0;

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
          padding: _toastPadding,
          description: _ToastText(failure, switch (exception) {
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

/// The [title] and [message] of a toast. They scroll when the window is too low
/// for them, as with large text.
class _ToastText extends StatelessWidget {
  const _ToastText(this.title, this.message);

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // The toaster leaves the top of the safe area free at both ends.
    final below = math.max(safe.top, math.max(safe.bottom, keyboard));
    final room =
        MediaQuery.heightOf(context) -
        safe.top -
        below -
        2 * _toastMargin -
        _toastPadding.vertical;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: math.max(0, room)),
      child: SingleChildScrollView(
        primary: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: ShadTheme.of(context).destructiveToastTheme.titleStyle,
            ),
            Text(message),
          ],
        ),
      ),
    );
  }
}
