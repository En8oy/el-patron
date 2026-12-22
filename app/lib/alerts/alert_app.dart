import 'dart:async';

import 'package:flutter/services.dart';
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

/// All that AlertActivity.kt shows on Android: the alert that is due, and those
/// that come after it. It opens no database, no account and no network.
Future<void> runAndroidAlert() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.elpatron.app/alert');
  // Android closes it, or sends the next one.
  void answer(String? id, AlertAnswer answer) => channel.invokeMethod<void>(
    'answer',
    {'id': id, 'answer': answer.name},
  ).ignore();

  void show(String text) {
    final AlertContent content;
    try {
      content = AlertContent.fromJson(text);
    } on FormatException {
      return answer(null, AlertAnswer.failed);
    }
    runApp(
      AlertApp(
        key: ValueKey(content.id),
        content: content,
        onAnswer: (given) => answer(content.id, given),
      ),
    );
  }

  channel.setMethodCallHandler((call) async {
    if ((call.method, call.arguments) case ('show', final String text)) {
      show(text);
    }
  });
  // Null when it was taken away while this started.
  if (await channel.invokeMethod<String>('content') case final text?) {
    show(text);
  }
}

/// The app around an [AlertScreen] that is alone.
class AlertApp extends StatelessWidget {
  const AlertApp({super.key, required this.content, required this.onAnswer});

  final AlertContent content;
  final void Function(AlertAnswer answer) onAnswer;

  @override
  Widget build(BuildContext context) => ShadApp(
    title: appName,
    theme: patronTheme(
      content.brightness ?? MediaQuery.platformBrightnessOf(context),
      content.look,
    ),
    locale: Locale(content.language.code),
    supportedLocales: AppTexts.supportedLocales,
    localizationsDelegates: const [AppTexts.delegate],
    home: AlertScreen(content: content, onAnswer: onAnswer),
  );
}
