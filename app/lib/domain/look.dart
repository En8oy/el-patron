/// How a person chooses the app to look.
library;

enum PatronStyle {
  comic('comic'),
  pixel('pixel'),
  neon('neon'),
  elegant('elegant');

  const PatronStyle(this.code);

  /// How it is stored.
  final String code;
}

/// A color that goes with any style.
enum PatronColor {
  red('red'),
  orange('orange'),
  yellow('yellow'),
  green('green'),
  turquoise('turquoise'),
  blue('blue'),
  purple('purple'),
  pink('pink'),
  gray('gray');

  const PatronColor(this.code);

  /// How it is stored.
  final String code;
}

/// A style and two colors. A null color is the original one of the style.
class Look {
  const Look({this.style = PatronStyle.comic, this.main, this.accent});

  final PatronStyle style;

  /// Paints the band and tints the ground, the cards, the text and the borders.
  final PatronColor? main;

  /// Paints the primary buttons, the tags and what is selected.
  final PatronColor? accent;

  @override
  bool operator ==(Object other) =>
      other is Look &&
      other.style == style &&
      other.main == main &&
      other.accent == accent;

  @override
  int get hashCode => Object.hash(style, main, accent);
}
