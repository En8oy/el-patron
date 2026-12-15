import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'alert_args.dart';
import 'alert_screen.dart';
import 'alert_supervisor.dart';
import 'platform_api.dart';

void main(List<String> args) {
  final alert = AlertArgs.parse(args);
  runApp(
    MaterialApp(
      title: 'El Patrón',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: alert == null
          ? const ControlPanel()
          : AlertScreen(
              message: alert.message,
              onAction: (action) => exit(action.code),
            ),
    ),
  );
}

class _SystemAlertProcess implements AlertProcess {
  _SystemAlertProcess(this._process);

  final Process _process;

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  void kill() => _process.kill();
}

Future<AlertProcess> _launchAlert(AlertArgs args) async {
  final process = await Process.start(
    Platform.resolvedExecutable,
    args.toArgs(),
  );
  // Unread output would eventually block the alert process.
  process.stdout.drain<void>();
  process.stderr.drain<void>();
  return _SystemAlertProcess(process);
}

/// Lets the tester fire an alert and see how it ended.
class ControlPanel extends StatefulWidget {
  const ControlPanel({super.key});

  @override
  State<ControlPanel> createState() => _ControlPanelState();
}

class _ControlPanelState extends State<ControlPanel> {
  final _platform = PlatformApi();
  final _message = TextEditingController(text: "El Patrón doesn't ask twice.");
  final _seconds = TextEditingController(text: '10');
  String _status = 'No alert yet';
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    _seconds.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final delay = Duration(seconds: int.tryParse(_seconds.text) ?? 10);
    setState(() {
      _busy = true;
      _status = 'Alert in ${delay.inSeconds} s';
    });
    String status;
    try {
      if (Platform.isAndroid) {
        await _platform.schedule(delay, _message.text);
        status = 'Alert scheduled in ${delay.inSeconds} s';
      } else {
        await Future<void>.delayed(delay);
        final action = await AlertSupervisor(_launchAlert)
            .show(_message.text, monitorCount: await _platform.monitorCount());
        status = 'Last action: ${action?.name ?? 'the alert could not open'}';
      }
    } catch (error) {
      status = 'Error: $error';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = status;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('El Patrón · alert test')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _message,
            decoration: const InputDecoration(labelText: 'Message'),
          ),
          TextField(
            controller: _seconds,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Seconds to wait'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _test,
            child: const Text('Test'),
          ),
          const SizedBox(height: 24),
          Text(_status),
        ],
      ),
    );
  }
}
