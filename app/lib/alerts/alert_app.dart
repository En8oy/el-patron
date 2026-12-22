import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../config.dart';
import '../l10n/texts.dart';
import '../screens/alert_screen.dart';
import '../theme.dart';
import 'alert_content.dart';
import 'alert_device.dart';
import 'linux_alerts.dart';

/// All that an alert process of Linux does: it shows the alert that comes in
/// [input] and calls [end] with the code of its answer. It opens no database,
/// no account and no network.
Future<void> runAlertProcess(
  Stream<List<int>> input, {
  required void Function(int code) end,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  void answer(AlertAnswer answer) => end(exitCodeOf(answer));
  final AlertContent content;
  try {
    content = await readAlert(
      input,
      onParentGone: () => answer(AlertAnswer.failed),
    );
  } catch (_) {
    return answer(AlertAnswer.failed);
  }
  runApp(AlertApp(content: content, onAnswer: answer));
}

/// The app around an [AlertScreen] that is alone.
class AlertApp extends StatelessWidget {
  const AlertApp({super.key, required this.content, required this.onAnswer});

  final AlertContent content;
  final void Function(AlertAnswer answer) onAnswer;

  @override
  Widget build(BuildContext context) => ShadApp(
    title: appName,
    theme: patronTheme(content.brightness, content.look),
    locale: Locale(content.language.code),
    supportedLocales: AppTexts.supportedLocales,
    localizationsDelegates: const [AppTexts.delegate],
    home: AlertScreen(content: content, onAnswer: onAnswer),
  );
}
