import 'package:alert/missing_permissions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester, List<String> missing) async {
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MissingPermissions(missing: missing, onOpen: opened.add),
        ),
      ),
    );
    return opened;
  }

  testWidgets('names each missing permission and opens its setting', (
    tester,
  ) async {
    final opened = await pump(tester, ['overlay', 'battery']);
    expect(find.text('Missing: show on top of other apps'), findsOneWidget);
    expect(find.text('Missing: unrestricted battery'), findsOneWidget);
    await tester.tap(find.text('Fix').first);
    expect(opened, ['overlay']);
  });

  testWidgets('says when nothing is missing', (tester) async {
    await pump(tester, []);
    expect(find.text('All permissions granted'), findsOneWidget);
    expect(find.text('Fix'), findsNothing);
  });
}
