import 'package:el_patron/components/duration_field.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const minutes = 'Total time, minutes';
const seconds = 'Total time, seconds';

Future<HostState<int?>> pump(WidgetTester tester, int? initial) =>
    pumpHost<int?>(
      tester,
      initial: initial,
      builder: (value, onChanged) => DurationField(
        label: 'Total time',
        value: value,
        onChanged: onChanged,
      ),
    );

void main() {
  for (final (value, shownMinutes, shownSeconds) in [
    (null, '', ''),
    (90, '1', '30'),
    (15, '0', '15'),
    (360, '6', '0'),
    (0, '0', '0'),
  ]) {
    testWidgets('shows $value as "$shownMinutes" and "$shownSeconds"', (
      tester,
    ) async {
      final host = await pump(tester, value);
      expect(textIn(tester, minutes), shownMinutes);
      expect(textIn(tester, seconds), shownSeconds);
      expect(host.reported, isEmpty);
    });
  }

  testWidgets('reports the seconds of both numbers as they are typed', (
    tester,
  ) async {
    final host = await pump(tester, null);
    await type(tester, minutes, '2');
    await type(tester, seconds, '15');
    expect(host.reported, [120, 135]);
  });

  testWidgets('one number is enough', (tester) async {
    final host = await pump(tester, null);
    await type(tester, seconds, '45');
    expect(host.value, 45);
    expect(textIn(tester, minutes), '');
  });

  testWidgets('both empty report no time', (tester) async {
    final host = await pump(tester, 90);
    await type(tester, minutes, '');
    expect(host.value, 30);
    await type(tester, seconds, '');
    expect(host.value, isNull);
    await leaveField(tester);
    expect(textIn(tester, minutes), '');
    expect(textIn(tester, seconds), '');
  });

  testWidgets('a zero is a time, which the parent may refuse', (tester) async {
    final host = await pump(tester, null);
    await type(tester, seconds, '0');
    expect(host.reported, [0]);
  });

  testWidgets('what is typed stays as it is, also over a minute', (
    tester,
  ) async {
    final host = await pump(tester, null);
    await type(tester, seconds, '75');
    await leaveField(tester);
    expect(host.value, 75);
    expect(textIn(tester, seconds), '75');
  });

  testWidgets('shows a value that comes from outside', (tester) async {
    final host = await pump(tester, 90);
    host.replace(200);
    await tester.pumpAndSettle();
    expect(textIn(tester, minutes), '3');
    expect(textIn(tester, seconds), '20');
  });
}
