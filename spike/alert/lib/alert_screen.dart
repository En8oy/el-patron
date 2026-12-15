import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'alert_args.dart';

/// The alert itself. It closes after [safetyTimeout] so that a bug in this
/// prototype can never lock someone out of their device.
class AlertScreen extends StatefulWidget {
  const AlertScreen({super.key, required this.message, required this.onAction});

  static const safetyTimeout = Duration(seconds: 60);

  final String message;
  final void Function(AlertAction action) onAction;

  @override
  State<AlertScreen> createState() => _AlertScreenState();
}

class _AlertScreenState extends State<AlertScreen> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      AlertScreen.safetyTimeout,
      () => widget.onAction(AlertAction.timeout),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 48),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.all(24),
                      textStyle: const TextStyle(fontSize: 28),
                    ),
                    onPressed: () => widget.onAction(AlertAction.start),
                    child: const Text('YES, PATRÓN'),
                  ),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () => widget.onAction(AlertAction.skip),
                    child: const Text('Skip this task'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
