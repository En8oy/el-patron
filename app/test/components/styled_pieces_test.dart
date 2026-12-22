import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:el_patron/components/choice_picker.dart';
import 'package:el_patron/components/confirm_dialog.dart';
import 'package:el_patron/components/growing_button.dart';
import 'package:el_patron/components/note.dart';
import 'package:el_patron/components/problem_notice.dart';
import 'package:el_patron/components/screen_band.dart';
import 'package:el_patron/components/surface.dart';
import 'package:el_patron/components/tag.dart';
import 'package:el_patron/components/task_row.dart';
import 'package:el_patron/components/weekday_picker.dart';
import 'package:el_patron/data/database.dart' hide TaskRow;
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/look.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/home_screen.dart';
import 'package:el_patron/screens/library_screen.dart';
import 'package:el_patron/theme.dart';
import 'package:el_patron/theme/style_details.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../screens/signed_in_app.dart';
import 'harness.dart';

/// What the window shows, to read its pixels.
class Picture {
  Picture(this._bytes, this._width);

  final ByteData _bytes;
  final int _width;

  /// The color of the pixel that begins at [point].
  Color at(Offset point) {
    final i = (point.dy.floor() * _width + point.dx.floor()) * 4;
    return Color.fromARGB(
      _bytes.getUint8(i + 3),
      _bytes.getUint8(i),
      _bytes.getUint8(i + 1),
      _bytes.getUint8(i + 2),
    );
  }
}

void _repaint(RenderObject object) {
  object
    ..markNeedsPaint()
    ..visitChildren(_repaint);
}

Future<Picture> pictureOf(WidgetTester tester) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  // Tests draw every shadow without its blur otherwise.
  debugDisableShadows = false;
  view.visitChildren(_repaint);
  tester.binding.scheduleFrame();
  await tester.pump();
  debugDisableShadows = true;
  return (await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.size);
    final bytes = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    final picture = Picture(bytes!, image.width);
    image.dispose();
    return picture;
  }))!;
}

/// The same color, except for what rounding changes in a channel.
Matcher looksLike(Color color) => predicate<Color>(
  (other) =>
      ((color.r - other.r).abs() < .009) &&
      ((color.g - other.g).abs() < .009) &&
      ((color.b - other.b).abs() < .009),
  'looks like $color',
);

/// How the corner of a filled box is cut.
enum Corner { stepped, round, whole }

Corner cornerOf(Picture picture, Rect box, Color fill) {
  bool filled(double x, double y) =>
      looksLike(fill).matches(picture.at(box.topLeft + Offset(x, y)), {});
  expect(filled(box.width / 2, 0), isTrue, reason: 'it is filled');
  if (filled(0, 0)) return Corner.whole;
  // Out of the first step, and in the second one. An arc cuts neither like so.
  final steps =
      !filled(6, 2) &&
      filled(9, 1) &&
      !filled(2, 6) &&
      filled(5, 5) &&
      !filled(3, 7) &&
      filled(4, 4) &&
      filled(8, 0) &&
      !filled(7, 3);
  return steps ? Corner.stepped : Corner.round;
}

const cornerOfStyle = {
  PatronStyle.comic: Corner.round,
  PatronStyle.pixel: Corner.stepped,
  PatronStyle.neon: Corner.round,
  PatronStyle.elegant: Corner.round,
};

void main() {
  late ShadColorScheme colors;
  late StyleDetails details;

  /// Shows [child] alone on a page, [padding] away from its corner.
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Look look = const Look(),
    Brightness mode = Brightness.light,
    EdgeInsets padding = const EdgeInsets.all(40),
  }) async {
    setView(tester);
    tester.platformDispatcher.platformBrightnessTestValue = mode;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    colors = patronTheme(mode, look).colorScheme;
    details = detailsOf(look.style);
    await tester.pumpWidget(
      testApp(
        look: look,
        home: ColoredBox(
          color: colors.background,
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// A test in each style, light and dark.
  void inEveryLook(
    String name,
    Future<void> Function(WidgetTester tester, Look look, Brightness mode) body,
  ) {
    for (final style in PatronStyle.values) {
      for (final mode in Brightness.values) {
        testWidgets(
          '$name: ${style.name} in ${mode.name}',
          (tester) => body(tester, Look(style: style), mode),
        );
      }
    }
  }

  const pixel = Look(style: PatronStyle.pixel);
  const neon = Look(style: PatronStyle.neon);

  GrowingButton button({
    ShadButtonVariant variant = ShadButtonVariant.primary,
    VoidCallback? onPressed,
  }) => GrowingButton(
    label: 'Start',
    variant: variant,
    large: true,
    onPressed: onPressed,
  );

  void nothing() {}

  group('fills', () {
    inEveryLook('a card has the shape of the style', (
      tester,
      look,
      mode,
    ) async {
      await show(
        tester,
        const Surface(
          padding: EdgeInsets.all(10),
          child: SizedBox(width: 100, height: 60),
        ),
        look: look,
        mode: mode,
      );
      final box = tester.getRect(find.byType(Surface));
      expect(box.size, const Size(120, 80));
      expect(
        cornerOf(await pictureOf(tester), box, colors.card),
        cornerOfStyle[look.style],
      );
    });

    testWidgets('a card can have another color', (tester) async {
      const color = Color(0xFF123456);
      await show(
        tester,
        const Surface(color: color, child: SizedBox(width: 60, height: 60)),
      );
      final box = tester.getRect(find.byType(Surface));
      expect((await pictureOf(tester)).at(box.center), looksLike(color));
    });

    inEveryLook('a note is a card', (tester, look, mode) async {
      await show(tester, const Note('Good to know'), look: look, mode: mode);
      expect(
        cornerOf(
          await pictureOf(tester),
          tester.getRect(find.byType(Note)),
          colors.card,
        ),
        cornerOfStyle[look.style],
      );
    });

    for (final variant in [
      ShadButtonVariant.primary,
      ShadButtonVariant.destructive,
    ]) {
      inEveryLook('a filled button, ${variant.name}', (
        tester,
        look,
        mode,
      ) async {
        await show(
          tester,
          button(variant: variant, onPressed: nothing),
          look: look,
          mode: mode,
        );
        final box = tester.getRect(find.byType(ShadButton));
        final picture = await pictureOf(tester);
        final fill = variant == ShadButtonVariant.primary
            ? colors.primary
            : colors.destructive;
        expect(cornerOf(picture, box, fill), cornerOfStyle[look.style]);

        // The strip along the bottom, only in pixel.
        final x = box.center.dx;
        final strip = Color.alphaBlend(
          const Color.fromRGBO(0, 0, 0, .27),
          fill,
        );
        expect(picture.at(Offset(x, box.bottom - 7)), looksLike(fill));
        for (final up in [1, 6]) {
          expect(
            picture.at(Offset(x, box.bottom - up)),
            looksLike(look.style == PatronStyle.pixel ? strip : fill),
          );
        }
      });
    }

    inEveryLook('a selected choice', (tester, look, mode) async {
      await show(
        tester,
        ChoicePicker(
          label: 'Language',
          choices: const [Choice(1, 'English'), Choice(2, 'Spanish')],
          value: 1,
          onChanged: (_) {},
        ),
        look: look,
        mode: mode,
      );
      final picture = await pictureOf(tester);
      final toggles = find.byType(ShadToggle);
      expect(
        cornerOf(picture, tester.getRect(toggles.at(0)), colors.primary),
        cornerOfStyle[look.style],
      );
      expect(
        cornerOf(picture, tester.getRect(toggles.at(1)), colors.border),
        look.style == PatronStyle.pixel ? Corner.whole : Corner.round,
      );
    });

    inEveryLook('a selected day', (tester, look, mode) async {
      await show(
        tester,
        WeekdayPicker(value: const {1}, onChanged: (_) {}),
        look: look,
        mode: mode,
        // Leaves each day a whole number of pixels.
        padding: const EdgeInsets.all(5),
      );
      final picture = await pictureOf(tester);
      final toggles = find.byType(ShadToggle);
      expect(
        cornerOf(picture, tester.getRect(toggles.at(0)), colors.primary),
        cornerOfStyle[look.style],
      );
      expect(
        cornerOf(picture, tester.getRect(toggles.at(1)), colors.border),
        look.style == PatronStyle.pixel ? Corner.whole : Corner.round,
      );
    });

    inEveryLook('the open task of a list', (tester, look, mode) async {
      await show(
        tester,
        TaskRow(name: 'Gym', detail: '', selected: true, onPressed: nothing),
        look: look,
        mode: mode,
      );
      expect(
        cornerOf(
          await pictureOf(tester),
          tester.getRect(find.byType(ShadButton)),
          colors.card,
        ),
        cornerOfStyle[look.style],
      );
    });

    inEveryLook('what is selected keeps its colors under the pointer', (
      tester,
      look,
      mode,
    ) async {
      await show(
        tester,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 20,
          children: [
            ChoicePicker(
              label: 'How',
              choices: const [Choice(1, 'Simple', hint: 'Alone')],
              value: 1,
              onChanged: (_) {},
            ),
            WeekdayPicker(value: const {1}, onChanged: (_) {}),
          ],
        ),
        look: look,
        mode: mode,
        // Leaves each day a whole number of pixels.
        padding: const EdgeInsets.all(5),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      for (final (texts, i) in [
        (['Simple', 'Alone'], 0),
        (['Mo'], 1),
      ]) {
        final toggle = find.byType(ShadToggle).at(i);
        await mouse.moveTo(tester.getCenter(toggle));
        await tester.pumpAndSettle();
        final box = tester.getRect(toggle);
        final picture = await pictureOf(tester);
        // Inside the outline, which has the same color.
        expect(
          picture.at(box.topCenter + const Offset(0, 4)),
          looksLike(colors.primary),
          reason: texts.first,
        );
        expect(
          cornerOf(picture, box, colors.primary),
          cornerOfStyle[look.style],
        );
        for (final text in texts) {
          final drawn = tester.widget<RichText>(
            find.descendant(
              of: find.text(text),
              matching: find.byType(RichText),
            ),
          );
          expect(
            drawn.text.style!.color,
            colors.primaryForeground,
            reason: text,
          );
        }
      }
    });

    testWidgets('choosing keeps the size and the focus', (tester) async {
      var value = 1;
      await show(
        tester,
        StatefulBuilder(
          builder: (context, setState) => ChoicePicker(
            label: 'Language',
            choices: const [Choice(1, 'English'), Choice(2, 'Spanish')],
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
        look: pixel,
      );
      final second = find.byType(ShadToggle).at(1);
      final before = tester.getRect(second);
      final focus = Focus.of(tester.element(find.text('Spanish')))
        ..requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(value, 2);
      expect(tester.getRect(second), before);
      expect(focus.hasFocus, isTrue);
    });
  });

  group('a button on the band', () {
    const chosen = [
      Look(main: PatronColor.blue),
      Look(accent: PatronColor.green),
      Look(style: PatronStyle.pixel, main: PatronColor.yellow),
      Look(style: PatronStyle.neon, accent: PatronColor.gray),
      Look(
        style: PatronStyle.elegant,
        main: PatronColor.red,
        accent: PatronColor.blue,
      ),
    ];

    for (final look in [
      for (final style in PatronStyle.values) Look(style: style),
      ...chosen,
    ]) {
      for (final mode in Brightness.values) {
        final name =
            '${look.style.name} ${look.main?.name} ${look.accent?.name} '
            'in ${mode.name}';
        testWidgets('reads under the pointer and shows its focus: $name', (
          tester,
        ) async {
          await show(
            tester,
            ScreenBand(
              title: 'T',
              onBack: nothing,
              actions: [
                (label: 'Change', icon: LucideIcons.repeat, onPressed: nothing),
              ],
            ),
            look: look,
            mode: mode,
            padding: EdgeInsets.zero,
          );
          // Comic with its original colors keeps what it had.
          final asBefore = look == const Look();
          final fill = asBefore ? colors.accent : colors.bandForeground;
          final label = asBefore ? colors.bandForeground : colors.band;
          final ring = asBefore ? colors.ring : colors.bandForeground;
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);

          for (final text in ['Back', 'Change']) {
            final button = find.ancestor(
              of: find.text(text),
              matching: find.byType(ShadButton),
            );
            final box = tester.getRect(button);
            final focus = Focus.of(tester.element(find.text(text)));

            Future<void> expectDrawn({
              bool hovered = false,
              bool focused = false,
            }) async {
              await mouse.moveTo(hovered ? box.center : Offset.zero);
              focused ? focus.requestFocus() : focus.unfocus();
              await tester.pumpAndSettle();
              final state = '$text, hovered $hovered, focused $focused';
              final picture = await pictureOf(tester);
              // Inside the outline.
              expect(
                picture.at(box.topCenter + const Offset(0, 6)),
                looksLike(hovered ? fill : colors.band),
                reason: state,
              );
              final ink = hovered ? label : colors.bandForeground;
              final drawn = tester.widget<RichText>(
                find.descendant(
                  of: find.text(text),
                  matching: find.byType(RichText),
                ),
              );
              expect(drawn.text.style!.color, ink, reason: state);
              final icon = find.descendant(
                of: button,
                matching: find.byType(Icon),
              );
              expect(
                IconTheme.of(tester.element(icon)).color,
                ink,
                reason: state,
              );
              // 2 wide, with 2 free up to the button.
              final around = box.inflate(3);
              for (final point in [
                around.topCenter,
                around.bottomCenter,
                // Square in pixel, where only filled buttons are stepped: the
                // ring is whole. Round sides are too thin to read a pixel of.
                if (look.style == PatronStyle.pixel) ...[
                  around.centerLeft,
                  around.centerRight,
                  around.topLeft,
                ],
              ]) {
                expect(
                  picture.at(point),
                  looksLike(focused ? ring : colors.band),
                  reason: '$state at $point',
                );
              }
            }

            await expectDrawn();
            await expectDrawn(focused: true);
            await expectDrawn(hovered: true);
            await expectDrawn(hovered: true, focused: true);
            focus.unfocus();
          }
        });
      }
    }
  });

  group('outlines', () {
    inEveryLook('have the width and corners of the style', (
      tester,
      look,
      mode,
    ) async {
      await show(
        tester,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 20,
          children: [
            button(variant: ShadButtonVariant.outline, onPressed: nothing),
            const ProblemNotice('Fix it'),
            GrowingButton(
              label: 'Back',
              color: const Color(0xFF123456),
              onPressed: nothing,
            ),
          ],
        ),
        look: look,
        mode: mode,
      );
      final picture = await pictureOf(tester);
      final buttons = find.byType(ShadButton);
      for (final (finder, color) in [
        (buttons.at(0), colors.border),
        (find.byType(ProblemNotice), colors.destructive),
        (buttons.at(1), const Color(0xFF123456)),
      ]) {
        final box = tester.getRect(finder);
        Color down(double y) => picture.at(Offset(box.center.dx, box.top + y));
        expect(down(details.outline - 1), looksLike(color));
        expect(down(details.outline), looksLike(colors.background));
        final corner = picture.at(box.topLeft);
        expect(
          corner,
          look.style == PatronStyle.pixel
              ? looksLike(color)
              : isNot(looksLike(color)),
        );
      }
    });

    for (final style in PatronStyle.values) {
      testWidgets('of a dialog: ${style.name}', (tester) async {
        await show(tester, const SizedBox(), look: Look(style: style));
        confirm(
          tester.element(find.byType(SizedBox).first),
          title: 'Delete',
          message: 'For good',
          action: 'Delete',
          cancel: 'Keep',
        ).ignore();
        await tester.pumpAndSettle();
        final dialog = tester.widget<ShadDialog>(find.byType(ShadDialog));
        expect((dialog.border! as Border).top.width, details.outline);
        expect(dialog.radius, BorderRadius.circular(details.radius));
      });
    }
  });

  group('a filled button of pixel', () {
    testWidgets('is as opaque as the others when it is off', (tester) async {
      // Of the label and of what is behind it.
      double opacityOf(Finder finder) => tester
          .widgetList<Opacity>(
            find.ancestor(of: finder, matching: find.byType(Opacity)),
          )
          .fold(1, (all, widget) => all * widget.opacity);

      await show(tester, button());
      final others = opacityOf(find.text('Start'));
      int actions() =>
          tester.getSemantics(find.text('Start')).getSemanticsData().actions;
      final announced = actions();

      await show(tester, button(), look: pixel);
      expect(opacityOf(find.text('Start')), others);
      final box = tester.getRect(find.byType(ShadButton));
      expect(
        (await pictureOf(tester)).at(box.topCenter + const Offset(0, 2)),
        looksLike(
          Color.alphaBlend(
            colors.primary.withValues(alpha: others),
            colors.background,
          ),
        ),
      );
      expect(actions(), announced);
      await tester.tap(find.text('Start'));
      expect(tester.takeException(), isNull);
    });

    for (final variant in [
      ShadButtonVariant.primary,
      ShadButtonVariant.destructive,
    ]) {
      testWidgets('keeps a wrapped label off the strip, ${variant.name}', (
        tester,
      ) async {
        const label = 'Start the supervision of this task';
        Future<(Rect, Rect)> wrapped(Look look) async {
          await show(
            tester,
            SizedBox(
              width: 140,
              child: GrowingButton(
                label: label,
                variant: variant,
                fills: true,
                onPressed: nothing,
              ),
            ),
            look: look,
          );
          return (
            tester.getRect(find.byType(ShadButton)),
            tester.getRect(find.text(label)),
          );
        }

        final (button, text) = await wrapped(pixel);
        expect(text.height, greaterThan(44), reason: 'it wraps');
        expect(text.bottom, lessThan(button.bottom - details.buttonStrip));
        expect(text.top - button.top, button.bottom - text.bottom);

        // Without a strip, the label takes all the height, as it always has.
        final (plain, drawn) = await wrapped(const Look());
        expect(drawn.height, plain.height);
      });
    }

    testWidgets('reports a tap when it is on', (tester) async {
      var taps = 0;
      await show(tester, button(onPressed: () => taps++), look: pixel);
      await tester.tap(find.text('Start'));
      expect(taps, 1);
    });

    testWidgets('shows the whole focus ring outside its shape', (tester) async {
      await show(tester, button(onPressed: nothing), look: pixel);
      Focus.of(tester.element(find.text('Start'))).requestFocus();
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byType(ShadButton));
      final picture = await pictureOf(tester);
      // 2 wide, with 2 free up to the button.
      final ring = box.inflate(3);
      for (final point in [
        ring.topLeft,
        ring.topCenter,
        ring.topRight - const Offset(1, 0),
        ring.centerLeft,
        ring.centerRight - const Offset(1, 0),
        ring.bottomLeft - const Offset(0, 1),
        ring.bottomCenter - const Offset(0, 1),
        ring.bottomRight - const Offset(1, 1),
      ]) {
        expect(picture.at(point), looksLike(colors.ring), reason: '$point');
      }
      expect(
        picture.at(box.topCenter - const Offset(0, 1)),
        looksLike(colors.background),
      );
      expect(cornerOf(picture, box, colors.primary), Corner.stepped);
    });

    testWidgets('shows no square under the pointer', (tester) async {
      await show(
        tester,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 20,
          children: [
            button(onPressed: nothing),
            ChoicePicker(
              label: 'Language',
              choices: const [Choice(1, 'English')],
              value: 1,
              onChanged: (_) {},
            ),
          ],
        ),
        look: pixel,
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      for (final text in ['Start', 'English']) {
        await mouse.moveTo(tester.getCenter(find.text(text)));
        await tester.pumpAndSettle();
        final box = tester.getRect(
          find.ancestor(of: find.text(text), matching: find.byType(ShadButton)),
        );
        expect(
          cornerOf(await pictureOf(tester), box, colors.primary),
          Corner.stepped,
        );
        final ink = DefaultTextStyle.of(tester.element(find.text(text)));
        expect(ink.style.color, colors.primaryForeground);
      }
    });
  });

  inEveryLook('only a primary button of neon glows, in dark', (
    tester,
    look,
    mode,
  ) async {
    await show(
      tester,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 80,
        children: [
          for (final variant in [
            ShadButtonVariant.primary,
            ShadButtonVariant.destructive,
          ])
            button(variant: variant, onPressed: nothing),
        ],
      ),
      look: look,
      mode: mode,
    );
    final buttons = tester
        .widgetList<ShadButton>(find.byType(ShadButton))
        .toList();
    final glows = look.style == PatronStyle.neon && mode == Brightness.dark;
    expect(
      buttons.first.shadows,
      glows
          ? [
              BoxShadow(
                color: colors.primary.withValues(alpha: .4),
                blurRadius: 20,
              ),
            ]
          : isNull,
    );
    expect(buttons.last.shadows, isNull);
    final picture = await pictureOf(tester);
    final beside =
        tester.getRect(find.byType(ShadButton).first).centerRight +
        const Offset(4, 0);
    expect(
      picture.at(beside),
      glows
          ? isNot(looksLike(colors.background))
          : looksLike(colors.background),
    );
  });

  group('the band', () {
    /// The band above a page that takes taps right below it.
    Widget page({VoidCallback? onTap}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ScreenBand(title: 'Today'),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: const SizedBox(key: ValueKey('next'), height: 100),
        ),
      ],
    );

    Rect bandIn(WidgetTester tester) => tester.getRect(find.byType(ScreenBand));

    inEveryLook('has the edge of the style', (tester, look, mode) async {
      await show(
        tester,
        page(),
        look: look,
        mode: mode,
        padding: EdgeInsets.zero,
      );
      final band = bandIn(tester);
      final picture = await pictureOf(tester);
      Color at(double x, double down) =>
          picture.at(Offset(x, band.bottom.floorToDouble() + down));

      // It takes no room.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('next'))).dy,
        band.bottom,
      );
      expect(at(4, -4), looksLike(colors.band));
      switch (look.style) {
        case PatronStyle.comic:
          expect(at(4, -2), looksLike(colors.band));
          expect(at(4, 1), looksLike(colors.background));
        case PatronStyle.pixel:
          for (final (x, y, filled) in [
            (0.0, 1.0, true),
            (7.0, 6.0, true),
            (8.0, 1.0, false),
            (15.0, 6.0, false),
            (16.0, 1.0, true),
            (388.0, 6.0, true),
            (4.0, 9.0, false),
          ]) {
            expect(
              at(x, y),
              looksLike(filled ? colors.band : colors.background),
              reason: '$x, $y',
            );
          }
        case PatronStyle.neon when mode == Brightness.dark:
          expect(at(4, -2), looksLike(colors.bandForeground));
          expect(at(4, 1), isNot(looksLike(colors.background)));
          expect(at(4, 60), looksLike(colors.background));
        case PatronStyle.neon:
          expect(at(4, -2), looksLike(colors.band));
          expect(at(4, 1), looksLike(colors.background));
        case PatronStyle.elegant:
          final whole = band.bottom == band.bottom.floorToDouble();
          expect(whole, isTrue, reason: 'the line falls on whole pixels');
          expect(at(4, -1), looksLike(colors.bandLine));
          expect(at(4, -2), looksLike(colors.band));
          expect(at(4, 1), looksLike(colors.background));
      }
    });

    testWidgets('has a whole line when its edge is between two pixels', (
      tester,
    ) async {
      await show(
        tester,
        const SizedBox(
          height: 120.4,
          width: 390,
          child: ScreenBand(title: 'Today'),
        ),
        look: const Look(style: PatronStyle.elegant),
        padding: EdgeInsets.zero,
      );
      expect(bandIn(tester).bottom, closeTo(120.4, .01));
      final picture = await pictureOf(tester);
      expect(picture.at(const Offset(4, 119)), looksLike(colors.band));
      expect(picture.at(const Offset(4, 120)), looksLike(colors.bandLine));
      expect(picture.at(const Offset(4, 121)), looksLike(colors.background));
    });

    testWidgets('has 8 more of padding above and below in elegant', (
      tester,
    ) async {
      for (final (style, top, bottom) in [
        (PatronStyle.comic, 28.0, 22.0),
        (PatronStyle.pixel, 28.0, 22.0),
        (PatronStyle.neon, 28.0, 22.0),
        (PatronStyle.elegant, 36.0, 30.0),
      ]) {
        await show(
          tester,
          page(),
          look: Look(style: style),
          padding: EdgeInsets.zero,
        );
        final band = bandIn(tester);
        final title = tester.getRect(find.text('Today'));
        expect(title.top - band.top, top, reason: style.name);
        expect(band.bottom - title.bottom, bottom, reason: style.name);
      }
    });

    testWidgets('leaves the taps on its squares to what is below', (
      tester,
    ) async {
      var taps = 0;
      await show(
        tester,
        page(onTap: () => taps++),
        look: pixel,
        padding: EdgeInsets.zero,
      );
      await tester.tapAt(bandIn(tester).bottomLeft + const Offset(4, 4));
      expect(taps, 1);
    });

    testWidgets('keeps its squares over what scrolls under it', (tester) async {
      await show(
        tester,
        SizedBox(
          height: 400,
          child: BandAbove(
            band: const ScreenBand(title: 'Library'),
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (var i = 0; i < 20; i++)
                  const Surface(child: SizedBox(height: 100)),
              ],
            ),
          ),
        ),
        look: pixel,
        padding: EdgeInsets.zero,
      );
      await tester.drag(find.byType(ListView), const Offset(0, -150));
      await tester.pumpAndSettle();
      final below = Offset(20, bandIn(tester).bottom + 4);
      final picture = await pictureOf(tester);
      expect(picture.at(below), looksLike(colors.band));
      expect(picture.at(below + const Offset(8, 0)), looksLike(colors.card));
      expect(tester.getTopLeft(find.byType(ScreenBand)), Offset.zero);
      expect(
        tester.getTopLeft(find.byType(ListView)).dy,
        bandIn(tester).bottom,
      );
    });

    inEveryLook('has a glow on its title only in neon dark', (
      tester,
      look,
      mode,
    ) async {
      await show(
        tester,
        page(),
        look: look,
        mode: mode,
        padding: EdgeInsets.zero,
      );
      expect(
        tester.widget<Text>(find.text('Today')).style!.shadows,
        look == neon && mode == Brightness.dark
            ? [
                Shadow(
                  color: colors.bandForeground.withValues(alpha: .55),
                  blurRadius: 18,
                ),
              ]
            : isNull,
      );
    });

    testWidgets('gives the status bar icons that read on it', (tester) async {
      Future<Brightness?> iconsOver(PatronColor color) async {
        await show(
          tester,
          page(),
          look: Look(main: color),
          padding: EdgeInsets.zero,
        );
        return SystemChrome.latestStyle?.statusBarIconBrightness;
      }

      expect(await iconsOver(PatronColor.yellow), Brightness.dark);
      expect(await iconsOver(PatronColor.blue), Brightness.light);
      expect(await iconsOver(PatronColor.yellow), Brightness.dark);
    });
  });

  inEveryLook('a tag has the shape of the style', (tester, look, mode) async {
    await show(
      tester,
      const Tag('Next', icon: LucideIcons.sun),
      look: look,
      mode: mode,
    );
    final box = tester.getRect(find.byType(ShadBadge));
    final picture = await pictureOf(tester);
    // A pill has nothing at 4 below its corner, and a corner of 3 has.
    final (corner, side) = switch (look.style) {
      PatronStyle.comic || PatronStyle.neon => (false, false),
      PatronStyle.pixel => (true, true),
      PatronStyle.elegant => (false, true),
    };
    for (final (point, filled) in [
      (box.topLeft, corner),
      (box.topLeft + const Offset(0, 4), side),
    ]) {
      expect(
        picture.at(point),
        filled ? looksLike(colors.primary) : isNot(looksLike(colors.primary)),
        reason: '$point',
      );
    }
  });

  group('screens', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<void> open(
      WidgetTester tester,
      Widget screen, {
      required Look look,
      Brightness mode = Brightness.light,
      Size size = const Size(390, 844),
    }) async {
      setView(tester, size: size);
      tester.platformDispatcher.platformBrightnessTestValue = mode;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      colors = patronTheme(mode, look).colorScheme;
      details = detailsOf(look.style);
      await tester.pumpWidget(testApp(look: look, home: screen));
      await tester.pumpAndSettle();
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    }

    inEveryLook('the spot of the current section', (tester, look, mode) async {
      for (final size in const [Size(390, 844), Size(1200, 800)]) {
        await open(
          tester,
          HomeScreen(
            account: FakeAccount(),
            tasks: TaskRepository(db),
            routines: RoutineRepository(db),
            settings: SettingsRepository(db),
            now: () => DateTime(2026, 12, 22, 11),
            emailCodes: false,
          ),
          look: look,
          mode: mode,
          size: size,
        );
        final (spot, ink) = look.style == PatronStyle.comic
            ? (colors.band, colors.bandForeground)
            : (colors.primary, colors.primaryForeground);
        final icon = find.descendant(
          of: find.byKey(const ValueKey('go to today')),
          matching: find.byType(Icon),
        );
        expect(tester.widget<Icon>(icon).color, ink);
        final box = tester.getRect(
          find.ancestor(of: icon, matching: find.byType(DecoratedBox)).first,
        );
        final picture = await pictureOf(tester);
        expect(picture.at(box.topCenter + const Offset(0, 1)), looksLike(spot));
        // Only a square corner is filled.
        final corner = Offset(box.left.ceilToDouble(), box.top.ceilToDouble());
        expect(
          picture.at(corner),
          look.style == PatronStyle.pixel
              ? looksLike(spot)
              : isNot(looksLike(spot)),
        );
        await close(tester);
      }
    });

    testWidgets('the squares stay over the list of the library', (
      tester,
    ) async {
      final tasks = TaskRepository(db);
      await tester.runAsync(() async {
        for (var i = 10; i < 40; i++) {
          await tasks.save(
            Task(
              id: '$i',
              name: 'Task $i',
              type: TaskType.exercise,
              closing: Closing.quantity,
              goal: const Minutes(45),
            ),
          );
        }
      });
      await open(
        tester,
        LibraryScreen(tasks: tasks, routines: RoutineRepository(db)),
        look: pixel,
        size: const Size(1200, 800),
      );
      // The open task is a card, and scrolls up to the squares.
      await tapOn(tester, find.text('Task 12'));
      final band = tester.getRect(find.byType(ScreenBand));
      final row = tester.getRect(find.widgetWithText(TaskRow, 'Task 12'));
      final list = tester
          .state<ScrollableState>(
            find
                .ancestor(
                  of: find.text('Task 12').first,
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      list.jumpTo(list.pixels + row.top + 20 - band.bottom);
      await tester.pumpAndSettle();
      final picture = await pictureOf(tester);
      final y = band.bottom + 4;
      // Between the name and the icon.
      final x = band.left + ((row.right - 100 - band.left) / 16).floor() * 16;
      expect(picture.at(Offset(x + 4, y)), looksLike(colors.band));
      expect(picture.at(Offset(x + 12, y)), looksLike(colors.card));
      await close(tester);
    });
  });
}
