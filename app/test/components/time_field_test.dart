import 'package:el_patron/components/time_field.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

Future<HostState<ClockTime?>> pump(WidgetTester tester, ClockTime? initial) =>
    pumpHost<ClockTime?>(
      tester,
      initial: initial,
      builder: (value, onChanged) =>
          TimeField(label: 'From', value: value, onChanged: onChanged),
    );

void main() {
  testWidgets('opens empty and filled in', (tester) async {
    var host = await pump(tester, null);
    expect(find.text('From'), findsOneWidget);
    expect(textIn(tester, 'From, hour'), '');
    expect(textIn(tester, 'From, minute'), '');
    expect(host.reported, isEmpty);

    await tester.pumpWidget(const SizedBox());
    host = await pump(tester, const ClockTime(8, 5));
    expect(textIn(tester, 'From, hour'), '08');
    expect(textIn(tester, 'From, minute'), '05');
    expect(host.reported, isEmpty);
  });

  testWidgets('reports a time once both parts are typed', (tester) async {
    final host = await pump(tester, null);
    await type(tester, 'From, hour', '14');
    expect(host.reported, isEmpty);
    await type(tester, 'From, minute', '30');
    expect(host.reported, [const ClockTime(14, 30)]);
  });

  testWidgets('changing one part keeps the other', (tester) async {
    final host = await pump(tester, const ClockTime(8, 45));
    await type(tester, 'From, hour', '17');
    expect(host.value, const ClockTime(17, 45));
    await type(tester, 'From, minute', '00');
    expect(host.value, const ClockTime(17, 0));
  });

  testWidgets('a full hour moves on to the minutes', (tester) async {
    await pump(tester, const ClockTime(8, 0));
    await type(tester, 'From, hour', '1');
    expect(
      tester.widget<EditableText>(field('From, hour')).focusNode.hasFocus,
      isTrue,
    );
    await type(tester, 'From, hour', '14');
    expect(
      tester.widget<EditableText>(field('From, minute')).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('never reports an impossible time', (tester) async {
    final host = await pump(tester, const ClockTime(8, 0));
    for (final typed in ['25', '99', '083', '1234', '', 'x']) {
      await type(tester, 'From, hour', typed);
      await type(tester, 'From, minute', typed);
      await leaveField(tester);
      final shown =
          '${textIn(tester, 'From, hour')}:${textIn(tester, 'From, minute')}';
      expect(shown, '${host.value}', reason: 'typed "$typed"');
    }
  });

  testWidgets('a cleared part shows the kept time after leaving', (
    tester,
  ) async {
    final host = await pump(tester, const ClockTime(8, 0));
    await type(tester, 'From, hour', '');
    expect(host.reported, isEmpty);
    expect(textIn(tester, 'From, hour'), '');
    await leaveField(tester);
    expect(textIn(tester, 'From, hour'), '08');
  });

  testWidgets('follows a value changed from outside', (tester) async {
    final host = await pump(tester, const ClockTime(8, 0));
    host.replace(const ClockTime(21, 15));
    await tester.pumpAndSettle();
    expect(textIn(tester, 'From, hour'), '21');
    expect(textIn(tester, 'From, minute'), '15');
    host.replace(null);
    await tester.pumpAndSettle();
    expect(textIn(tester, 'From, hour'), '');
    expect(host.reported, isEmpty);
  });
}
