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

  /// The app uses the language of the system, or is light or dark like it
  ///
  /// In en, this message translates to:
  /// **'Same as the system'**
  String get sameAsSystem;

  /// No description provided for @languageNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The language was not saved'**
  String get languageNotSaved;

  /// Whether the app is light or dark
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// An appearance
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// An appearance
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @appearanceNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The appearance was not saved'**
  String get appearanceNotSaved;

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

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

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

  /// A day inside a sentence, such as Tuesday, December 15. A language can have a format of its own, as Spanish does
  ///
  /// In en, this message translates to:
  /// **'{day}'**
  String dayOfThisYear(DateTime day);

  /// Like dayOfThisYear, with the year
  ///
  /// In en, this message translates to:
  /// **'{day}'**
  String dayOfAnotherYear(DateTime day);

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

  /// The label of the choice between a simple and a supervised task
  ///
  /// In en, this message translates to:
  /// **'How you do it'**
  String get howYouDoIt;

  /// A task that only has a goal and steps
  ///
  /// In en, this message translates to:
  /// **'Simple'**
  String get simpleTask;

  /// No description provided for @simpleTaskHint.
  ///
  /// In en, this message translates to:
  /// **'A goal and a list of steps, with nobody behind you.'**
  String get simpleTaskHint;

  /// No description provided for @supervisedTask.
  ///
  /// In en, this message translates to:
  /// **'Supervised by El Patrón'**
  String get supervisedTask;

  /// No description provided for @supervisedTaskHint.
  ///
  /// In en, this message translates to:
  /// **'He leads you part by part, with the rests. For when you really mean to do it.'**
  String get supervisedTaskHint;

  /// No description provided for @totalTime.
  ///
  /// In en, this message translates to:
  /// **'Total time'**
  String get totalTime;

  /// No description provided for @totalTimeHint.
  ///
  /// In en, this message translates to:
  /// **'It includes the rests. It is shared out between the parts without a time of their own.'**
  String get totalTimeHint;

  /// No description provided for @restAfterEachPart.
  ///
  /// In en, this message translates to:
  /// **'Rest after each part'**
  String get restAfterEachPart;

  /// No description provided for @restAfterEachPartHint.
  ///
  /// In en, this message translates to:
  /// **'There is none after the last one.'**
  String get restAfterEachPartHint;

  /// The parts of a supervised task
  ///
  /// In en, this message translates to:
  /// **'Parts'**
  String get parts;

  /// No description provided for @partNumber.
  ///
  /// In en, this message translates to:
  /// **'Part {number}'**
  String partNumber(int number);

  /// What screen readers say
  ///
  /// In en, this message translates to:
  /// **'Name of part {number}'**
  String nameOfPart(int number);

  /// No description provided for @repetitions.
  ///
  /// In en, this message translates to:
  /// **'Repetitions'**
  String get repetitions;

  /// What screen readers say
  ///
  /// In en, this message translates to:
  /// **'Repetitions of part {number}'**
  String repetitionsOfPart(int number);

  /// The button that gives a part its own time and rest
  ///
  /// In en, this message translates to:
  /// **'Time of its own'**
  String get timeOfItsOwn;

  /// What screen readers say of timeOfItsOwn
  ///
  /// In en, this message translates to:
  /// **'Time of its own, part {number}'**
  String timeOfItsOwnPart(int number);

  /// No description provided for @timeOfPart.
  ///
  /// In en, this message translates to:
  /// **'Time of part {number}'**
  String timeOfPart(int number);

  /// No description provided for @restAfterPart.
  ///
  /// In en, this message translates to:
  /// **'Rest after part {number}'**
  String restAfterPart(int number);

  /// About the time and the rest of one part
  ///
  /// In en, this message translates to:
  /// **'Left empty, it takes a share of the total time and the same rest as the others.'**
  String get ownTimeHint;

  /// No description provided for @movePartUp.
  ///
  /// In en, this message translates to:
  /// **'Move part {number} up'**
  String movePartUp(int number);

  /// No description provided for @movePartDown.
  ///
  /// In en, this message translates to:
  /// **'Move part {number} down'**
  String movePartDown(int number);

  /// No description provided for @duplicatePart.
  ///
  /// In en, this message translates to:
  /// **'Duplicate part {number}'**
  String duplicatePart(int number);

  /// No description provided for @removePart.
  ///
  /// In en, this message translates to:
  /// **'Remove part {number}'**
  String removePart(int number);

  /// No description provided for @addPart.
  ///
  /// In en, this message translates to:
  /// **'Add a part'**
  String get addPart;

  /// The summary is such as 5 parts, 6 min
  ///
  /// In en, this message translates to:
  /// **'In total: {summary}'**
  String inTotal(String summary);

  /// No description provided for @whenPartTimeEnds.
  ///
  /// In en, this message translates to:
  /// **'When the time of a part ends'**
  String get whenPartTimeEnds;

  /// The next part starts by itself
  ///
  /// In en, this message translates to:
  /// **'Move on'**
  String get moveOn;

  /// The next part waits for the person
  ///
  /// In en, this message translates to:
  /// **'Wait for me'**
  String get waitForMe;

  /// Short for hours, after a number
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get hoursUnit;

  /// Short for minutes, after a number
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get minutesUnit;

  /// Short for seconds, after a number
  ///
  /// In en, this message translates to:
  /// **'s'**
  String get secondsUnit;

  /// What screen readers say. The duration is the label of a field, such as Total time
  ///
  /// In en, this message translates to:
  /// **'{duration}, minutes'**
  String minutesOf(String duration);

  /// Like minutesOf
  ///
  /// In en, this message translates to:
  /// **'{duration}, seconds'**
  String secondsOf(String duration);

  /// No description provided for @partCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 part} other{{count} parts}}'**
  String partCount(int count);

  /// Short for repetitions
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rep} other{{count} reps}}'**
  String shortRepetitions(int count);

  /// No description provided for @partsMissing.
  ///
  /// In en, this message translates to:
  /// **'Add at least one part'**
  String get partsMissing;

  /// No description provided for @tooManyParts.
  ///
  /// In en, this message translates to:
  /// **'There can be 50 parts at most. Remove some'**
  String get tooManyParts;

  /// No description provided for @partNameless.
  ///
  /// In en, this message translates to:
  /// **'Give part {number} a name or repetitions'**
  String partNameless(int number);

  /// No description provided for @partBadRepetitions.
  ///
  /// In en, this message translates to:
  /// **'Part {number} can have from 1 to 10,000 repetitions'**
  String partBadRepetitions(int number);

  /// No description provided for @partWithoutTime.
  ///
  /// In en, this message translates to:
  /// **'Part {number} has no time. Set the total time, or a time of its own'**
  String partWithoutTime(int number);

  /// No description provided for @partTooShort.
  ///
  /// In en, this message translates to:
  /// **'Part {number} gets less than 5 seconds. Give it more time'**
  String partTooShort(int number);

  /// No description provided for @partTooLong.
  ///
  /// In en, this message translates to:
  /// **'Part {number} takes more than 4 hours. Give it less time'**
  String partTooLong(int number);

  /// No description provided for @restTooLong.
  ///
  /// In en, this message translates to:
  /// **'The rest can be 4 hours at most'**
  String get restTooLong;

  /// No description provided for @partRestTooLong.
  ///
  /// In en, this message translates to:
  /// **'The rest after part {number} can be 4 hours at most'**
  String partRestTooLong(int number);

  /// No description provided for @supervisionTooLong.
  ///
  /// In en, this message translates to:
  /// **'It takes more than 12 hours, with the rests. Give it less time'**
  String get supervisionTooLong;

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

  /// No description provided for @taskBank.
  ///
  /// In en, this message translates to:
  /// **'Task bank'**
  String get taskBank;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// The button, for screen readers. The name of a routine
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String deleteNamed(String name);

  /// The name of a routine or a task
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteQuestion(String name);

  /// The button that does not delete a routine or a task, or take a task out
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get keepIt;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @pauseRoutine.
  ///
  /// In en, this message translates to:
  /// **'Pause {routine}'**
  String pauseRoutine(String routine);

  /// Marks the routine that plays
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get playing;

  /// No description provided for @routineNotPlayed.
  ///
  /// In en, this message translates to:
  /// **'The routine was not played'**
  String get routineNotPlayed;

  /// No description provided for @routineNotPaused.
  ///
  /// In en, this message translates to:
  /// **'The routine was not paused'**
  String get routineNotPaused;

  /// No description provided for @tasksNotOpened.
  ///
  /// In en, this message translates to:
  /// **'Your tasks could not be opened. Close the app and open it again.'**
  String get tasksNotOpened;

  /// No description provided for @openingDay.
  ///
  /// In en, this message translates to:
  /// **'Opening your day'**
  String get openingDay;

  /// No description provided for @bossIsQuiet.
  ///
  /// In en, this message translates to:
  /// **'The boss is quiet'**
  String get bossIsQuiet;

  /// No description provided for @bossIsQuietHint.
  ///
  /// In en, this message translates to:
  /// **'He does not like it. Play a routine, and its tasks of the day show up here.'**
  String get bossIsQuietHint;

  /// No description provided for @chooseRoutine.
  ///
  /// In en, this message translates to:
  /// **'Choose a routine'**
  String get chooseRoutine;

  /// The weekday is a number from 1, Monday, to 7, Sunday, which is the last case
  ///
  /// In en, this message translates to:
  /// **'{weekday, select, 1{{routine} has no alerts on Mondays.} 2{{routine} has no alerts on Tuesdays.} 3{{routine} has no alerts on Wednesdays.} 4{{routine} has no alerts on Thursdays.} 5{{routine} has no alerts on Fridays.} 6{{routine} has no alerts on Saturdays.} other{{routine} has no alerts on Sundays.}}'**
  String noAlertsOnDay(String routine, String weekday);

  /// No description provided for @tasksWithoutAlerts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 task will not alert. Open the routine to fix its schedule.} other{{count} tasks will not alert. Open the routine to fix their schedules.}}'**
  String tasksWithoutAlerts(int count);

  /// No description provided for @openRoutine.
  ///
  /// In en, this message translates to:
  /// **'Open {routine}'**
  String openRoutine(String routine);

  /// No description provided for @routinesNotOpened.
  ///
  /// In en, this message translates to:
  /// **'Your routines could not be opened. Close the app and open it again.'**
  String get routinesNotOpened;

  /// No description provided for @openingRoutines.
  ///
  /// In en, this message translates to:
  /// **'Opening your routines'**
  String get openingRoutines;

  /// No description provided for @bossWantsAPlan.
  ///
  /// In en, this message translates to:
  /// **'The boss wants a plan'**
  String get bossWantsAPlan;

  /// No description provided for @bossWantsAPlanHint.
  ///
  /// In en, this message translates to:
  /// **'A routine is a plan for your whole week, made of tasks and when to do them. Make one for work, another for vacation.'**
  String get bossWantsAPlanHint;

  /// No description provided for @createRoutine.
  ///
  /// In en, this message translates to:
  /// **'Create a routine'**
  String get createRoutine;

  /// No description provided for @newRoutine.
  ///
  /// In en, this message translates to:
  /// **'New routine'**
  String get newRoutine;

  /// No description provided for @nameRoutine.
  ///
  /// In en, this message translates to:
  /// **'Name your routine'**
  String get nameRoutine;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @routineNotCreated.
  ///
  /// In en, this message translates to:
  /// **'The routine was not created'**
  String get routineNotCreated;

  /// No description provided for @nameCopy.
  ///
  /// In en, this message translates to:
  /// **'Name the copy'**
  String get nameCopy;

  /// The name suggested for the copy of a routine
  ///
  /// In en, this message translates to:
  /// **'{routine} copy'**
  String copyOf(String routine);

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @duplicateRoutine.
  ///
  /// In en, this message translates to:
  /// **'Duplicate {routine}'**
  String duplicateRoutine(String routine);

  /// No description provided for @routineNotDuplicated.
  ///
  /// In en, this message translates to:
  /// **'The routine was not duplicated'**
  String get routineNotDuplicated;

  /// No description provided for @routineNotDeleted.
  ///
  /// In en, this message translates to:
  /// **'The routine was not deleted'**
  String get routineNotDeleted;

  /// No description provided for @deletingRoutine.
  ///
  /// In en, this message translates to:
  /// **'The plan will be gone. Its tasks stay in your library.'**
  String get deletingRoutine;

  /// No description provided for @importRoutine.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importRoutine;

  /// No description provided for @importQuestion.
  ///
  /// In en, this message translates to:
  /// **'Import \"{name}\"?'**
  String importQuestion(String name);

  /// No description provided for @importSummary.
  ///
  /// In en, this message translates to:
  /// **'{tasks}, {days}.'**
  String importSummary(String tasks, String days);

  /// No description provided for @importAdds.
  ///
  /// In en, this message translates to:
  /// **'It is added as a new routine. Nothing you have changes.'**
  String get importAdds;

  /// No description provided for @importNameTaken.
  ///
  /// In en, this message translates to:
  /// **'You already have a routine with this name.'**
  String get importNameTaken;

  /// No description provided for @routineNotImported.
  ///
  /// In en, this message translates to:
  /// **'The routine was not imported'**
  String get routineNotImported;

  /// No description provided for @fileNotOpened.
  ///
  /// In en, this message translates to:
  /// **'The file could not be opened'**
  String get fileNotOpened;

  /// No description provided for @fileNotUsable.
  ///
  /// In en, this message translates to:
  /// **'This file cannot be imported'**
  String get fileNotUsable;

  /// No description provided for @moreProblems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{And 1 more problem.} other{And {count} more problems.}}'**
  String moreProblems(int count);

  /// No description provided for @issueNotJson.
  ///
  /// In en, this message translates to:
  /// **'It is not a valid JSON file'**
  String get issueNotJson;

  /// No description provided for @issueTooLarge.
  ///
  /// In en, this message translates to:
  /// **'It is larger than 1 MB'**
  String get issueTooLarge;

  /// No description provided for @issueNotARoutine.
  ///
  /// In en, this message translates to:
  /// **'It is not a routine of El Patrón'**
  String get issueNotARoutine;

  /// No description provided for @issueNewerVersion.
  ///
  /// In en, this message translates to:
  /// **'It needs a newer version of the app. Update it and try again'**
  String get issueNewerVersion;

  /// No description provided for @issueMissing.
  ///
  /// In en, this message translates to:
  /// **'It is missing'**
  String get issueMissing;

  /// No description provided for @issueWrongType.
  ///
  /// In en, this message translates to:
  /// **'It has the wrong kind of value'**
  String get issueWrongType;

  /// No description provided for @issueUnknownValue.
  ///
  /// In en, this message translates to:
  /// **'The value, or how it is written, is not valid. Times go as 08:00'**
  String get issueUnknownValue;

  /// No description provided for @issueOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'The number is too low or too high'**
  String get issueOutOfRange;

  /// No description provided for @issueTooLong.
  ///
  /// In en, this message translates to:
  /// **'The text is too long'**
  String get issueTooLong;

  /// No description provided for @issueTooMany.
  ///
  /// In en, this message translates to:
  /// **'There are too many'**
  String get issueTooMany;

  /// No description provided for @issueNotAllowedHere.
  ///
  /// In en, this message translates to:
  /// **'It cannot go here'**
  String get issueNotAllowedHere;

  /// No description provided for @issueBadSchedule.
  ///
  /// In en, this message translates to:
  /// **'The schedule is not valid. Check its days, its hours and how it repeats'**
  String get issueBadSchedule;

  /// No description provided for @issueBadSupervision.
  ///
  /// In en, this message translates to:
  /// **'The times of the supervision are not valid'**
  String get issueBadSupervision;

  /// How many tasks a routine has
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No tasks yet} =1{1 task} other{{count} tasks}}'**
  String taskCount(int count);

  /// How many tasks a routine has, and a sentence about how long it plays
  ///
  /// In en, this message translates to:
  /// **'{tasks}. {duration}'**
  String taskCountAndDuration(String tasks, String duration);

  /// No description provided for @routine.
  ///
  /// In en, this message translates to:
  /// **'Routine'**
  String get routine;

  /// No description provided for @routineNotOpened.
  ///
  /// In en, this message translates to:
  /// **'This routine could not be opened. Close the app and open it again.'**
  String get routineNotOpened;

  /// No description provided for @openingRoutine.
  ///
  /// In en, this message translates to:
  /// **'Opening the routine'**
  String get openingRoutine;

  /// No description provided for @routineDeleted.
  ///
  /// In en, this message translates to:
  /// **'This routine was deleted.'**
  String get routineDeleted;

  /// No description provided for @routineEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned yet'**
  String get routineEmpty;

  /// No description provided for @routineEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add the tasks of your week. A time block, such as Work from 08:00 to 16:00, can have other tasks inside.'**
  String get routineEmptyHint;

  /// No description provided for @addTask.
  ///
  /// In en, this message translates to:
  /// **'Add a task'**
  String get addTask;

  /// No description provided for @playingNotRead.
  ///
  /// In en, this message translates to:
  /// **'What is playing could not be read, so this routine cannot be played or paused. Close the app and open it again.'**
  String get playingNotRead;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// The title of the dialog that asks for the new name
  ///
  /// In en, this message translates to:
  /// **'Rename the routine'**
  String get renameRoutine;

  /// No description provided for @routineNotRenamed.
  ///
  /// In en, this message translates to:
  /// **'The routine was not renamed'**
  String get routineNotRenamed;

  /// No description provided for @blockEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing inside yet. Open another task to place it here.'**
  String get blockEmpty;

  /// No description provided for @noSchedule.
  ///
  /// In en, this message translates to:
  /// **'No schedule'**
  String get noSchedule;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// A title
  ///
  /// In en, this message translates to:
  /// **'{task} in {routine}'**
  String taskInRoutine(String task, String routine);

  /// No description provided for @scheduleNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The schedule was not saved'**
  String get scheduleNotSaved;

  /// No description provided for @scheduleChangesLost.
  ///
  /// In en, this message translates to:
  /// **'Your changes to this schedule will be lost.'**
  String get scheduleChangesLost;

  /// No description provided for @taskNotRead.
  ///
  /// In en, this message translates to:
  /// **'This task could not be read. Your changes are still here.'**
  String get taskNotRead;

  /// No description provided for @taskNotOpened.
  ///
  /// In en, this message translates to:
  /// **'This task could not be opened. Close the app and open it again.'**
  String get taskNotOpened;

  /// No description provided for @openingTask.
  ///
  /// In en, this message translates to:
  /// **'Opening the task'**
  String get openingTask;

  /// No description provided for @taskGone.
  ///
  /// In en, this message translates to:
  /// **'This task is gone. It was deleted, or taken out of the routine.'**
  String get taskGone;

  /// Asks about a changed schedule
  ///
  /// In en, this message translates to:
  /// **'Where does it apply?'**
  String get whereItApplies;

  /// No description provided for @whereItAppliesHint.
  ///
  /// In en, this message translates to:
  /// **'The schedule can change only here, or be the new usual schedule of {task} in every routine that inherits it.'**
  String whereItAppliesHint(String task);

  /// No description provided for @scheduleNeedsBlock.
  ///
  /// In en, this message translates to:
  /// **'The schedule takes its days or hours from {block}, so it only works in this routine.'**
  String scheduleNeedsBlock(String block);

  /// A sentence about the new schedule, after blockInUse
  ///
  /// In en, this message translates to:
  /// **'This one can only apply in this routine.'**
  String get scheduleOnlyHere;

  /// No description provided for @onlyInThisRoutine.
  ///
  /// In en, this message translates to:
  /// **'Only in this routine'**
  String get onlyInThisRoutine;

  /// Where a new usual schedule applies
  ///
  /// In en, this message translates to:
  /// **'Everywhere it is inherited'**
  String get everywhereInherited;

  /// No description provided for @takeOut.
  ///
  /// In en, this message translates to:
  /// **'Take out'**
  String get takeOut;

  /// No description provided for @takeOutOfRoutine.
  ///
  /// In en, this message translates to:
  /// **'Take out of the routine'**
  String get takeOutOfRoutine;

  /// No description provided for @takeOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Take {task} out?'**
  String takeOutQuestion(String task);

  /// No description provided for @takingOut.
  ///
  /// In en, this message translates to:
  /// **'It leaves {routine}, but stays in your library.'**
  String takingOut(String routine);

  /// After takingOut, for a time block
  ///
  /// In en, this message translates to:
  /// **'The tasks inside stay and keep their days and hours.'**
  String get takingOutBlock;

  /// No description provided for @taskNotTakenOut.
  ///
  /// In en, this message translates to:
  /// **'The task was not taken out'**
  String get taskNotTakenOut;

  /// No description provided for @sayWhen.
  ///
  /// In en, this message translates to:
  /// **'Say when {task} happens in this routine.'**
  String sayWhen(String task);

  /// Says which schedule a task follows in a routine
  ///
  /// In en, this message translates to:
  /// **'The usual schedule'**
  String get theUsualSchedule;

  /// No description provided for @theUsualScheduleHint.
  ///
  /// In en, this message translates to:
  /// **'It follows the changes you make to it in other places.'**
  String get theUsualScheduleHint;

  /// No description provided for @newSchedule.
  ///
  /// In en, this message translates to:
  /// **'A new schedule'**
  String get newSchedule;

  /// No description provided for @newScheduleHint.
  ///
  /// In en, this message translates to:
  /// **'Where it applies is asked when you save.'**
  String get newScheduleHint;

  /// No description provided for @onlyInThisRoutineHint.
  ///
  /// In en, this message translates to:
  /// **'It does not follow the usual schedule of the task.'**
  String get onlyInThisRoutineHint;

  /// No description provided for @backToUsualSchedule.
  ///
  /// In en, this message translates to:
  /// **'Go back to the usual schedule'**
  String get backToUsualSchedule;

  /// No description provided for @isABlock.
  ///
  /// In en, this message translates to:
  /// **'A time block. Other tasks of the routine can go inside it.'**
  String get isABlock;

  /// The label of the choice of a time block
  ///
  /// In en, this message translates to:
  /// **'Place in the routine'**
  String get placeInRoutine;

  /// No description provided for @notInABlock.
  ///
  /// In en, this message translates to:
  /// **'Not in a block'**
  String get notInABlock;

  /// No description provided for @alertsOutsideBlock.
  ///
  /// In en, this message translates to:
  /// **'Some alerts fall outside {block}\'s days or hours.'**
  String alertsOutsideBlock(String block);

  /// No description provided for @useDaysAndHoursOf.
  ///
  /// In en, this message translates to:
  /// **'Use {block}\'s days and hours'**
  String useDaysAndHoursOf(String block);

  /// No description provided for @libraryNotOpened.
  ///
  /// In en, this message translates to:
  /// **'Your library could not be opened. Close the app and open it again.'**
  String get libraryNotOpened;

  /// No description provided for @openingLibrary.
  ///
  /// In en, this message translates to:
  /// **'Opening your library'**
  String get openingLibrary;

  /// No description provided for @bossHasNothing.
  ///
  /// In en, this message translates to:
  /// **'The boss has nothing to shout about'**
  String get bossHasNothing;

  /// No description provided for @bossHasNothingHint.
  ///
  /// In en, this message translates to:
  /// **'Give him a task: something you want to do, like going to the gym or studying English. Create your own, or take one from the bank.'**
  String get bossHasNothingHint;

  /// No description provided for @createTask.
  ///
  /// In en, this message translates to:
  /// **'Create a task'**
  String get createTask;

  /// No description provided for @openTaskBank.
  ///
  /// In en, this message translates to:
  /// **'Open the task bank'**
  String get openTaskBank;

  /// No description provided for @newTask.
  ///
  /// In en, this message translates to:
  /// **'New task'**
  String get newTask;

  /// Part of what a task is about, in a list
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{not in a routine yet} =1{in 1 routine} other{in {count} routines}}'**
  String inRoutines(int count);

  /// No description provided for @pickTask.
  ///
  /// In en, this message translates to:
  /// **'Pick a task to change it.'**
  String get pickTask;

  /// No description provided for @taskNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The task was not saved'**
  String get taskNotSaved;

  /// No description provided for @taskNotDeleted.
  ///
  /// In en, this message translates to:
  /// **'The task was not deleted'**
  String get taskNotDeleted;

  /// The count is of the routines that use the task
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{It will be gone from your library.} =1{{task} is used in 1 routine. It will be taken out of it too.} other{{task} is used in {count} routines. It will be taken out of them too.}}'**
  String deletingTask(String task, int count);

  /// No description provided for @bankHint.
  ///
  /// In en, this message translates to:
  /// **'Pick a ready-made task and change what you like.'**
  String get bankHint;

  /// A group of tasks to practice them
  ///
  /// In en, this message translates to:
  /// **'Languages'**
  String get subjectLanguages;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get subjectWork;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Healthy habits'**
  String get subjectHealthyHabits;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get subjectFood;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get subjectHome;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Personal care'**
  String get subjectPersonalCare;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get subjectCalm;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Art and music'**
  String get subjectArtAndMusic;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get subjectMoney;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Family and friends'**
  String get subjectPeople;

  /// A group of tasks of the bank
  ///
  /// In en, this message translates to:
  /// **'Pets and plants'**
  String get subjectPetsAndPlants;

  /// The name of a text field
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// A choice in the list of categories
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allCategories;

  /// What a screen reader says of the list of categories
  ///
  /// In en, this message translates to:
  /// **'Category: {category}'**
  String categoryChosen(String category);

  /// No description provided for @noTaskMatches.
  ///
  /// In en, this message translates to:
  /// **'No task matches your search.'**
  String get noTaskMatches;

  /// No description provided for @showEveryTask.
  ///
  /// In en, this message translates to:
  /// **'Show every task'**
  String get showEveryTask;

  /// No description provided for @yourLibrary.
  ///
  /// In en, this message translates to:
  /// **'Your library'**
  String get yourLibrary;

  /// No description provided for @libraryNotRead.
  ///
  /// In en, this message translates to:
  /// **'Your library could not be opened.'**
  String get libraryNotRead;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your library is empty. Take a task from the bank, or create a new one.'**
  String get libraryEmpty;

  /// A button that starts a supervised task
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// What screen readers say of start
  ///
  /// In en, this message translates to:
  /// **'Start {task}'**
  String startTask(String task);

  /// Before the first part of a supervised task
  ///
  /// In en, this message translates to:
  /// **'Get ready'**
  String get getReady;

  /// No description provided for @partOf.
  ///
  /// In en, this message translates to:
  /// **'Part {number} of {total}'**
  String partOf(int number, int total);

  /// The time between two parts of a supervised task
  ///
  /// In en, this message translates to:
  /// **'Rest'**
  String get rest;

  /// The part that comes, such as "Squats, 10 reps"
  ///
  /// In en, this message translates to:
  /// **'Next: {part}'**
  String nextPart(String part);

  /// A button that ends a part before its time
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get partDone;

  /// No description provided for @skipRest.
  ///
  /// In en, this message translates to:
  /// **'Skip rest'**
  String get skipRest;

  /// No description provided for @addOneMinute.
  ///
  /// In en, this message translates to:
  /// **'+1 minute'**
  String get addOneMinute;

  /// A button that stops the time
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseSupervision;

  /// A button that ends a pause
  ///
  /// In en, this message translates to:
  /// **'Go on'**
  String get goOn;

  /// No description provided for @leaveSupervision.
  ///
  /// In en, this message translates to:
  /// **'Leave the supervision?'**
  String get leaveSupervision;

  /// No description provided for @leavingSupervision.
  ///
  /// In en, this message translates to:
  /// **'Nothing is saved. Next time it starts from the first part.'**
  String get leavingSupervision;

  /// The answer to leaveSupervision that does not leave
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stay;

  /// No description provided for @notificationMissing.
  ///
  /// In en, this message translates to:
  /// **'Without permission there is no notification with the time and the buttons. The supervision goes on all the same, also when you leave the app.'**
  String get notificationMissing;

  /// The end of a supervised task
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get supervisionFinished;

  /// How many parts of a supervised task were done
  ///
  /// In en, this message translates to:
  /// **'{total, plural, =1{{done} of 1 part} other{{done} of {total} parts}}'**
  String partsDoneOf(int done, int total);

  /// Before the time the person was out of it. A fact, not a scolding
  ///
  /// In en, this message translates to:
  /// **'Out of the app'**
  String get outOfTheApp;

  /// El Patrón, funny: a new supervised task is about to begin. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'Put the phone down. I am not going anywhere.'**
  String get bossStart1;

  /// No description provided for @bossStart2.
  ///
  /// In en, this message translates to:
  /// **'I brought a chair and a coffee. This is my favorite show.'**
  String get bossStart2;

  /// No description provided for @bossStart3.
  ///
  /// In en, this message translates to:
  /// **'I cleared my whole afternoon for this. No pressure.'**
  String get bossStart3;

  /// El Patrón, funny: a part begins. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'Go on. I am watching, and I do not blink.'**
  String get bossPart1;

  /// No description provided for @bossPart2.
  ///
  /// In en, this message translates to:
  /// **'Do not look at me. Look at what you are doing.'**
  String get bossPart2;

  /// No description provided for @bossPart3.
  ///
  /// In en, this message translates to:
  /// **'My grandmother does this before breakfast. In heels.'**
  String get bossPart3;

  /// El Patrón, funny: a rest begins. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'Breathe. Today the air is on the house.'**
  String get bossRest1;

  /// No description provided for @bossRest2.
  ///
  /// In en, this message translates to:
  /// **'Rest. I am timing it, not enjoying it.'**
  String get bossRest2;

  /// No description provided for @bossRest3.
  ///
  /// In en, this message translates to:
  /// **'Sit down if you like. The chair also works for me.'**
  String get bossRest3;

  /// El Patrón, funny: the person ended a part in less than a third of its time. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'Done already? My microwave takes longer than that.'**
  String get bossHurry1;

  /// No description provided for @bossHurry2.
  ///
  /// In en, this message translates to:
  /// **'That was fast. Suspiciously fast.'**
  String get bossHurry2;

  /// No description provided for @bossHurry3.
  ///
  /// In en, this message translates to:
  /// **'Finished? I had not even sat down.'**
  String get bossHurry3;

  /// El Patrón, funny: the time of a part ended and the person has not said that it is done. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'Still at it? My coffee went cold, and it blames you.'**
  String get bossInsist1;

  /// No description provided for @bossInsist2.
  ///
  /// In en, this message translates to:
  /// **'Take your time. Well, not that much of it.'**
  String get bossInsist2;

  /// No description provided for @bossInsist3.
  ///
  /// In en, this message translates to:
  /// **'I am still here. I have named the chair.'**
  String get bossInsist3;

  /// El Patrón, funny: the last part ended. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'So what do I do now with my angry speech?'**
  String get bossEnd1;

  /// No description provided for @bossEnd2.
  ///
  /// In en, this message translates to:
  /// **'Well done. If anyone asks, I never said that.'**
  String get bossEnd2;

  /// No description provided for @bossEnd3.
  ///
  /// In en, this message translates to:
  /// **'I am not crying. It is the air conditioning.'**
  String get bossEnd3;

  /// The page that the browser shows after continuing with Google on a PC
  ///
  /// In en, this message translates to:
  /// **'Done. You can go back to El Patrón.'**
  String get browserSignedIn;

  /// The same page, when Google was cancelled or failed
  ///
  /// In en, this message translates to:
  /// **'You are not signed in. Go back to El Patrón to try again.'**
  String get browserNotSignedIn;

  /// Below the name of the app: why it needs an account
  ///
  /// In en, this message translates to:
  /// **'An account keeps your tasks and routines the same on your phone and your PC.'**
  String get signInWhy;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// Between the button of Google and the email with its password
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get orWithEmail;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// A button, while the server answers
  ///
  /// In en, this message translates to:
  /// **'One moment…'**
  String get oneMoment;

  /// No description provided for @forgotYourPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot your password?'**
  String get forgotYourPassword;

  /// Opens the page to create it
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get createAnAccount;

  /// Sends the email and the password of the new account
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// El Patrón, funny: the title of the page to create an account. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'Sign your contract'**
  String get createAccountTitle;

  /// No description provided for @createAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Type your email and choose a password. Then type the code that arrives at that email.'**
  String get createAccountHint;

  /// Below a password that the person chooses
  ///
  /// In en, this message translates to:
  /// **'8 to 72 characters'**
  String get passwordLength;

  /// El Patrón, funny: the title of the page that asks for the code of an email. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'Show me the code'**
  String get codeTitle;

  /// It must not say that the code was sent: an email that has an account gets none
  ///
  /// In en, this message translates to:
  /// **'Type the code that arrives at {email}.'**
  String codeHint(String email);

  /// The one of an email
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code;

  /// Sends the code
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @noCode.
  ///
  /// In en, this message translates to:
  /// **'No code? You may already have an account: sign in with Google or recover your password.'**
  String get noCode;

  /// No description provided for @recoverPassword.
  ///
  /// In en, this message translates to:
  /// **'Recover password'**
  String get recoverPassword;

  /// No description provided for @sendAnotherCode.
  ///
  /// In en, this message translates to:
  /// **'Send another code'**
  String get sendAnotherCode;

  /// No description provided for @anotherCodeIn.
  ///
  /// In en, this message translates to:
  /// **'You can ask for another code in {seconds} s'**
  String anotherCodeIn(int seconds);

  /// It must not say that the code was sent: an email that has an account gets none
  ///
  /// In en, this message translates to:
  /// **'You asked for another code. Only the last one works.'**
  String get anotherCodeAsked;

  /// No description provided for @neverConfirmed.
  ///
  /// In en, this message translates to:
  /// **'This email was never confirmed, so we sent it a new code.'**
  String get neverConfirmed;

  /// El Patrón, funny: the title of the page for who forgot the password. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'It happens to me too'**
  String get forgotTitle;

  /// No description provided for @forgotHint.
  ///
  /// In en, this message translates to:
  /// **'Type your email. If it has an account, a code to choose a new password will arrive.'**
  String get forgotHint;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCode;

  /// El Patrón, funny: the title of the page to choose a new password. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'Do not forget this one'**
  String get newPasswordTitle;

  /// No description provided for @newPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'If {email} has an account, a code will arrive. Type it here and choose a new password.'**
  String newPasswordHint(String email);

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @saveAndSignIn.
  ///
  /// In en, this message translates to:
  /// **'Save and sign in'**
  String get saveAndSignIn;

  /// No description provided for @continueInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Continue in the browser, and come back here when you finish.'**
  String get continueInBrowser;

  /// No description provided for @typeYourPassword.
  ///
  /// In en, this message translates to:
  /// **'Type your password.'**
  String get typeYourPassword;

  /// No description provided for @typeTheCode.
  ///
  /// In en, this message translates to:
  /// **'Type the code from the email.'**
  String get typeTheCode;

  /// When accounts cannot get email codes, so there is no recovery. It must not say which of them
  ///
  /// In en, this message translates to:
  /// **'That email or password is not right. Check both, or continue with Google.'**
  String get wrongPasswordWithoutCodes;

  /// It must not say which of them
  ///
  /// In en, this message translates to:
  /// **'That email or password is not right. Check both, or recover your password.'**
  String get wrongPassword;

  /// When accounts cannot get email codes
  ///
  /// In en, this message translates to:
  /// **'This email was never confirmed. Continue with Google using this email.'**
  String get notConfirmedWithoutCodes;

  /// No description provided for @notConfirmed.
  ///
  /// In en, this message translates to:
  /// **'This email was never confirmed. Type its code, or ask for another.'**
  String get notConfirmed;

  /// No description provided for @wrongCode.
  ///
  /// In en, this message translates to:
  /// **'That code is wrong or no longer works. Check the last email, or ask for another code.'**
  String get wrongCode;

  /// The code was right, but what came after it failed
  ///
  /// In en, this message translates to:
  /// **'Your code was accepted and still works, so no other was sent. Type it again.'**
  String get codeStillWorks;

  /// No description provided for @weakPassword.
  ///
  /// In en, this message translates to:
  /// **'Use a password of 8 to 72 characters.'**
  String get weakPassword;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Check your email. It should look like name@example.com.'**
  String get invalidEmail;

  /// No description provided for @serverNotReached.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. Check your internet and try again.'**
  String get serverNotReached;

  /// No description provided for @tooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes and try again.'**
  String get tooManyAttempts;

  /// No description provided for @googleCancelled.
  ///
  /// In en, this message translates to:
  /// **'You did not finish signing in with Google. Try again, or use your email.'**
  String get googleCancelled;

  /// No description provided for @otherAccount.
  ///
  /// In en, this message translates to:
  /// **'The data on this device belongs to another account. Sign out of that one first.'**
  String get otherAccount;

  /// No description provided for @somethingFailed.
  ///
  /// In en, this message translates to:
  /// **'Something failed. Try again. If it keeps failing, close the app and open it again.'**
  String get somethingFailed;

  /// No description provided for @dataNotOpened.
  ///
  /// In en, this message translates to:
  /// **'Your data could not be opened. Try again, or close the app and open it again.'**
  String get dataNotOpened;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @signInUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Signing in does not work on this device right now. Your data is safe here. Close the app and open it again later.'**
  String get signInUnavailable;

  /// The title of the part of Settings about the account
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @syncedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Synced just now'**
  String get syncedJustNow;

  /// No description provided for @syncedMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{Synced 1 min ago} other{Synced {minutes} min ago}}'**
  String syncedMinutesAgo(int minutes);

  /// No description provided for @syncedHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, =1{Synced 1 hour ago} other{Synced {hours} hours ago}}'**
  String syncedHoursAgo(int hours);

  /// No description provided for @syncedDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{Synced 1 day ago} other{Synced {days} days ago}}'**
  String syncedDaysAgo(int days);

  /// No description provided for @notSyncedYet.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get notSyncedYet;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncing;

  /// The count is of the changes that wait on this device
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Waiting for internet} =1{Waiting for internet, 1 change to send} other{Waiting for internet, {count} changes to send}}'**
  String waitingForInternet(int count);

  /// No description provided for @signInAgainToSync.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to sync'**
  String get signInAgainToSync;

  /// No description provided for @sessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Your session ended. Your data stays here, and your changes wait on this device.'**
  String get sessionEnded;

  /// The server no longer takes the data of this version
  ///
  /// In en, this message translates to:
  /// **'Update the app to sync'**
  String get updateAppToSync;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'The sync failed. It tries again by itself.'**
  String get syncFailed;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// The server could not start on this device
  ///
  /// In en, this message translates to:
  /// **'Sync is off on this device until the app opens again. Your data stays here.'**
  String get syncOff;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @signOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutQuestion;

  /// No description provided for @signingOut.
  ///
  /// In en, this message translates to:
  /// **'The data of your account will be deleted from this device. It stays in your account, and your other devices stay signed in. Language, style, colors and appearance stay.'**
  String get signingOut;

  /// No description provided for @changesWouldBeLost.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change could not be sent, and it would be lost.} other{{count} changes could not be sent, and they would be lost.}}'**
  String changesWouldBeLost(int count);

  /// No description provided for @staySignedIn.
  ///
  /// In en, this message translates to:
  /// **'Stay signed in'**
  String get staySignedIn;

  /// No description provided for @notSignedOut.
  ///
  /// In en, this message translates to:
  /// **'You were not signed out'**
  String get notSignedOut;

  /// No description provided for @deleteAccountQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountQuestion;

  /// No description provided for @deletingAccount.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone. Your account and its data will be deleted from the server and from this device. Your other devices keep their copy until they sign out.'**
  String get deletingAccount;

  /// No description provided for @removeGoogleAccess.
  ///
  /// In en, this message translates to:
  /// **'If you signed in with Google, you can also take away the access of El Patrón in your Google Account, under Security, in your connections to third-party apps.'**
  String get removeGoogleAccess;

  /// No description provided for @typeEmailToDelete.
  ///
  /// In en, this message translates to:
  /// **'Type {email} to confirm'**
  String typeEmailToDelete(String email);

  /// No description provided for @accountNotDeleted.
  ///
  /// In en, this message translates to:
  /// **'The account was not deleted'**
  String get accountNotDeleted;

  /// Opens the schedule of a task without days or hours
  ///
  /// In en, this message translates to:
  /// **'Choose when'**
  String get chooseWhen;

  /// The routines are a list of names
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{After a sync, 1 task in {routines} was left without days or hours. It will not alert until you choose when.} other{After a sync, {count} tasks in {routines} were left without days or hours. They will not alert until you choose when.}}'**
  String leftWithoutWhen(int count, String routines);

  /// Closes a notice
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @deletedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Deleted on another device'**
  String get deletedElsewhere;

  /// No description provided for @taskDeletedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'{task} was deleted on another device. You can save what you typed as a new task, which will not be in the routines that {task} was in.'**
  String taskDeletedElsewhere(String task);

  /// No description provided for @takenOutElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Taken out on another device'**
  String get takenOutElsewhere;

  /// No description provided for @entryTakenOutElsewhere.
  ///
  /// In en, this message translates to:
  /// **'{task} was taken out of {routine} on another device. You can add it again with what you chose here.'**
  String entryTakenOutElsewhere(String task, String routine);

  /// No description provided for @saveAsNew.
  ///
  /// In en, this message translates to:
  /// **'Save as new'**
  String get saveAsNew;

  /// No description provided for @style.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get style;

  /// No description provided for @mainColor.
  ///
  /// In en, this message translates to:
  /// **'Main color'**
  String get mainColor;

  /// No description provided for @buttonColor.
  ///
  /// In en, this message translates to:
  /// **'Button color'**
  String get buttonColor;

  /// No description provided for @styleComic.
  ///
  /// In en, this message translates to:
  /// **'Comic'**
  String get styleComic;

  /// No description provided for @stylePixel.
  ///
  /// In en, this message translates to:
  /// **'Pixel art'**
  String get stylePixel;

  /// No description provided for @styleNeon.
  ///
  /// In en, this message translates to:
  /// **'Neon'**
  String get styleNeon;

  /// No description provided for @styleElegant.
  ///
  /// In en, this message translates to:
  /// **'Elegant'**
  String get styleElegant;

  /// No description provided for @originalColor.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get originalColor;

  /// No description provided for @colorRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get colorRed;

  /// No description provided for @colorOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get colorOrange;

  /// No description provided for @colorYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get colorYellow;

  /// No description provided for @colorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colorGreen;

  /// No description provided for @colorTurquoise.
  ///
  /// In en, this message translates to:
  /// **'Turquoise'**
  String get colorTurquoise;

  /// No description provided for @colorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get colorBlue;

  /// No description provided for @colorPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get colorPurple;

  /// No description provided for @colorPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get colorPink;

  /// No description provided for @colorGray.
  ///
  /// In en, this message translates to:
  /// **'Gray'**
  String get colorGray;

  /// No description provided for @styleNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The style was not saved'**
  String get styleNotSaved;

  /// No description provided for @colorNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The color was not saved'**
  String get colorNotSaved;

  /// The label of the choice of how a task alerts
  ///
  /// In en, this message translates to:
  /// **'How it alerts'**
  String get howItAlerts;

  /// A way to alert: a screen over everything
  ///
  /// In en, this message translates to:
  /// **'Cover the screen'**
  String get coverTheScreen;

  /// A way to alert: a normal notification
  ///
  /// In en, this message translates to:
  /// **'Notification'**
  String get alertAsNotification;

  /// The button and title of the list of how each task of a routine alerts, and the title of the part of Settings about alerts
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alerts;

  /// The button of a full-screen alert that says the task is being started
  ///
  /// In en, this message translates to:
  /// **'Yes, patrón'**
  String get alertStart;

  /// A button that brings the alert back later
  ///
  /// In en, this message translates to:
  /// **'In 5 minutes'**
  String get alertSnooze;

  /// A button that closes the alert, only this time
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get alertSkip;

  /// The warning before a task: how long is left
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =0{It is time} =1{In 1 minute} other{In {minutes} minutes}}'**
  String alertIn(int minutes);

  /// The alert at the start of a block of the day
  ///
  /// In en, this message translates to:
  /// **'Starting now'**
  String get alertBlockStarts;

  /// El Patrón, funny: a task is due. Written for each language, not translated
  ///
  /// In en, this message translates to:
  /// **'It is time. I can wait. I just do it very loudly.'**
  String get bossAlert1;

  /// No description provided for @bossAlert2.
  ///
  /// In en, this message translates to:
  /// **'I checked the clock twice. It is on my side.'**
  String get bossAlert2;

  /// No description provided for @bossAlert3.
  ///
  /// In en, this message translates to:
  /// **'Up. I put my hat on, so this is official.'**
  String get bossAlert3;

  /// What touching a notification does: it opens the app
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openTheApp;

  /// The title of the notification of the first time that the window is closed and the app goes on
  ///
  /// In en, this message translates to:
  /// **'El Patrón is still here'**
  String get stillHere;

  /// No description provided for @stillHereDetail.
  ///
  /// In en, this message translates to:
  /// **'Your alerts arrive with the window closed. To quit, open the app and go to Settings.'**
  String get stillHereDetail;

  /// The label of the choice that turns alerts on or off
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get alertsOnThisDevice;

  /// A choice: alerts are on
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get alertsOn;

  /// A choice: alerts are off
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get alertsOff;

  /// No description provided for @alertsNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Turning alerts on or off was not saved'**
  String get alertsNotSaved;

  /// A button that shows a trial alert a little later
  ///
  /// In en, this message translates to:
  /// **'Try it in 10 seconds'**
  String get tryAlert;

  /// The same button while the trial alert has not appeared yet
  ///
  /// In en, this message translates to:
  /// **'It is coming…'**
  String get tryAlertComing;

  /// The title of a trial alert
  ///
  /// In en, this message translates to:
  /// **'Trial alert'**
  String get trialTitle;

  /// The message of a trial alert
  ///
  /// In en, this message translates to:
  /// **'This is only a trial. Answer it with any button.'**
  String get trialMessage;

  /// Why a trial alert did not come
  ///
  /// In en, this message translates to:
  /// **'The alert could not be shown.'**
  String get trialNotShown;

  /// Why a trial could not be shown
  ///
  /// In en, this message translates to:
  /// **'An alert is already showing.'**
  String get alertAlreadyShowing;

  /// Linux: after a trial alert that made no sound. The names are those of the packages to install
  ///
  /// In en, this message translates to:
  /// **'The sound could not play. Install gstreamer1.0-plugins-good (gst-plugins-good on Arch and CachyOS), then quit El Patrón and open it again.'**
  String get trialSilent;

  /// Linux: the label of the choice to open the app when the person logs in to the computer
  ///
  /// In en, this message translates to:
  /// **'Start with the session'**
  String get startWithSession;

  /// A choice
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// A choice
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @autostartNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Starting with the session was not saved'**
  String get autostartNotSaved;

  /// Linux: what closing and quitting do while alerts are on
  ///
  /// In en, this message translates to:
  /// **'El Patrón goes on when you close its window. Once you quit it, there are no alerts.'**
  String get appGoesOn;

  /// Linux: a button that ends the app
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get quitApp;

  /// Android: a missing permission
  ///
  /// In en, this message translates to:
  /// **'Notifications are not allowed.'**
  String get permissionNotifications;

  /// Android: a missing permission
  ///
  /// In en, this message translates to:
  /// **'Alerts are not allowed to cover the screen.'**
  String get permissionFullScreen;

  /// Android: a missing permission
  ///
  /// In en, this message translates to:
  /// **'El Patrón is not allowed to show over other apps.'**
  String get permissionOverlay;

  /// Android: a missing permission
  ///
  /// In en, this message translates to:
  /// **'The battery saver can stop alerts.'**
  String get permissionBattery;

  /// Android: a missing permission
  ///
  /// In en, this message translates to:
  /// **'Alarms at an exact time are not allowed.'**
  String get permissionExactAlarms;

  /// Android: a button that opens where a missing permission is allowed
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get fixPermission;

  /// No description provided for @permissionNotOpened.
  ///
  /// In en, this message translates to:
  /// **'The settings of the system did not open'**
  String get permissionNotOpened;

  /// Android: settings of Xiaomi phones that the person has to check by hand
  ///
  /// In en, this message translates to:
  /// **'On a Xiaomi, check also what no app can: autostart, battery without restrictions, lock screen and windows from the background.'**
  String get xiaomiSteps;

  /// A notice in Today
  ///
  /// In en, this message translates to:
  /// **'Alerts are off on this device.'**
  String get alertsAreOff;

  /// A notice in Today
  ///
  /// In en, this message translates to:
  /// **'Alerts can fail: a permission is missing.'**
  String get alertsCanFail;

  /// Linux: a notice in Today and in Settings, while the desktop has nothing that shows notifications
  ///
  /// In en, this message translates to:
  /// **'Alerts can fail: this PC does not show notifications.'**
  String get alertsCannotNotify;

  /// A button that goes to the Settings section
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// Android: a kind of notification, in the settings of the system
  ///
  /// In en, this message translates to:
  /// **'Alerts that cover the screen'**
  String get alertsChannel;

  /// Android: a kind of notification, in the settings of the system. An alert that was left without answering
  ///
  /// In en, this message translates to:
  /// **'Alerts that come back, silent'**
  String get alertsAgainChannel;

  /// Android: a kind of notification, in the settings of the system
  ///
  /// In en, this message translates to:
  /// **'Alerts as a notification'**
  String get noticesChannel;

  /// Android: a notification when the app was not opened for 12 days
  ///
  /// In en, this message translates to:
  /// **'Your alerts run out in 2 days'**
  String get renewTitle;

  /// No description provided for @renewMessage.
  ///
  /// In en, this message translates to:
  /// **'Open El Patrón and they go on.'**
  String get renewMessage;

  /// Screen readers read it: where the person is in the introduction
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {count}'**
  String stepOf(int step, int count);

  /// A button that goes from the introduction to the account
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipSteps;

  /// A button that asks the system for a permission
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allow;

  /// Beside a permission that was given
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get allowed;

  /// In the introduction, when no permission is missing
  ///
  /// In en, this message translates to:
  /// **'All set here.'**
  String get nothingToAllow;

  /// El Patrón says it, in the introduction
  ///
  /// In en, this message translates to:
  /// **'I could not check the permissions. You will find them later in Settings.'**
  String get permissionsNotRead;

  /// The name of a permission
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get allowNotifications;

  /// El Patrón says why he needs notifications
  ///
  /// In en, this message translates to:
  /// **'So that I can tell you on time.'**
  String get whyNotifications;

  /// The name of a permission
  ///
  /// In en, this message translates to:
  /// **'Cover the screen'**
  String get allowFullScreen;

  /// El Patrón says why he needs to cover the screen
  ///
  /// In en, this message translates to:
  /// **'So that you cannot pretend you did not see it.'**
  String get whyFullScreen;

  /// The name of a permission
  ///
  /// In en, this message translates to:
  /// **'Show over other apps'**
  String get allowOverlay;

  /// El Patrón says why he needs to show over other apps
  ///
  /// In en, this message translates to:
  /// **'So that I show up even when you are busy with something else.'**
  String get whyOverlay;

  /// The name of a permission: that saving battery does not stop the app
  ///
  /// In en, this message translates to:
  /// **'Battery without limits'**
  String get allowBattery;

  /// El Patrón says why saving battery must not stop him
  ///
  /// In en, this message translates to:
  /// **'So that saving battery does not put me to sleep.'**
  String get whyBattery;

  /// The name of a permission
  ///
  /// In en, this message translates to:
  /// **'Alarms at the exact time'**
  String get allowExactAlarms;

  /// El Patrón says why he needs exact alarms
  ///
  /// In en, this message translates to:
  /// **'So that I am on time, not more or less.'**
  String get whyExactAlarms;

  /// A button that goes to the next step of the introduction
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// The first step of the introduction
  ///
  /// In en, this message translates to:
  /// **'I am El Patrón'**
  String get welcomeTitle;

  /// El Patrón introduces himself
  ///
  /// In en, this message translates to:
  /// **'You say what you want to achieve. I make sure you do not forget it.'**
  String get welcomeWhy;

  /// The second step of the introduction: what the app does
  ///
  /// In en, this message translates to:
  /// **'How we work'**
  String get welcomeWorkTitle;

  /// What the app does
  ///
  /// In en, this message translates to:
  /// **'You build your routine: which tasks, and at what time.'**
  String get welcomeRoutine;

  /// What the app does, where it alerts
  ///
  /// In en, this message translates to:
  /// **'I tell you when it is time, even if you are busy with something else.'**
  String get welcomeAlerts;

  /// What the app does, where it does not alert yet
  ///
  /// In en, this message translates to:
  /// **'You see the plan of your day, task by task.'**
  String get welcomePlan;

  /// What the app does
  ///
  /// In en, this message translates to:
  /// **'I watch you while you do it. Without blinking.'**
  String get welcomeSupervision;

  /// The step of the introduction with the permissions, or with starting with the session
  ///
  /// In en, this message translates to:
  /// **'Let me do my job'**
  String get welcomeDeviceTitle;

  /// El Patrón says why he wants to start with the session
  ///
  /// In en, this message translates to:
  /// **'So that I can tell you things from the moment you turn on the PC.'**
  String get whyStartWithSession;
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
