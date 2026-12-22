import 'dart:async';

import 'package:el_patron/alerts/alert_content.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// An alert as AlertChannel.kt gets it.
class SentAlert {
  SentAlert(this.sent);

  final Map<Object?, Object?> sent;

  String get id => sent['id']! as String;

  /// The local date and time come as if they were of UTC.
  DateTime get at {
    final local = DateTime.fromMillisecondsSinceEpoch(
      sent['localMs']! as int,
      isUtc: true,
    );
    return DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    );
  }

  bool get second => sent['second']! as bool;
  bool get covers => sent['covers']! as bool;
  String? get task => sent['task'] as String?;
  String? get supervises => sent['supervises'] as String?;
  List<String> get later => (sent['later']! as List).cast<String>();
  late final AlertContent content = AlertContent.fromJson(
    sent['content']! as String,
  );
}

/// The Android side of the alerts. It keeps what it is sent.
class FakeAndroid {
  FakeAndroid(TestWidgetsFlutterBinding binding)
    : _messenger = binding.defaultBinaryMessenger {
    _messenger.setMockMethodCallHandler(_channel, _answer);
  }

  static const _channel = MethodChannel('dev.elpatron.app/alerts');

  final TestDefaultBinaryMessenger _messenger;

  final calls = <MethodCall>[];
  final lists = <List<SentAlert>>[];
  int cleared = 0;
  String? alarmChannel;

  /// The last message of each task.
  final last = <String, String>{};

  /// The same as it comes from Android, for those that are wrong.
  final lastContents = <String, String>{};

  /// What the person touched and the app did not take yet.
  String? opened;

  List<String> missing = [];

  /// Whether every call fails.
  bool failing = false;

  /// Whether an alert is on the screen.
  bool showing = false;

  /// While it is not null, asking for the last messages waits for it.
  Completer<void>? holding;

  Future<Object?> _answer(MethodCall call) async {
    calls.add(call);
    if (failing) throw PlatformException(code: 'store');
    final arguments = call.arguments;
    if (arguments case {'channels': {'alarm': final String name}}) {
      alarmChannel = name;
    }
    switch (call.method) {
      case 'replaceAll':
        final alerts = (arguments as Map)['alerts'] as List;
        lists.add([for (final alert in alerts) SentAlert(alert as Map)]);
      case 'clearAll':
        cleared++;
      case 'lastContents':
        await holding?.future;
        return {
          for (final MapEntry(:key, :value) in last.entries)
            key: _saying(value),
          ...lastContents,
        };
      case 'tryIn' when showing:
        throw PlatformException(code: 'showing');
      case 'missing':
        return missing;
      case 'takeOpened':
        final taken = opened;
        opened = null;
        return taken;
    }
    return null;
  }

  static String _saying(String message) =>
      '{"id":"i","at":0,"title":"t","aim":null,"message":"$message",'
      '"canSnooze":true,"language":"en","style":"comic","main":null,'
      '"accent":null,"brightness":"light"}';

  /// Plays the person answering an alert with [entry], or touching a
  /// notification when it is empty.
  void open(String entry) {
    opened = entry;
    unawaited(
      _messenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(const MethodCall('opened')),
        (_) {},
      ),
    );
  }

  void close() => _messenger.setMockMethodCallHandler(_channel, null);
}
