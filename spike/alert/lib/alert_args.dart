import 'dart:convert';

/// How an alert ended. On PC, [code] is the alert process's exit code.
enum AlertAction {
  start(10),
  skip(11),
  timeout(12);

  const AlertAction(this.code);

  final int code;

  static AlertAction? fromCode(int code) {
    for (final action in values) {
      if (action.code == code) return action;
    }
    return null;
  }
}

/// Command-line arguments that turn the app into an alert for one monitor.
///
/// Native code reads `--alert` and `--monitor` before Flutter starts. The
/// message is encoded so no text can be mistaken for another argument.
class AlertArgs {
  const AlertArgs({required this.monitor, required this.message});

  static const _flag = '--alert';
  static const _monitor = '--monitor=';
  static const _message = '--message-b64=';

  final int monitor;
  final String message;

  List<String> toArgs() => [
    _flag,
    '$_monitor$monitor',
    '$_message${base64Url.encode(utf8.encode(message))}',
  ];

  static AlertArgs? parse(List<String> args) {
    if (!args.contains(_flag)) return null;
    String value(String prefix) => args
        .firstWhere((arg) => arg.startsWith(prefix), orElse: () => prefix)
        .substring(prefix.length);
    return AlertArgs(
      monitor: int.tryParse(value(_monitor)) ?? 0,
      message: utf8.decode(base64Url.decode(value(_message))),
    );
  }
}
