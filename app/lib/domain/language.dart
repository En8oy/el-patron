/// The languages the app speaks.
enum AppLanguage {
  english('en', 'English'),
  spanish('es', 'Español');

  const AppLanguage(this.code, this.ownName);

  /// Its ISO 639-1 code.
  final String code;

  /// What its speakers call it. Never translated.
  final String ownName;
}
