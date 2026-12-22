import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_window.dart';

/// The window, the monitors and the notifications of Linux, which linux/runner
/// looks after. There is one, in `main`.
class LinuxDesktop implements AppWindow {
  LinuxDesktop() {
    _channel.setMethodCallHandler(_fromSystem);
  }

  static const _channel = MethodChannel('dev.elpatron.app/linux');

  final _touched = StreamController<int>.broadcast();
  final _hidden = StreamController<void>.broadcast();
  final _closeAsked = StreamController<void>.broadcast();
  final _cannotNotify = ValueNotifier(false);
  final _monitorsChanged = StreamController<void>.broadcast();
  final _forgotten = StreamController<int>.broadcast();

  /// How long after a notification closes it can still say that it was touched:
  /// each desktop tells them in its own order.
  static const _lastTouch = Duration(milliseconds: 500);

  /// The numbers of the notifications shown here: the desktop also tells of
  /// those of other programs.
  final _own = <int>{};

  /// The number of a notification that was touched. The window is shown then.
  Stream<int> get touched => _touched.stream;

  /// When the window was hidden, instead of closed.
  Stream<void> get hidden => _hidden.stream;

  /// Whether the last notification could not be shown, and nothing has changed
  /// since.
  ValueListenable<bool> get cannotNotify => _cannotNotify;

  /// The number of a notification that is gone. It may be of another one later.
  Stream<int> get forgotten => _forgotten.stream;

  /// When a monitor comes or goes.
  Stream<void> get monitorsChanged => _monitorsChanged.stream;

  /// What tells each monitor apart while it is there, in the order of their
  /// numbers. Null when they are not known.
  Future<List<int>?> monitorIds() async =>
      (await _ask<List<Object?>>('monitorIds'))?.cast<int>();

  /// Shows a notification and returns its number, or null when the desktop has
  /// no service for them. One that [stays] waits for the person.
  Future<int?> notify({
    required String title,
    required String text,
    required String openLabel,
    bool stays = false,
    bool silent = false,
  }) async {
    final number = await _ask<int>('notify', {
      'title': title,
      // Only the text can have markup, and none of it is ours.
      'text': const HtmlEscape(HtmlEscapeMode.element).convert(text),
      'openLabel': openLabel,
      'stays': stays,
      'silent': silent,
    });
    if (number != null) _own.add(number);
    _cannotNotify.value = number == null;
    return number;
  }

  Future<void> closeNotification(int number) async {
    _own.remove(number);
    await _ask<void>('closeNotification', number);
  }

  /// Whether closing the window only hides it, instead of ending the app.
  Future<void> hideOnClose(bool hides) => _ask('hideOnClose', hides);

  @override
  Future<void> askOnClose(bool asks) => _ask('askOnClose', asks);

  @override
  Stream<void> get closeAsked => _closeAsked.stream;

  @override
  Future<void> hideWindow() => _ask('hideWindow');

  @override
  Future<void> showWindow() => _ask('showWindow');

  /// Ends the app, whatever closing the window does.
  Future<void> quit() =>
      ServicesBinding.instance.exitApplication(AppExitType.required);

  /// Null when it cannot be done: nothing here is worth stopping an alert.
  Future<T?> _ask<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> _fromSystem(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      case ('touched', final int number) when _own.contains(number):
        unawaited(showWindow());
        _touched.add(number);
      case ('closed', final int number) when _own.contains(number):
        Timer(_lastTouch, () => _forget(number));
      case ('serviceGone', _):
        // The next one counts from the start.
        _own.toList().forEach(_forget);
      case ('serviceHere', _):
        _cannotNotify.value = false;
      case ('monitorsChanged', _):
        _monitorsChanged.add(null);
      case ('hidden', _):
        _hidden.add(null);
      case ('closeAsked', _):
        _closeAsked.add(null);
    }
  }

  void _forget(int number) {
    if (_own.remove(number)) _forgotten.add(number);
  }
}
