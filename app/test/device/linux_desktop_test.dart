import 'package:el_patron/device/linux_desktop.dart';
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
    expect(await desktop.monitorCount(), isNull);
    await desktop.closeNotification(1);
    messenger.setMockMethodCallHandler(_channel, null);
    expect(await notify('Legs'), isNull);
    await desktop.hideOnClose(true);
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

  test('asks for the number of monitors and whether closing hides', () async {
    answer = (_) => 2;
    expect(await desktop.monitorCount(), 2);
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
