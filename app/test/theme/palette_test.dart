import 'package:el_patron/domain/look.dart';
import 'package:el_patron/theme/oklch.dart' show toColor;
import 'package:el_patron/theme/palette.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

// Its own measure of contrast, not the one the palette is built with.
import '../theme_test.dart' show contrast, modes;

/// The theme of before there were styles, which comic must keep giving.
const comic = {
  Brightness.light: {
    'background': Color(0xFFFFFFFF),
    'foreground': Color(0xFF1B1208),
    'card': Color(0xFFFFF0C2),
    'cardForeground': Color(0xFF1B1208),
    'popover': Color(0xFFFFFFFF),
    'popoverForeground': Color(0xFF1B1208),
    'primary': Color(0xFFD10050),
    'primaryForeground': Color(0xFFFFFFFF),
    'secondary': Color(0xFFFFF0C2),
    'secondaryForeground': Color(0xFF1B1208),
    'muted': Color(0xFFFFF0C2),
    'mutedForeground': Color(0xFF5E5140),
    'accent': Color(0xFFFFF0C2),
    'accentForeground': Color(0xFF1B1208),
    'destructive': Color(0xFF8F2D00),
    'destructiveForeground': Color(0xFFFFFFFF),
    'border': Color(0xFF1B1208),
    'input': Color(0xFF1B1208),
    'ring': Color(0xFFD10050),
    'selection': Color(0x40D10050),
    'band': Color(0xFFFFC31F),
    'bandForeground': Color(0xFF1B1208),
    'bandHover': Color(0xFFFFF0C2),
    'bandHoverForeground': Color(0xFF1B1208),
    'bandRing': Color(0xFFD10050),
    'bandLine': Color(0xFFFFC31F),
    'barSpot': Color(0xFFFFC31F),
    'barSpotForeground': Color(0xFF1B1208),
    'primaryText': Color(0xFFD10050),
  },
  Brightness.dark: {
    'background': Color(0xFF1B1208),
    'foreground': Color(0xFFFFF3D1),
    'card': Color(0xFF3A2912),
    'cardForeground': Color(0xFFFFF3D1),
    'popover': Color(0xFF3A2912),
    'popoverForeground': Color(0xFFFFF3D1),
    'primary': Color(0xFFFFC31F),
    'primaryForeground': Color(0xFF1B1208),
    'secondary': Color(0xFF3A2912),
    'secondaryForeground': Color(0xFFFFF3D1),
    'muted': Color(0xFF3A2912),
    'mutedForeground': Color(0xFFD6C39A),
    'accent': Color(0xFF3A2912),
    'accentForeground': Color(0xFFFFF3D1),
    'destructive': Color(0xFFFF8A65),
    'destructiveForeground': Color(0xFF1B1208),
    'border': Color(0xFF8A7443),
    'input': Color(0xFF8A7443),
    'ring': Color(0xFFFFC31F),
    'selection': Color(0x40FFC31F),
    'band': Color(0xFFD10050),
    'bandForeground': Color(0xFFFFFFFF),
    'bandHover': Color(0xFF3A2912),
    'bandHoverForeground': Color(0xFFFFFFFF),
    'bandRing': Color(0xFFFFC31F),
    'bandLine': Color(0xFFD10050),
    'barSpot': Color(0xFFD10050),
    'barSpotForeground': Color(0xFFFFFFFF),
    'primaryText': Color(0xFFFFC31F),
  },
};

Map<String, Color> roles(ShadColorScheme c) => {
  'background': c.background,
  'foreground': c.foreground,
  'card': c.card,
  'cardForeground': c.cardForeground,
  'popover': c.popover,
  'popoverForeground': c.popoverForeground,
  'primary': c.primary,
  'primaryForeground': c.primaryForeground,
  'secondary': c.secondary,
  'secondaryForeground': c.secondaryForeground,
  'muted': c.muted,
  'mutedForeground': c.mutedForeground,
  'accent': c.accent,
  'accentForeground': c.accentForeground,
  'destructive': c.destructive,
  'destructiveForeground': c.destructiveForeground,
  'border': c.border,
  'input': c.input,
  'ring': c.ring,
  'selection': c.selection,
  ...c.custom,
};

const choices = [null, ...PatronColor.values];

/// What a look gets wrong, named.
Iterable<String> failures(Look look, Brightness mode) sync* {
  final c = roles(colorsOf(look, mode));
  final name =
      '${look.style.code} main:${look.main?.code} '
      'accent:${look.accent?.code} ${mode.name}';
  Iterable<String> atLeast(double min, String front, String back) sync* {
    final ratio = contrast(c[front]!, c[back]!);
    if (ratio < min) {
      yield '$name: $front on $back is ${ratio.toStringAsFixed(2)}';
    }
  }

  for (final (text, ground) in const [
    ('foreground', 'background'),
    ('mutedForeground', 'background'),
    ('cardForeground', 'card'),
    ('mutedForeground', 'card'),
    ('popoverForeground', 'popover'),
    ('primaryForeground', 'primary'),
    ('primaryText', 'background'),
    ('primaryText', 'card'),
    ('secondaryForeground', 'secondary'),
    ('mutedForeground', 'muted'),
    ('accentForeground', 'accent'),
    ('destructiveForeground', 'destructive'),
    ('destructive', 'background'),
    ('destructive', 'card'),
    ('bandForeground', 'band'),
    ('bandHoverForeground', 'bandHover'),
    ('barSpotForeground', 'barSpot'),
  ]) {
    yield* atLeast(4.5, text, ground);
  }
  for (final line in ['border', 'input', 'ring']) {
    yield* atLeast(3, line, 'background');
  }
  yield* atLeast(3, 'bandRing', 'band');
  if (mode == Brightness.dark && look.accent != null) {
    yield* atLeast(3, 'primary', 'background');
    yield* atLeast(3, 'primary', 'card');
  }
  if (c['destructive'] == c['primary']) yield '$name: destructive is primary';
}

void main() {
  for (final mode in modes) {
    test('comic with its original colors is as before in ${mode.name}', () {
      expect(roles(colorsOf(const Look(), mode)), comic[mode]);
    });
  }

  test('every look can be read', () {
    expect([
      for (final style in PatronStyle.values)
        for (final main in choices)
          for (final accent in choices)
            for (final mode in modes)
              ...failures(Look(style: style, main: main, accent: accent), mode),
    ], isEmpty);
  });

  group('each color keeps to its part', () {
    test('the button color leaves the ground and the band', () {
      for (final style in PatronStyle.values) {
        for (final main in choices) {
          for (final mode in modes) {
            final before = roles(
              colorsOf(Look(style: style, main: main), mode),
            );
            for (final accent in PatronColor.values) {
              final after = roles(
                colorsOf(Look(style: style, main: main, accent: accent), mode),
              );
              for (final role in [
                'background',
                'card',
                'band',
                'border',
                // Elegant tints the text of a chosen band with it, softly.
                if (style != PatronStyle.elegant || main == null)
                  'bandForeground',
              ]) {
                expect(
                  after[role],
                  before[role],
                  reason: '${style.code} $main $accent $mode $role',
                );
              }
            }
          }
        }
      }
    });

    test('the main color leaves the buttons', () {
      for (final style in PatronStyle.values) {
        for (final accent in choices) {
          for (final mode in modes) {
            final before = colorsOf(
              Look(style: style, accent: accent),
              mode,
            ).primary;
            for (final main in PatronColor.values) {
              // In dark a chosen color is lightened until it stands out from
              // the ground, which the main color tints.
              if (mode == Brightness.dark && accent != null) continue;
              final look = Look(style: style, main: main, accent: accent);
              expect(
                colorsOf(look, mode).primary,
                before,
                reason: '${style.code} $main $accent $mode',
              );
            }
          }
        }
      }
    });

    test('comic and pixel paint with the color of the spot', () {
      for (final style in [PatronStyle.comic, PatronStyle.pixel]) {
        for (final color in PatronColor.values) {
          for (final mode in modes) {
            final look = Look(style: style, main: color, accent: color);
            final c = roles(colorsOf(look, mode));
            expect(c['band'], swatchOf(color), reason: '$style $color $mode');
            if (mode == Brightness.light) {
              expect(c['primary'], swatchOf(color), reason: '$style $color');
            }
          }
        }
      }
    });

    test('elegant takes the line and the soft text from the buttons', () {
      for (final mode in modes) {
        Map<String, Color> of(PatronColor? main, PatronColor? accent) => roles(
          colorsOf(
            Look(style: PatronStyle.elegant, main: main, accent: accent),
            mode,
          ),
        );
        expect(of(null, null)['bandLine'], const Color(0xFFC9A95C));
        expect(
          of(null, PatronColor.red)['bandLine'],
          isNot(const Color(0xFFC9A95C)),
        );
        expect(
          of(PatronColor.blue, PatronColor.red)['bandForeground'],
          isNot(of(PatronColor.blue, null)['bandForeground']),
        );
      }
    });
  });

  test('gray has no chroma anywhere it paints', () {
    for (final style in PatronStyle.values) {
      for (final mode in modes) {
        final look = Look(
          style: style,
          main: PatronColor.gray,
          accent: PatronColor.gray,
        );
        final c = roles(colorsOf(look, mode));
        // Destructive keeps its rust.
        c
          ..remove('destructive')
          ..remove('selection');
        for (final MapEntry(:key, value: color) in c.entries) {
          expect(color.r, closeTo(color.g, .005), reason: '$style $mode $key');
          expect(color.g, closeTo(color.b, .005), reason: '$style $mode $key');
        }
      }
    }
  });

  test('a color without chroma is a gray', () {
    final gray = toColor((l: .5, c: 0, h: 0));
    expect(gray.r, closeTo(gray.g, .005));
    expect(gray.g, closeTo(gray.b, .005));
  });

  test('a color the screen cannot show loses chroma', () {
    final color = toColor((l: .55, c: .4, h: 150));
    for (final channel in [color.r, color.g, color.b]) {
      expect(channel, inInclusiveRange(0, 1));
    }
    // It is still a green, not clipped to something else.
    expect(color.g, greaterThan(color.r));
    expect(color.g, greaterThan(color.b));
  });

  test('destructive stands apart from the original buttons', () {
    for (final style in PatronStyle.values) {
      for (final mode in modes) {
        final c = colorsOf(Look(style: style), mode);
        expect(
          contrast(c.destructive, c.primary),
          greaterThan(1.3),
          reason: '${style.code} ${mode.name}',
        );
      }
    }
  });

  test('looks with the same choices are equal', () {
    const look = Look(style: PatronStyle.neon, main: PatronColor.red);
    final same = Look(style: PatronStyle.neon, main: PatronColor.red);
    expect(look, same);
    expect(look.hashCode, same.hashCode);
    expect(look, isNot(const Look(style: PatronStyle.neon)));
    expect(
      look,
      isNot(const Look(style: PatronStyle.neon, accent: PatronColor.red)),
    );
  });
}
