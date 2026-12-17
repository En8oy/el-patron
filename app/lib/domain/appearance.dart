/// The looks of the app, when it does not follow the system.
enum Appearance {
  light('light'),
  dark('dark');

  const Appearance(this.code);

  /// How it is stored.
  final String code;
}
