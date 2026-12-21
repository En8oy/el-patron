import 'package:el_patron/account/auth_api.dart';
import 'package:el_patron/components/single_write.dart';
import 'package:el_patron/data/refusals.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'harness.dart';

const phone = Size(390, 844);
const narrow = Size(320, 568);
const title = 'The task was not saved';
const blockInUse = BlockInUse('Trabajo', ['Semana', 'Vacaciones', 'Inglés']);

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

  final closeButton = find.descendant(
    of: toast,
    matching: find.byType(ShadIconButton),
  );
  Future<void> close(WidgetTester tester) => tapOn(tester, closeButton);

  /// Lets [seconds] pass, and what moves after that stop.
  Future<void> wait(WidgetTester tester, double seconds) async {
    await tester.pump(Duration(milliseconds: (seconds * 1000).round()));
    await tester.pumpAndSettle();
  }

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
      'a deleted task',
      const TaskGone(),
      'This task is gone. It was deleted, or taken out of the routine.',
      'Esta tarea ya no está. Se borró o se sacó de la rutina.',
    ),
    (
      'a server that cannot be reached',
      const AuthRefused(AuthProblem.offline),
      'The server cannot be reached. Check your internet and try again.',
      'No hay conexión con el servidor. Revisa tu internet e inténtalo de '
          'nuevo.',
    ),
    (
      'a block in use',
      blockInUse,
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

          await close(tester);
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

  for (final (language, name) in [('en', 'Close'), ('es', 'Cerrar')]) {
    testWidgets('it can be closed without a mouse in $language', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await fail(tester, const RoutineGone(), language: language);
      final hiders = find.ancestor(
        of: closeButton,
        matching: find.byType(Visibility),
      );
      expect(tester.widgetList<Visibility>(hiders).map((v) => v.visible), [
        for (final _ in hiders.evaluate()) true,
      ]);
      expect(tester.getSize(closeButton), const Size(44, 44));
      expect(find.bySemanticsLabel(name), findsOneWidget);
      await expectReachableControls(tester);
      await tester.tap(find.bySemanticsLabel(name));
      await tester.pumpAndSettle();
      expect(toast, findsNothing);
      semantics.dispose();
    });

    testWidgets('it stays long enough to be read in $language', (tester) async {
      await fail(tester, Exception('disk full'), language: language);
      await wait(tester, 4);
      expect(toast, findsOneWidget);
      await wait(tester, 1);
      expect(toast, findsNothing);

      await fail(tester, blockInUse, language: language);
      await wait(tester, 20);
      expect(toast, findsOneWidget);
      await wait(tester, 10);
      expect(toast, findsNothing);
    });
  }

  testWidgets('it stays while it is touched, anywhere', (tester) async {
    await fail(tester, const RoutineGone());
    final touch = await tester.startGesture(
      tester.getRect(toast).bottomRight - const Offset(8, 8),
    );
    await wait(tester, 30);
    expect(toast, findsOneWidget);
    await touch.up();
    await wait(tester, 4);
    expect(toast, findsOneWidget);
    await wait(tester, 1);
    expect(toast, findsNothing);
  });

  testWidgets('it stays while its close button is held', (tester) async {
    await fail(tester, const RoutineGone());
    final touch = await tester.startGesture(tester.getCenter(closeButton));
    await wait(tester, 30);
    expect(toast, findsOneWidget);
    await touch.up();
    await tester.pumpAndSettle();
    expect(toast, findsNothing);
  });

  testWidgets('it stays while it is scrolled with a wheel', (tester) async {
    await fail(tester, blockInUse, size: narrow, textScale: 2);
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(tester.getCenter(toast));
    for (var i = 0; i < 5; i++) {
      await wait(tester, 15);
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 20)));
    }
    await wait(tester, 15);
    expect(toast, findsOneWidget);
    await wait(tester, 15);
    expect(toast, findsNothing);
  });

  testWidgets('a second failure has its own time', (tester) async {
    await fail(tester, const RoutineGone());
    await wait(tester, 3);
    await tapOn(tester, find.text('Write'));
    await wait(tester, 4);
    expect(toast, findsOneWidget);
    await wait(tester, 1);
    expect(toast, findsNothing);
  });

  testWidgets('a touch that outlives it does not close the next one', (
    tester,
  ) async {
    await fail(tester, const RoutineGone());
    final touch = await tester.startGesture(
      tester.getRect(toast).bottomRight - const Offset(8, 8),
    );
    await tester.tap(closeButton, pointer: 5);
    await tester.pumpAndSettle();
    expect(toast, findsNothing);
    await touch.up();
    await wait(tester, 3);
    await tapOn(tester, find.text('Write'));
    await wait(tester, 4);
    expect(toast, findsOneWidget);
    await close(tester);
  });
}
