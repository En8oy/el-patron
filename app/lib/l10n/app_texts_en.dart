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

  @override
  String listWithAnd(String items, String last) {
    return '$items and $last';
  }

  @override
  String listWithAndBeforeI(String items, String last) {
    return '$items and $last';
  }

  @override
  String get back => 'Back';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get play => 'Play';

  @override
  String get name => 'Name';

  @override
  String get leaveWithoutSaving => 'Leave without saving?';

  @override
  String get leave => 'Leave';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get giveItAName => 'Give it a name';

  @override
  String get nothingIsLost => 'Nothing is lost. Try again.';

  @override
  String get routineGone => 'This routine no longer exists.';

  @override
  String get mondayShort => 'Mo';

  @override
  String get tuesdayShort => 'Tu';

  @override
  String get wednesdayShort => 'We';

  @override
  String get thursdayShort => 'Th';

  @override
  String get fridayShort => 'Fr';

  @override
  String get saturdayShort => 'Sa';

  @override
  String get sundayShort => 'Su';

  @override
  String get chooseADay => 'Choose a day';

  @override
  String get previousMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String get noTimesYet => 'no times yet';

  @override
  String atTimes(String times) {
    return 'at $times';
  }

  @override
  String everyHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $count hours',
      one: 'every hour',
    );
    return '$_temp0';
  }

  @override
  String everyMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $count minutes',
      one: 'every minute',
    );
    return '$_temp0';
  }

  @override
  String timesADay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times a day',
      one: 'once a day',
    );
    return '$_temp0';
  }

  @override
  String hoursFromTo(String from, String to) {
    return '$from to $to';
  }

  @override
  String get everyDay => 'every day';

  @override
  String daysFromTo(String first, String last) {
    return '$first to $last';
  }

  @override
  String get noUsualSchedule => 'no usual schedule';

  @override
  String goalMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String goalRepetitions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count repetitions',
      one: '1 repetition',
    );
    return '$_temp0';
  }

  @override
  String routinePlays(String routine) {
    return '$routine is playing';
  }

  @override
  String routinePlaysUntil(String routine, String day) {
    return '$routine is playing until $day';
  }

  @override
  String get thenNoRoutine => 'Then no routine plays.';

  @override
  String get thenItKeepsPlaying => 'Then it keeps playing.';

  @override
  String thenRoutineReturns(String routine) {
    return 'Then $routine returns.';
  }

  @override
  String get untilYouChangeIt => 'Until you change it.';

  @override
  String untilDay(String day, String afterwards) {
    return 'Until $day. $afterwards';
  }

  @override
  String deletingPlaying(String routine) {
    return '$routine is playing. Without it, no routine plays.';
  }

  @override
  String deletingPlayingUntil(String routine, String day, String next) {
    return '$routine is playing. Without it, no routine plays until the end of $day. Then $next returns.';
  }

  @override
  String playRoutine(String routine) {
    return 'Play $routine';
  }

  @override
  String get howLong => 'How long?';

  @override
  String get untilIChangeIt => 'Until I change it';

  @override
  String get untilIChangeItHint => 'Pause it or play another one at any time.';

  @override
  String get untilADay => 'Until a day I choose';

  @override
  String get untilADayHint => 'After it, what played before returns.';

  @override
  String get lastDay => 'Last day';

  @override
  String get chooseLastDay => 'Choose the last day';

  @override
  String get dayIsOver => 'That day is over. Choose another';

  @override
  String get alertPassed => 'Passed';

  @override
  String get alertNext => 'Next';

  @override
  String blockInUse(String task, String routines) {
    return '$task has tasks inside in $routines. Its usual schedule must stay a time block until they are taken out.';
  }

  @override
  String blockInsideBlock(String block) {
    return 'A time block cannot go inside another. Take it out of $block.';
  }

  @override
  String noLongerABlock(String block) {
    return '$block is not a time block any more. Make it one again, or take this task out of it.';
  }

  @override
  String get mustBeABlock =>
      'It has tasks inside, so it must be a time block. Take them out first to change that.';

  @override
  String get taskWithoutSchedule => 'It has no schedule. Open it and set one.';

  @override
  String willNotAlert(String reason) {
    return 'It will not alert. $reason';
  }

  @override
  String get chooseDays => 'Choose at least one day';

  @override
  String get addTimes => 'Add at least one time';

  @override
  String get setBothTimes => 'Set both the start and the end time';

  @override
  String get endBeforeStart =>
      'The end must be later than the start, on the same day';

  @override
  String get alertsTooClose =>
      'Alerts must be at least 5 minutes apart. Spread them out or set fewer';

  @override
  String get days => 'Days';

  @override
  String get reminderMinutes => 'Reminder, minutes before';

  @override
  String get reminderHint => 'Leave it empty for no reminder';

  @override
  String sameHoursAsBlock(String from, String to) {
    return 'Same hours as the block, $from to $to';
  }

  @override
  String get useBlockHours => 'Use the block\'s hours';

  @override
  String sameDaysAsBlock(String days) {
    return 'Same days as the block: $days';
  }

  @override
  String get useBlockDays => 'Use the block\'s days';

  @override
  String alertsPerDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alerts a day',
      one: '1 alert a day',
    );
    return '$_temp0';
  }

  @override
  String get howOften => 'How often';

  @override
  String howOftenChosen(String frequency) {
    return 'How often: $frequency';
  }

  @override
  String get frequencyExactTimes => 'Exact times';

  @override
  String get frequencyEvery => 'Every';

  @override
  String get frequencyTimesADay => 'Times a day';

  @override
  String get frequencyBlock => 'Time block';

  @override
  String get minutesBetweenAlerts => 'Minutes between alerts';

  @override
  String get alertsADayLabel => 'Alerts a day';

  @override
  String get windowStart => 'From';

  @override
  String get windowEnd => 'To';

  @override
  String timeNumber(int number) {
    return 'Time $number';
  }

  @override
  String removeTime(int number) {
    return 'Remove time $number';
  }

  @override
  String get addTime => 'Add a time';

  @override
  String hourOf(String time) {
    return '$time, hour';
  }

  @override
  String minuteOf(String time) {
    return '$time, minute';
  }

  @override
  String get taskChangesLost => 'Your changes to this task will be lost.';

  @override
  String get giveTaskAName => 'Give the task a name';

  @override
  String get setAmount => 'Set a number greater than zero';

  @override
  String get taskType => 'Type';

  @override
  String get typeStudy => 'Study';

  @override
  String get typeExercise => 'Exercise';

  @override
  String get typeOther => 'Other';

  @override
  String get goal => 'Goal';

  @override
  String get goalNone => 'None';

  @override
  String get goalInMinutes => 'Minutes';

  @override
  String get goalInRepetitions => 'Repetitions';

  @override
  String get minutesEachTime => 'Minutes each time';

  @override
  String get repetitionsEachTime => 'Repetitions each time';

  @override
  String get whenYouFinish => 'When you finish';

  @override
  String get requiredNote => 'Write a note';

  @override
  String get requiredNoteHint => 'You write what you did. No note, no finish.';

  @override
  String get optionalNote => 'Note if you want';

  @override
  String get optionalNoteHint => 'You can write a note, or finish without one.';

  @override
  String get confirmQuantity => 'Confirm how much';

  @override
  String get confirmQuantityHint =>
      'You say how much you did. You can add a note if you want.';

  @override
  String get bossMessages => 'Messages from the boss';

  @override
  String get bossMessagesHint => 'What he shouts when it is time.';

  @override
  String messageNumber(int number) {
    return 'Message $number';
  }

  @override
  String removeMessage(int number) {
    return 'Remove message $number';
  }

  @override
  String get addMessage => 'Add a message';

  @override
  String get steps => 'Steps';

  @override
  String get stepsHint => 'The parts of the task, such as each exercise.';

  @override
  String stepNumber(int number) {
    return 'Step $number';
  }

  @override
  String removeStep(int number) {
    return 'Remove step $number';
  }

  @override
  String get addStep => 'Add a step';

  @override
  String get usualSchedule => 'Usual schedule';

  @override
  String get usualScheduleHint =>
      'When it happens, unless a routine says otherwise.';

  @override
  String get routinesKeepSchedule =>
      'Routines that already use the schedule keep it.';

  @override
  String get removeUsualSchedule => 'Remove the usual schedule';

  @override
  String get addUsualSchedule => 'Add a usual schedule';

  @override
  String get deleteTask => 'Delete task';
}
