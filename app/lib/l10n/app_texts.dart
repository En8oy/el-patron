import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_texts_en.dart';
import 'app_texts_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppTexts
/// returned by `AppTexts.of(context)`.
///
/// Applications need to include `AppTexts.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_texts.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppTexts.localizationsDelegates,
///   supportedLocales: AppTexts.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppTexts.supportedLocales
/// property.
abstract class AppTexts {
  AppTexts(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppTexts of(BuildContext context) {
    return Localizations.of<AppTexts>(context, AppTexts)!;
  }

  static const LocalizationsDelegate<AppTexts> delegate = _AppTextsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @routines.
  ///
  /// In en, this message translates to:
  /// **'Routines'**
  String get routines;

  /// No description provided for @library.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get library;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @noRoutinePlays.
  ///
  /// In en, this message translates to:
  /// **'No routine is playing'**
  String get noRoutinePlays;

  /// No description provided for @switchRoutine.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchRoutine;

  /// No description provided for @nothingToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing today'**
  String get nothingToday;

  /// No description provided for @nothingLeftToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing left today'**
  String get nothingLeftToday;

  /// The next task of the day and its hour, such as 18:00
  ///
  /// In en, this message translates to:
  /// **'{task} at {time}'**
  String taskAtTime(String task, String time);

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// The app uses the language of the system
  ///
  /// In en, this message translates to:
  /// **'Same as the system'**
  String get sameAsSystem;

  /// No description provided for @languageNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The language was not saved'**
  String get languageNotSaved;

  /// The end of a list. The items before the last one are separated by commas already
  ///
  /// In en, this message translates to:
  /// **'{items} and {last}'**
  String listWithAnd(String items, String last);

  /// Like listWithAnd, when the last item starts with the sound of the Spanish i
  ///
  /// In en, this message translates to:
  /// **'{items} and {last}'**
  String listWithAndBeforeI(String items, String last);

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// The button that makes a routine the one to follow
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @leaveWithoutSaving.
  ///
  /// In en, this message translates to:
  /// **'Leave without saving?'**
  String get leaveWithoutSaving;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @giveItAName.
  ///
  /// In en, this message translates to:
  /// **'Give it a name'**
  String get giveItAName;

  /// After a change that could not be saved
  ///
  /// In en, this message translates to:
  /// **'Nothing is lost. Try again.'**
  String get nothingIsLost;

  /// No description provided for @routineGone.
  ///
  /// In en, this message translates to:
  /// **'This routine no longer exists.'**
  String get routineGone;

  /// No description provided for @mondayShort.
  ///
  /// In en, this message translates to:
  /// **'Mo'**
  String get mondayShort;

  /// No description provided for @tuesdayShort.
  ///
  /// In en, this message translates to:
  /// **'Tu'**
  String get tuesdayShort;

  /// No description provided for @wednesdayShort.
  ///
  /// In en, this message translates to:
  /// **'We'**
  String get wednesdayShort;

  /// No description provided for @thursdayShort.
  ///
  /// In en, this message translates to:
  /// **'Th'**
  String get thursdayShort;

  /// No description provided for @fridayShort.
  ///
  /// In en, this message translates to:
  /// **'Fr'**
  String get fridayShort;

  /// No description provided for @saturdayShort.
  ///
  /// In en, this message translates to:
  /// **'Sa'**
  String get saturdayShort;

  /// No description provided for @sundayShort.
  ///
  /// In en, this message translates to:
  /// **'Su'**
  String get sundayShort;

  /// No description provided for @chooseADay.
  ///
  /// In en, this message translates to:
  /// **'Choose a day'**
  String get chooseADay;

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// Part of a schedule, in a list
  ///
  /// In en, this message translates to:
  /// **'no times yet'**
  String get noTimesYet;

  /// Part of a schedule. One time or a list of them, such as 08:00 and 14:00
  ///
  /// In en, this message translates to:
  /// **'at {times}'**
  String atTimes(String times);

  /// No description provided for @everyHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every hour} other{every {count} hours}}'**
  String everyHours(int count);

  /// No description provided for @everyMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every minute} other{every {count} minutes}}'**
  String everyMinutes(int count);

  /// No description provided for @timesADay.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{once a day} other{{count} times a day}}'**
  String timesADay(int count);

  /// Hours of the day, such as 08:00 and 16:00
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String hoursFromTo(String from, String to);

  /// No description provided for @everyDay.
  ///
  /// In en, this message translates to:
  /// **'every day'**
  String get everyDay;

  /// Short names of days, such as Mon and Fri
  ///
  /// In en, this message translates to:
  /// **'{first} to {last}'**
  String daysFromTo(String first, String last);

  /// Part of what a task is about, in a list
  ///
  /// In en, this message translates to:
  /// **'no usual schedule'**
  String get noUsualSchedule;

  /// No description provided for @goalMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String goalMinutes(int count);

  /// No description provided for @goalRepetitions.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 repetition} other{{count} repetitions}}'**
  String goalRepetitions(int count);

  /// No description provided for @routinePlays.
  ///
  /// In en, this message translates to:
  /// **'{routine} is playing'**
  String routinePlays(String routine);

  /// The day is such as Friday, December 18
  ///
  /// In en, this message translates to:
  /// **'{routine} is playing until {day}'**
  String routinePlaysUntil(String routine, String day);

  /// No description provided for @thenNoRoutine.
  ///
  /// In en, this message translates to:
  /// **'Then no routine plays.'**
  String get thenNoRoutine;

  /// No description provided for @thenItKeepsPlaying.
  ///
  /// In en, this message translates to:
  /// **'Then it keeps playing.'**
  String get thenItKeepsPlaying;

  /// No description provided for @thenRoutineReturns.
  ///
  /// In en, this message translates to:
  /// **'Then {routine} returns.'**
  String thenRoutineReturns(String routine);

  /// How long a routine plays
  ///
  /// In en, this message translates to:
  /// **'Until you change it.'**
  String get untilYouChangeIt;

  /// How long a routine plays, and a sentence about what happens afterwards
  ///
  /// In en, this message translates to:
  /// **'Until {day}. {afterwards}'**
  String untilDay(String day, String afterwards);

  /// No description provided for @deletingPlaying.
  ///
  /// In en, this message translates to:
  /// **'{routine} is playing. Without it, no routine plays.'**
  String deletingPlaying(String routine);

  /// No description provided for @deletingPlayingUntil.
  ///
  /// In en, this message translates to:
  /// **'{routine} is playing. Without it, no routine plays until the end of {day}. Then {next} returns.'**
  String deletingPlayingUntil(String routine, String day, String next);

  /// No description provided for @playRoutine.
  ///
  /// In en, this message translates to:
  /// **'Play {routine}'**
  String playRoutine(String routine);

  /// No description provided for @howLong.
  ///
  /// In en, this message translates to:
  /// **'How long?'**
  String get howLong;

  /// No description provided for @untilIChangeIt.
  ///
  /// In en, this message translates to:
  /// **'Until I change it'**
  String get untilIChangeIt;

  /// No description provided for @untilIChangeItHint.
  ///
  /// In en, this message translates to:
  /// **'Pause it or play another one at any time.'**
  String get untilIChangeItHint;

  /// No description provided for @untilADay.
  ///
  /// In en, this message translates to:
  /// **'Until a day I choose'**
  String get untilADay;

  /// No description provided for @untilADayHint.
  ///
  /// In en, this message translates to:
  /// **'After it, what played before returns.'**
  String get untilADayHint;

  /// No description provided for @lastDay.
  ///
  /// In en, this message translates to:
  /// **'Last day'**
  String get lastDay;

  /// No description provided for @chooseLastDay.
  ///
  /// In en, this message translates to:
  /// **'Choose the last day'**
  String get chooseLastDay;

  /// No description provided for @dayIsOver.
  ///
  /// In en, this message translates to:
  /// **'That day is over. Choose another'**
  String get dayIsOver;

  /// Marks a task of the day whose alerts are over
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get alertPassed;

  /// Marks the next task of the day
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get alertNext;

  /// The routines are a list of names
  ///
  /// In en, this message translates to:
  /// **'{task} has tasks inside in {routines}. Its usual schedule must stay a time block until they are taken out.'**
  String blockInUse(String task, String routines);

  /// No description provided for @blockInsideBlock.
  ///
  /// In en, this message translates to:
  /// **'A time block cannot go inside another. Take it out of {block}.'**
  String blockInsideBlock(String block);

  /// No description provided for @noLongerABlock.
  ///
  /// In en, this message translates to:
  /// **'{block} is not a time block any more. Make it one again, or take this task out of it.'**
  String noLongerABlock(String block);

  /// No description provided for @mustBeABlock.
  ///
  /// In en, this message translates to:
  /// **'It has tasks inside, so it must be a time block. Take them out first to change that.'**
  String get mustBeABlock;

  /// No description provided for @taskWithoutSchedule.
  ///
  /// In en, this message translates to:
  /// **'It has no schedule. Open it and set one.'**
  String get taskWithoutSchedule;

  /// The reason is one or more whole sentences
  ///
  /// In en, this message translates to:
  /// **'It will not alert. {reason}'**
  String willNotAlert(String reason);

  /// No description provided for @chooseDays.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one day'**
  String get chooseDays;

  /// No description provided for @addTimes.
  ///
  /// In en, this message translates to:
  /// **'Add at least one time'**
  String get addTimes;

  /// No description provided for @setBothTimes.
  ///
  /// In en, this message translates to:
  /// **'Set both the start and the end time'**
  String get setBothTimes;

  /// No description provided for @endBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The end must be later than the start, on the same day'**
  String get endBeforeStart;

  /// No description provided for @alertsTooClose.
  ///
  /// In en, this message translates to:
  /// **'Alerts must be at least 5 minutes apart. Spread them out or set fewer'**
  String get alertsTooClose;

  /// No description provided for @days.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get days;

  /// No description provided for @reminderMinutes.
  ///
  /// In en, this message translates to:
  /// **'Reminder, minutes before'**
  String get reminderMinutes;

  /// No description provided for @reminderHint.
  ///
  /// In en, this message translates to:
  /// **'Leave it empty for no reminder'**
  String get reminderHint;

  /// No description provided for @sameHoursAsBlock.
  ///
  /// In en, this message translates to:
  /// **'Same hours as the block, {from} to {to}'**
  String sameHoursAsBlock(String from, String to);

  /// No description provided for @useBlockHours.
  ///
  /// In en, this message translates to:
  /// **'Use the block\'s hours'**
  String get useBlockHours;

  /// Short names of days, separated by commas
  ///
  /// In en, this message translates to:
  /// **'Same days as the block: {days}'**
  String sameDaysAsBlock(String days);

  /// No description provided for @useBlockDays.
  ///
  /// In en, this message translates to:
  /// **'Use the block\'s days'**
  String get useBlockDays;

  /// No description provided for @alertsPerDay.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 alert a day} other{{count} alerts a day}}'**
  String alertsPerDay(int count);

  /// No description provided for @howOften.
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get howOften;

  /// What screen readers say. The frequency is one of the next four
  ///
  /// In en, this message translates to:
  /// **'How often: {frequency}'**
  String howOftenChosen(String frequency);

  /// No description provided for @frequencyExactTimes.
  ///
  /// In en, this message translates to:
  /// **'Exact times'**
  String get frequencyExactTimes;

  /// As in every 60 minutes
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get frequencyEvery;

  /// No description provided for @frequencyTimesADay.
  ///
  /// In en, this message translates to:
  /// **'Times a day'**
  String get frequencyTimesADay;

  /// No description provided for @frequencyBlock.
  ///
  /// In en, this message translates to:
  /// **'Time block'**
  String get frequencyBlock;

  /// No description provided for @minutesBetweenAlerts.
  ///
  /// In en, this message translates to:
  /// **'Minutes between alerts'**
  String get minutesBetweenAlerts;

  /// No description provided for @alertsADayLabel.
  ///
  /// In en, this message translates to:
  /// **'Alerts a day'**
  String get alertsADayLabel;

  /// The label of a time
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get windowStart;

  /// The label of a time
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get windowEnd;

  /// No description provided for @timeNumber.
  ///
  /// In en, this message translates to:
  /// **'Time {number}'**
  String timeNumber(int number);

  /// No description provided for @removeTime.
  ///
  /// In en, this message translates to:
  /// **'Remove time {number}'**
  String removeTime(int number);

  /// No description provided for @addTime.
  ///
  /// In en, this message translates to:
  /// **'Add a time'**
  String get addTime;

  /// What screen readers say. The time is the label of a field, such as From
  ///
  /// In en, this message translates to:
  /// **'{time}, hour'**
  String hourOf(String time);

  /// Like hourOf
  ///
  /// In en, this message translates to:
  /// **'{time}, minute'**
  String minuteOf(String time);

  /// No description provided for @taskChangesLost.
  ///
  /// In en, this message translates to:
  /// **'Your changes to this task will be lost.'**
  String get taskChangesLost;

  /// No description provided for @giveTaskAName.
  ///
  /// In en, this message translates to:
  /// **'Give the task a name'**
  String get giveTaskAName;

  /// No description provided for @setAmount.
  ///
  /// In en, this message translates to:
  /// **'Set a number greater than zero'**
  String get setAmount;

  /// No description provided for @taskType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get taskType;

  /// No description provided for @typeStudy.
  ///
  /// In en, this message translates to:
  /// **'Study'**
  String get typeStudy;

  /// No description provided for @typeExercise.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get typeExercise;

  /// No description provided for @typeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get typeOther;

  /// No description provided for @goal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get goal;

  /// No goal
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get goalNone;

  /// No description provided for @goalInMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get goalInMinutes;

  /// No description provided for @goalInRepetitions.
  ///
  /// In en, this message translates to:
  /// **'Repetitions'**
  String get goalInRepetitions;

  /// No description provided for @minutesEachTime.
  ///
  /// In en, this message translates to:
  /// **'Minutes each time'**
  String get minutesEachTime;

  /// No description provided for @repetitionsEachTime.
  ///
  /// In en, this message translates to:
  /// **'Repetitions each time'**
  String get repetitionsEachTime;

  /// No description provided for @whenYouFinish.
  ///
  /// In en, this message translates to:
  /// **'When you finish'**
  String get whenYouFinish;

  /// No description provided for @requiredNote.
  ///
  /// In en, this message translates to:
  /// **'Write a note'**
  String get requiredNote;

  /// No description provided for @requiredNoteHint.
  ///
  /// In en, this message translates to:
  /// **'You write what you did. No note, no finish.'**
  String get requiredNoteHint;

  /// No description provided for @optionalNote.
  ///
  /// In en, this message translates to:
  /// **'Note if you want'**
  String get optionalNote;

  /// No description provided for @optionalNoteHint.
  ///
  /// In en, this message translates to:
  /// **'You can write a note, or finish without one.'**
  String get optionalNoteHint;

  /// No description provided for @confirmQuantity.
  ///
  /// In en, this message translates to:
  /// **'Confirm how much'**
  String get confirmQuantity;

  /// No description provided for @confirmQuantityHint.
  ///
  /// In en, this message translates to:
  /// **'You say how much you did. You can add a note if you want.'**
  String get confirmQuantityHint;

  /// No description provided for @bossMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages from the boss'**
  String get bossMessages;

  /// No description provided for @bossMessagesHint.
  ///
  /// In en, this message translates to:
  /// **'What he shouts when it is time.'**
  String get bossMessagesHint;

  /// No description provided for @messageNumber.
  ///
  /// In en, this message translates to:
  /// **'Message {number}'**
  String messageNumber(int number);

  /// No description provided for @removeMessage.
  ///
  /// In en, this message translates to:
  /// **'Remove message {number}'**
  String removeMessage(int number);

  /// No description provided for @addMessage.
  ///
  /// In en, this message translates to:
  /// **'Add a message'**
  String get addMessage;

  /// No description provided for @steps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get steps;

  /// No description provided for @stepsHint.
  ///
  /// In en, this message translates to:
  /// **'The parts of the task, such as each exercise.'**
  String get stepsHint;

  /// No description provided for @stepNumber.
  ///
  /// In en, this message translates to:
  /// **'Step {number}'**
  String stepNumber(int number);

  /// No description provided for @removeStep.
  ///
  /// In en, this message translates to:
  /// **'Remove step {number}'**
  String removeStep(int number);

  /// No description provided for @addStep.
  ///
  /// In en, this message translates to:
  /// **'Add a step'**
  String get addStep;

  /// No description provided for @usualSchedule.
  ///
  /// In en, this message translates to:
  /// **'Usual schedule'**
  String get usualSchedule;

  /// No description provided for @usualScheduleHint.
  ///
  /// In en, this message translates to:
  /// **'When it happens, unless a routine says otherwise.'**
  String get usualScheduleHint;

  /// No description provided for @routinesKeepSchedule.
  ///
  /// In en, this message translates to:
  /// **'Routines that already use the schedule keep it.'**
  String get routinesKeepSchedule;

  /// No description provided for @removeUsualSchedule.
  ///
  /// In en, this message translates to:
  /// **'Remove the usual schedule'**
  String get removeUsualSchedule;

  /// No description provided for @addUsualSchedule.
  ///
  /// In en, this message translates to:
  /// **'Add a usual schedule'**
  String get addUsualSchedule;

  /// No description provided for @deleteTask.
  ///
  /// In en, this message translates to:
  /// **'Delete task'**
  String get deleteTask;
}

class _AppTextsDelegate extends LocalizationsDelegate<AppTexts> {
  const _AppTextsDelegate();

  @override
  Future<AppTexts> load(Locale locale) {
    return SynchronousFuture<AppTexts>(lookupAppTexts(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppTextsDelegate old) => false;
}

AppTexts lookupAppTexts(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppTextsEn();
    case 'es':
      return AppTextsEs();
  }

  throw FlutterError(
    'AppTexts.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
