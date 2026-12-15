import 'package:alert/alert_args.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final m in ['Get up 💪', 'say "now"', '--alert', 'señor', '']) {
    test('keeps "$m"', () {
      final a = AlertArgs.parse(AlertArgs(monitor: 1, message: m).toArgs())!;
      expect((a.monitor, a.message), (1, m));
    });
  }

  test('uses the format native code reads', () {
    final args = const AlertArgs(monitor: 0, message: 'go').toArgs();
    expect(args, ['--alert', '--monitor=0', '--message-b64=Z28=']);
  });

  test('control mode without --alert', () {
    expect(AlertArgs.parse([]), isNull);
  });

  test('recognizes action codes', () {
    expect(AlertAction.fromCode(10), AlertAction.start);
    expect(AlertAction.fromCode(11), AlertAction.skip);
    expect(AlertAction.fromCode(12), AlertAction.timeout);
  });

  test('unknown code', () => expect(AlertAction.fromCode(0), isNull));
}
