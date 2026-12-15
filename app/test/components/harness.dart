import 'package:el_patron/components/frequency_picker.dart';
import 'package:el_patron/theme.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Plays the parent that owns the value: keeps the last one reported.
class Host<T> extends StatefulWidget {
  const Host({super.key, required this.initial, required this.builder});

  final T initial;
  final Widget Function(T value, ValueChanged<T> onChanged) builder;

  @override
  State<Host<T>> createState() => HostState<T>();
}

class HostState<T> extends State<Host<T>> {
  late T value = widget.initial;
  final reported = <T>[];

  /// Replaces the value from outside the component.
  void replace(T next) => setState(() => value = next);

  @override
  Widget build(BuildContext context) => widget.builder(value, (next) {
    reported.add(next);
    setState(() => value = next);
  });
}

/// Pumps a component in a scrolling page with the app theme.
Future<HostState<T>> pumpHost<T>(
  WidgetTester tester, {
  required T initial,
  required Widget Function(T value, ValueChanged<T> onChanged) builder,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ShadApp(
      theme: patronTheme(Brightness.light),
      home: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Host<T>(initial: initial, builder: builder),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<HostState<T>>(find.byType(Host<T>));
}

/// The text field a screen reader announces as [name].
Finder field(String name) => find.descendant(
  of: find.bySemanticsLabel(name),
  matching: find.byType(EditableText),
);

String textIn(WidgetTester tester, String name) =>
    tester.widget<EditableText>(field(name)).controller.text;

/// Types [text] into the field called [name], replacing what it holds.
Future<void> type(WidgetTester tester, String name, String text) async {
  await tester.ensureVisible(field(name));
  await tester.enterText(field(name), text);
  await tester.pumpAndSettle();
}

/// Moves the focus away from every field.
Future<void> leaveField(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

/// Scrolls to [finder] and taps it. Fails when something covers it.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens the frequency select and picks the option called [name].
Future<void> chooseFrequency(WidgetTester tester, String name) async {
  await tapOn(tester, find.byType(ShadSelect<FrequencyType>));
  await tapOn(
    tester,
    find.descendant(
      of: find.byType(ShadOption<FrequencyType>),
      matching: find.text(name),
    ),
  );
}
