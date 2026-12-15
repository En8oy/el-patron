import 'package:alert/alert_args.dart';
import 'package:alert/alert_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const message = "El Patrón doesn't ask twice.";

  Future<List<AlertAction>> pumpAlert(WidgetTester tester) async {
    final actions = <AlertAction>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AlertScreen(message: message, onAction: actions.add),
      ),
    );
    return actions;
  }

  testWidgets('shows the message and YES, PATRÓN', (tester) async {
    await pumpAlert(tester);
    expect(find.text(message), findsOneWidget);
    expect(find.text('YES, PATRÓN'), findsOneWidget);
  });

  testWidgets('YES, PATRÓN → start', (tester) async {
    final actions = await pumpAlert(tester);
    await tester.tap(find.text('YES, PATRÓN'));
    expect(actions, [AlertAction.start]);
  });

  testWidgets('Skip this task → skip', (tester) async {
    final actions = await pumpAlert(tester);
    await tester.tap(find.text('Skip this task'));
    expect(actions, [AlertAction.skip]);
  });

  testWidgets('after 60 seconds → timeout', (tester) async {
    final actions = await pumpAlert(tester);
    await tester.pump(const Duration(seconds: 59));
    expect(actions, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(actions, [AlertAction.timeout]);
  });
}
