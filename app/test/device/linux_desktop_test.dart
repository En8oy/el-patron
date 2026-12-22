import 'dart:async';

import 'package:el_patron/device/linux_desktop.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('dev.elpatron.app/linux');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late Object? Function(MethodCall call) answer;
  late LinuxDesktop desktop;

  setUp(() {
    calls = [];
    answer = (_) => null;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return answer(call);
    });
    desktop = LinuxDesktop();
  });
  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  /// Plays the system, which calls [method].
  Future<void> call(String method, [Object? arguments]) async {
    await messenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
    await pumpEventQueue();
  }

  Future<int?> notify(String text) =>
      desktop.notify(title: '<b> & co', text: text, openLabel: 'Open');

  test('escapes the text of a notification, and not its title', () async {
    answer = (_) => 4;
    expect(await notify('<b>Legs</b> & "arms"\nñ'), 4);
    expect(calls.single.method, 'notify');
    expect(calls.single.arguments, {
      'title': '<b> & co',
      'text': '&lt;b&gt;Legs&lt;/b&gt; &amp; "arms"\nñ',
      'openLabel': 'Open',
      'stays': false,
      'silent': false,
    });
  });

  test('ends quietly when the system cannot, or has no such thing', () async {
    answer = (_) => throw PlatformException(code: 'notifications');
    expect(await notify('Legs'), isNull);
    expect(await desktop.monitorIds(), isNull);
    await desktop.closeNotification(1);
    messenger.setMockMethodCallHandler(_channel, null);
    expect(await notify('Legs'), isNull);
    await desktop.hideOnClose(true);
  });

  test('knows that the last notification could not be shown', () async {
    final heard = <bool>[];
    desktop.cannotNotify.addListener(
      () => heard.add(desktop.cannotNotify.value),
    );
    answer = (_) => 4;
    await notify('Legs');
    // Without a service yet, the first notification can start one.
    await call('serviceGone');
    expect(heard, isEmpty);
    answer = (_) => throw PlatformException(code: 'notifications');
    await notify('Legs');
    await notify('Legs');
    expect(heard, [true]);
    answer = (_) => 5;
    await notify('Legs');
    expect(heard, [true, false]);
  });

  test('a service that starts can show the next ones', () async {
    answer = (_) => throw PlatformException(code: 'notifications');
    await notify('Legs');
    expect(desktop.cannotNotify.value, isTrue);
    await call('serviceHere');
    expect(desktop.cannotNotify.value, isFalse);
  });

  test('tells when closing the window was held back, and hides it', () async {
    var closings = 0;
    desktop.closeAsked.listen((_) => closings++);
    await desktop.askOnClose(true);
    expect(calls.last.method, 'askOnClose');
    expect(calls.last.arguments, true);
    await call('closeAsked');
    expect(closings, 1);
    await desktop.hideWindow();
    expect(calls.last.method, 'hideWindow');
  });

  test('a touched notification of this app shows the window', () async {
    final touched = <int>[];
    desktop.touched.listen(touched.add);
    answer = (call) => call.method == 'notify' ? 4 : null;
    await notify('Legs');
    calls.clear();

    // Of another program.
    await call('touched', 5);
    expect(touched, isEmpty);
    expect(calls, isEmpty);

    await call('touched', 4);
    expect(touched, [4]);
    expect(calls.single.method, 'showWindow');
  });

  test('a closed notification is not of this app any more', () async {
    final touched = <int>[];
    desktop.touched.listen(touched.add);
    answer = (call) => call.method == 'notify' ? 4 : null;
    await notify('Legs');
    await desktop.closeNotification(4);
    expect(calls.last.arguments, 4);
    await call('touched', 4);
    expect(touched, isEmpty);
  });

  test('tells when closing the window hid it', () async {
    var hidden = 0;
    desktop.hidden.listen((_) => hidden++);
    await call('hidden');
    expect(hidden, 1);
  });

  /// Runs [body] with a notification, 4, and what was touched and forgotten.
  void withNotice(
    void Function(FakeAsync time, List<int> touched, List<int> forgotten) body,
  ) => fakeAsync((time) {
    desktop = LinuxDesktop();
    final touched = <int>[], forgotten = <int>[];
    desktop.touched.listen(touched.add);
    desktop.forgotten.listen(forgotten.add);
    answer = (call) => call.method == 'notify' ? 4 : null;
    unawaited(notify('Legs'));
    time.flushMicrotasks();
    body(time, touched, forgotten);
  });

  void tell(FakeAsync time, String method, [Object? arguments]) {
    unawaited(call(method, arguments));
    time.elapse(const Duration(milliseconds: 1));
  }

  for (final order in [
    ['touched', 'closed'],
    ['closed', 'touched'],
  ]) {
    test('forgets a notification after ${order.join(' and ')}', () {
      withNotice((time, touched, forgotten) {
        for (final method in order) {
          tell(time, method, 4);
        }
        expect(touched, [4]);
        time.elapse(const Duration(seconds: 1));
        expect(forgotten, [4]);
        // Another program has the number now.
        tell(time, 'touched', 4);
        tell(time, 'closed', 4);
        time.elapse(const Duration(seconds: 1));
        expect(touched, [4]);
        expect(forgotten, [4]);
      });
    });
  }

  test('forgets all when the service of notifications ends', () {
    withNotice((time, touched, forgotten) {
      tell(time, 'serviceGone');
      expect(forgotten, [4]);
      tell(time, 'touched', 4);
      expect(touched, isEmpty);
    });
  });

  test('tells when the monitors change', () async {
    var changes = 0;
    desktop.monitorsChanged.listen((_) => changes++);
    await call('monitorsChanged');
    expect(changes, 1);
  });

  test('asks for the monitors and whether closing hides', () async {
    answer = (_) => [3, 5];
    expect(await desktop.monitorIds(), [3, 5]);
    answer = (_) => null;
    await desktop.hideOnClose(true);
    expect(calls.last.method, 'hideOnClose');
    expect(calls.last.arguments, true);
  });

  test('quitting asks the system to end the app', () async {
    // What the tests answer to that.
    await expectLater(
      desktop.quit(),
      throwsA(
        isA<FlutterError>().having(
          (error) => error.message,
          'message',
          contains('application exit request'),
        ),
      ),
    );
  });
}
