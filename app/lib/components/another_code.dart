import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import 'growing_button.dart';

/// How long the server takes to send another code to the same email.
const _wait = Duration(minutes: 1);

/// The button to ask for another code. Until a minute after [askedAt] it says
/// how long is left instead.
class AnotherCode extends StatefulWidget {
  const AnotherCode({
    super.key,
    required this.askedAt,
    required this.now,
    required this.onPressed,
  });

  /// Null when there is nothing to wait for.
  final DateTime? askedAt;

  final DateTime Function() now;
  final VoidCallback onPressed;

  @override
  State<AnotherCode> createState() => _AnotherCodeState();
}

class _AnotherCodeState extends State<AnotherCode> {
  Timer? _timer;

  /// From the clock, because timers stop while a phone sleeps.
  int get _secondsLeft {
    final askedAt = widget.askedAt;
    if (askedAt == null) return 0;
    final left = _wait - widget.now().difference(askedAt);
    // The clock may have been set back.
    return (left.inMilliseconds / 1000).ceil().clamp(0, _wait.inSeconds);
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(AnotherCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.askedAt != oldWidget.askedAt) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    if (_secondsLeft == 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft == 0) timer.cancel();
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final seconds = _secondsLeft;
    if (seconds > 0) {
      return Text(
        texts.anotherCodeIn(seconds),
        style: ShadTheme.of(context).textTheme.muted.copyWith(
          // So that the line does not move with each second.
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    }
    return GrowingButton(
      label: texts.sendAnotherCode,
      onPressed: widget.onPressed,
    );
  }
}
