import 'package:el_patron/components/single_write.dart';
import 'package:el_patron/data/refusals.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'harness.dart';

const phone = Size(390, 844);
const narrow = Size(320, 568);
const title = 'The task was not saved';

/// Writes when its button is tapped, and fails with [failure].
class Writer extends StatefulWidget {
  const Writer(this.failure, {super.key});

  final Exception failure;

  @override
  State<Writer> createState() => _WriterState();
}

class _WriterState extends State<Writer> with SingleWrite {
  @override
  Widget build(BuildContext context) => Center(
    child: ShadButton(
      onPressed: () => write<void>(title, () => throw widget.failure),
      child: const Text('Write'),
    ),
  );
}

void main() {
  final toast = find.byType(ShadToast);
  final scrolling = find.descendant(
    of: toast,
    matching: find.byType(Scrollable),
  );

  /// Shows what a write that fails with [failure] says.
  Future<void> fail(
    WidgetTester tester,
    Exception failure, {
    String language = 'en',
    Size size = phone,
    double textScale = 1,
    FakeViewPadding padding = FakeViewPadding.zero,
  }) async {
    setView(tester, size: size, textScale: textScale);
    tester.view.padding = padding;
    await tester.pumpWidget(
      testApp(
        locale: Locale(language),
        home: Scaffold(body: Writer(failure)),
      ),
    );
    await tapOn(tester, find.text('Write'));
  }

  /// Lets the toast close by itself.
  Future<void> close(WidgetTester tester) =>
      tester.pumpAndSettle(const Duration(seconds: 10));

  for (final (what, failure, english, spanish) in [
    (
      'an unknown failure',
      Exception('disk full'),
      'Nothing is lost. Try again.',
      'No se perdió nada. Inténtalo de nuevo.',
    ),
    (
      'a deleted routine',
      const RoutineGone(),
      'This routine no longer exists.',
      'Esta rutina ya no existe.',
    ),
    (
      'a block in use',
      const BlockInUse('Trabajo', ['Semana', 'Vacaciones', 'Inglés']),
      'Trabajo has tasks inside in Semana, Vacaciones and Inglés. Its usual '
          'schedule must stay a time block until they are taken out.',
      'Trabajo tiene tareas dentro en Semana, Vacaciones e Inglés. Su horario '
          'habitual debe seguir siendo un bloque de tiempo hasta que las '
          'saques.',
    ),
  ]) {
    for (final (language, text) in [('en', english), ('es', spanish)]) {
      for (final (size, textScale) in [(phone, 1.0), (narrow, 2.0)]) {
        testWidgets('$what can be read whole in $language, at ${size.width} px '
            'and $textScale text', (tester) async {
          // An overflow fails the test by itself.
          await fail(
            tester,
            failure,
            language: language,
            size: size,
            textScale: textScale,
            padding: const FakeViewPadding(top: 24, bottom: 48),
          );
          final box = tester.getRect(toast);
          expect(box.top, greaterThanOrEqualTo(24));
          expect(box.bottom, lessThanOrEqualTo(size.height - 48));
          expect(
            tester.getRect(find.text(title)).top,
            greaterThanOrEqualTo(box.top),
          );

          await tester.drag(toast, const Offset(0, -2000));
          await tester.pumpAndSettle();
          expect(
            tester.getRect(find.text(text)).bottom,
            lessThanOrEqualTo(box.bottom),
          );

          final closeButton = find.descendant(
            of: toast,
            matching: find.byType(ShadIconButton),
          );
          expect(closeButton.hitTestable(), findsOneWidget);
          await tester.tap(closeButton);
          await tester.pumpAndSettle();
          expect(toast, findsNothing);
        });
      }
    }
  }

  testWidgets('a short message does not scroll', (tester) async {
    await fail(tester, const RoutineGone());
    final position = tester.state<ScrollableState>(scrolling).position;
    expect(position.maxScrollExtent, 0);
    await close(tester);
  });

  testWidgets('a long message leaves room for a keyboard', (tester) async {
    await fail(
      tester,
      const BlockInUse('Trabajo', ['Semana', 'Inglés']),
      size: narrow,
      textScale: 2,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pump();
    expect(tester.getRect(toast).bottom, lessThanOrEqualTo(568 - 250));
    await close(tester);
  });
}
