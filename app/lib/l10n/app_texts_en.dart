// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_texts.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppTextsEn extends AppTexts {
  AppTextsEn([String locale = 'en']) : super(locale);

  @override
  String get today => 'Today';

  @override
  String get routines => 'Routines';

  @override
  String get library => 'Library';

  @override
  String get settings => 'Settings';

  @override
  String get noRoutinePlays => 'No routine is playing';

  @override
  String get switchRoutine => 'Switch';

  @override
  String get nothingToday => 'Nothing today';

  @override
  String get nothingLeftToday => 'Nothing left today';

  @override
  String taskAtTime(String task, String time) {
    return '$task at $time';
  }

  @override
  String get language => 'Language';

  @override
  String get sameAsSystem => 'Same as the system';

  @override
  String get languageNotSaved => 'The language was not saved';
}
