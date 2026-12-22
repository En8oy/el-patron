import 'dart:async';
import 'dart:convert';

import 'package:el_patron/alerts/alert_app.dart';
import 'package:el_patron/alerts/alert_content.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/screens/alert_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../components/harness.dart';

final _content = AlertContent(
  id: 'gym',
  at: DateTime(2026, 12, 22, 16, 30),
  title: 'Pierna',
  message: 'Primero la técnica.',
  canSnooze: true,
  language: AppLanguage.spanish,
  look: const Look(),
  brightness: Brightness.dark,
);

void main() {
  late StreamController<List<int>> input;
  late List<int> ended;
  setUp(() {
    input = StreamController();
    ended = [];
  });

  Future<void> run(WidgetTester tester, String sent) async {
    setView(tester, size: const Size(1200, 800));
    unawaited(runAlertProcess(input.stream, end: ended.add));
    input.add(utf8.encode('$sent\n'));
    await tester.pumpAndSettle();
  }

  for (final (key, code) in [
    (find.text('Sí, patrón'), 10),
    (find.text('En 5 minutos'), 11),
    (find.text('Saltar'), 12),
  ]) {
    testWidgets('shows the alert it is sent, and ends with $code', (
      tester,
    ) async {
      await run(tester, _content.toJson());
      expect(find.text('Pierna'), findsOneWidget);
      expect(ended, isEmpty);
      await tapOn(tester, key);
      expect(ended, [code]);
      await closeApp(tester);
    });
  }

  testWidgets('ends with 13 after 10 minutes', (tester) async {
    await run(tester, _content.toJson());
    await tester.pump(const Duration(minutes: 10));
    expect(ended, [13]);
    await closeApp(tester);
  });

  testWidgets('works with the keyboard', (tester) async {
    await run(tester, _content.toJson());
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(ended, [10]);
    await closeApp(tester);
  });

  testWidgets('ends with the app that sent it', (tester) async {
    await run(tester, _content.toJson());
    unawaited(input.close());
    await tester.pumpAndSettle();
    expect(ended, [1]);
    await closeApp(tester);
  });

  testWidgets('ends at once with something that is no alert', (tester) async {
    await run(tester, '{}');
    expect(ended, [1]);
    expect(find.byType(AlertScreen), findsNothing);
  });
}
