// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_texts.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppTextsEs extends AppTexts {
  AppTextsEs([String locale = 'es']) : super(locale);

  @override
  String get today => 'Hoy';

  @override
  String get routines => 'Rutinas';

  @override
  String get library => 'Biblioteca';

  @override
  String get settings => 'Ajustes';

  @override
  String get noRoutinePlays => 'Ninguna rutina está activa';

  @override
  String get switchRoutine => 'Cambiar';

  @override
  String get nothingToday => 'Nada para hoy';

  @override
  String get nothingLeftToday => 'Nada más por hoy';

  @override
  String taskAtTime(String task, String time) {
    return '$task, $time';
  }

  @override
  String get language => 'Idioma';

  @override
  String get sameAsSystem => 'Igual que el sistema';

  @override
  String get languageNotSaved => 'El idioma no se guardó';
}
