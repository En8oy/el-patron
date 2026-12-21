import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../account/auth_api.dart';
import '../data/refusals.dart';
import '../l10n/texts.dart';
import 'account_problem.dart';
import 'entry_problem.dart';

/// The space around the text of a toast, the same as the theme's. The cross of
/// the close button sits in it, at the end.
const _toastPadding = EdgeInsetsDirectional.fromSTEB(24, 24, 32, 24);

/// What a toast leaves free above and below, beyond the safe area.
const _toastMargin = 16.0;

/// How long a person has to read [message]: 5 seconds when it is short, and a
/// second for each word when it is longer.
Duration _timeToRead(String message) {
  final words = message.split(RegExp(r'\s+')).length;
  return Duration(seconds: words <= 15 ? 5 : words);
}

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
      final toaster = ShadToaster.of(context);
      toaster.show(
        ShadToast.destructive(
          // A new one starts its own time, also over another.
          key: UniqueKey(),
          // Away from the Save button.
          alignment: Alignment.topCenter,
          // The text closes it, see _ToastText. The toaster would do it even
          // while the person is reading.
          duration: const Duration(days: 1),
          padding: EdgeInsets.zero,
          // _ToastText has its own.
          closeIcon: const SizedBox.shrink(),
          description: _ToastText(
            title: failure,
            message: switch (exception) {
              RoutineGone() => texts.routineGone,
              TaskGone() => texts.taskGone,
              AuthRefused(:final problem) => problem.textIn(texts),
              BlockInUse(:final taskName, :final routines) => blockInUseText(
                taskName,
                routines,
                texts,
              ),
              _ => texts.nothingIsLost,
            },
            onClose: toaster.hide,
          ),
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

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = ShadTheme.of(context).colorScheme.destructiveForeground;
    return ShadIconButton.ghost(
      icon: Icon(LucideIcons.x, size: 16, semanticLabel: context.texts.close),
      foregroundColor: ink,
      hoverForegroundColor: ink,
      // The toast keeps its color under the cross.
      hoverBackgroundColor: ink.withValues(alpha: 0),
      onPressed: onPressed,
    );
  }
}

/// The [title] and [message] of a toast. They scroll when the window is too low
/// for them, as with large text. Calls [onClose] from its close button, and after
/// the time to read them, which starts again when the person touches or scrolls
/// the toast.
class _ToastText extends StatefulWidget {
  const _ToastText({
    required this.title,
    required this.message,
    required this.onClose,
  });

  final String title;
  final String message;
  final VoidCallback onClose;

  @override
  State<_ToastText> createState() => _ToastTextState();
}

class _ToastTextState extends State<_ToastText> {
  Timer? _timer;
  int _touches = 0;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Gives the whole time again, once nothing touches the toast. A touch can
  /// outlive it.
  void _restart() {
    _timer?.cancel();
    if (!mounted || _touches > 0) return;
    _timer = Timer(
      _timeToRead('${widget.title} ${widget.message}'),
      widget.onClose,
    );
  }

  void _touch(int change) {
    _touches += change;
    _restart();
  }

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
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _touch(1),
      onPointerUp: (_) => _touch(-1),
      onPointerCancel: (_) => _touch(-1),
      child: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (_) {
              _restart();
              return false;
            },
            child: Container(
              width: double.infinity,
              padding: _toastPadding,
              constraints: BoxConstraints(
                maxHeight: math.max(0, room) + _toastPadding.vertical,
              ),
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: ShadTheme.of(context)
                          .destructiveToastTheme
                          .titleStyle,
                    ),
                    Text(widget.message),
                  ],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: 0,
            end: 0,
            child: _CloseButton(onPressed: widget.onClose),
          ),
        ],
      ),
    );
  }
}
