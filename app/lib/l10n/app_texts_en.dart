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
  String get appearance => 'Appearance';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get appearanceNotSaved => 'The appearance was not saved';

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
  String get close => 'Close';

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
  String dayOfThisYear(DateTime day) {
    final intl.DateFormat dayDateFormat = intl.DateFormat.MMMMEEEEd(localeName);
    final String dayString = dayDateFormat.format(day);

    return '$dayString';
  }

  @override
  String dayOfAnotherYear(DateTime day) {
    final intl.DateFormat dayDateFormat = intl.DateFormat.yMMMMEEEEd(
      localeName,
    );
    final String dayString = dayDateFormat.format(day);

    return '$dayString';
  }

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
  String get howYouDoIt => 'How you do it';

  @override
  String get simpleTask => 'Simple';

  @override
  String get simpleTaskHint =>
      'A goal and a list of steps, with nobody behind you.';

  @override
  String get supervisedTask => 'Supervised by El Patrón';

  @override
  String get supervisedTaskHint =>
      'He leads you part by part, with the rests. For when you really mean to do it.';

  @override
  String get totalTime => 'Total time';

  @override
  String get totalTimeHint =>
      'It includes the rests. It is shared out between the parts without a time of their own.';

  @override
  String get restAfterEachPart => 'Rest after each part';

  @override
  String get restAfterEachPartHint => 'There is none after the last one.';

  @override
  String get parts => 'Parts';

  @override
  String partNumber(int number) {
    return 'Part $number';
  }

  @override
  String nameOfPart(int number) {
    return 'Name of part $number';
  }

  @override
  String get repetitions => 'Repetitions';

  @override
  String repetitionsOfPart(int number) {
    return 'Repetitions of part $number';
  }

  @override
  String get timeOfItsOwn => 'Time of its own';

  @override
  String timeOfItsOwnPart(int number) {
    return 'Time of its own, part $number';
  }

  @override
  String timeOfPart(int number) {
    return 'Time of part $number';
  }

  @override
  String restAfterPart(int number) {
    return 'Rest after part $number';
  }

  @override
  String get ownTimeHint =>
      'Left empty, it takes a share of the total time and the same rest as the others.';

  @override
  String movePartUp(int number) {
    return 'Move part $number up';
  }

  @override
  String movePartDown(int number) {
    return 'Move part $number down';
  }

  @override
  String duplicatePart(int number) {
    return 'Duplicate part $number';
  }

  @override
  String removePart(int number) {
    return 'Remove part $number';
  }

  @override
  String get addPart => 'Add a part';

  @override
  String inTotal(String summary) {
    return 'In total: $summary';
  }

  @override
  String get whenPartTimeEnds => 'When the time of a part ends';

  @override
  String get moveOn => 'Move on';

  @override
  String get waitForMe => 'Wait for me';

  @override
  String get hoursUnit => 'h';

  @override
  String get minutesUnit => 'min';

  @override
  String get secondsUnit => 's';

  @override
  String minutesOf(String duration) {
    return '$duration, minutes';
  }

  @override
  String secondsOf(String duration) {
    return '$duration, seconds';
  }

  @override
  String partCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count parts',
      one: '1 part',
    );
    return '$_temp0';
  }

  @override
  String shortRepetitions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reps',
      one: '1 rep',
    );
    return '$_temp0';
  }

  @override
  String get partsMissing => 'Add at least one part';

  @override
  String get tooManyParts => 'There can be 50 parts at most. Remove some';

  @override
  String partNameless(int number) {
    return 'Give part $number a name or repetitions';
  }

  @override
  String partBadRepetitions(int number) {
    return 'Part $number can have from 1 to 10,000 repetitions';
  }

  @override
  String partWithoutTime(int number) {
    return 'Part $number has no time. Set the total time, or a time of its own';
  }

  @override
  String partTooShort(int number) {
    return 'Part $number gets less than 5 seconds. Give it more time';
  }

  @override
  String partTooLong(int number) {
    return 'Part $number takes more than 4 hours. Give it less time';
  }

  @override
  String get restTooLong => 'The rest can be 4 hours at most';

  @override
  String partRestTooLong(int number) {
    return 'The rest after part $number can be 4 hours at most';
  }

  @override
  String get supervisionTooLong =>
      'It takes more than 12 hours, with the rests. Give it less time';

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

  @override
  String get taskBank => 'Task bank';

  @override
  String get delete => 'Delete';

  @override
  String deleteNamed(String name) {
    return 'Delete $name';
  }

  @override
  String deleteQuestion(String name) {
    return 'Delete $name?';
  }

  @override
  String get keepIt => 'Keep it';

  @override
  String get pause => 'Pause';

  @override
  String pauseRoutine(String routine) {
    return 'Pause $routine';
  }

  @override
  String get playing => 'Playing';

  @override
  String get routineNotPlayed => 'The routine was not played';

  @override
  String get routineNotPaused => 'The routine was not paused';

  @override
  String get tasksNotOpened =>
      'Your tasks could not be opened. Close the app and open it again.';

  @override
  String get openingDay => 'Opening your day';

  @override
  String get bossIsQuiet => 'The boss is quiet';

  @override
  String get bossIsQuietHint =>
      'He does not like it. Play a routine, and its tasks of the day show up here.';

  @override
  String get chooseRoutine => 'Choose a routine';

  @override
  String noAlertsOnDay(String routine, String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': '$routine has no alerts on Mondays.',
      '2': '$routine has no alerts on Tuesdays.',
      '3': '$routine has no alerts on Wednesdays.',
      '4': '$routine has no alerts on Thursdays.',
      '5': '$routine has no alerts on Fridays.',
      '6': '$routine has no alerts on Saturdays.',
      'other': '$routine has no alerts on Sundays.',
    });
    return '$_temp0';
  }

  @override
  String tasksWithoutAlerts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count tasks will not alert. Open the routine to fix their schedules.',
      one: '1 task will not alert. Open the routine to fix its schedule.',
    );
    return '$_temp0';
  }

  @override
  String openRoutine(String routine) {
    return 'Open $routine';
  }

  @override
  String get routinesNotOpened =>
      'Your routines could not be opened. Close the app and open it again.';

  @override
  String get openingRoutines => 'Opening your routines';

  @override
  String get bossWantsAPlan => 'The boss wants a plan';

  @override
  String get bossWantsAPlanHint =>
      'A routine is a plan for your whole week, made of tasks and when to do them. Make one for work, another for vacation.';

  @override
  String get createRoutine => 'Create a routine';

  @override
  String get newRoutine => 'New routine';

  @override
  String get nameRoutine => 'Name your routine';

  @override
  String get create => 'Create';

  @override
  String get routineNotCreated => 'The routine was not created';

  @override
  String get nameCopy => 'Name the copy';

  @override
  String copyOf(String routine) {
    return '$routine copy';
  }

  @override
  String get duplicate => 'Duplicate';

  @override
  String duplicateRoutine(String routine) {
    return 'Duplicate $routine';
  }

  @override
  String get routineNotDuplicated => 'The routine was not duplicated';

  @override
  String get routineNotDeleted => 'The routine was not deleted';

  @override
  String get deletingRoutine =>
      'The plan will be gone. Its tasks stay in your library.';

  @override
  String get importRoutine => 'Import';

  @override
  String importQuestion(String name) {
    return 'Import \"$name\"?';
  }

  @override
  String importSummary(String tasks, String days) {
    return '$tasks, $days.';
  }

  @override
  String get importAdds =>
      'It is added as a new routine. Nothing you have changes.';

  @override
  String get importNameTaken => 'You already have a routine with this name.';

  @override
  String get routineNotImported => 'The routine was not imported';

  @override
  String get fileNotOpened => 'The file could not be opened';

  @override
  String get fileNotUsable => 'This file cannot be imported';

  @override
  String moreProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'And $count more problems.',
      one: 'And 1 more problem.',
    );
    return '$_temp0';
  }

  @override
  String get issueNotJson => 'It is not a valid JSON file';

  @override
  String get issueTooLarge => 'It is larger than 1 MB';

  @override
  String get issueNotARoutine => 'It is not a routine of El Patrón';

  @override
  String get issueNewerVersion =>
      'It needs a newer version of the app. Update it and try again';

  @override
  String get issueMissing => 'It is missing';

  @override
  String get issueWrongType => 'It has the wrong kind of value';

  @override
  String get issueUnknownValue =>
      'The value, or how it is written, is not valid. Times go as 08:00';

  @override
  String get issueOutOfRange => 'The number is too low or too high';

  @override
  String get issueTooLong => 'The text is too long';

  @override
  String get issueTooMany => 'There are too many';

  @override
  String get issueNotAllowedHere => 'It cannot go here';

  @override
  String get issueBadSchedule =>
      'The schedule is not valid. Check its days, its hours and how it repeats';

  @override
  String get issueBadSupervision =>
      'The times of the supervision are not valid';

  @override
  String taskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
      zero: 'No tasks yet',
    );
    return '$_temp0';
  }

  @override
  String taskCountAndDuration(String tasks, String duration) {
    return '$tasks. $duration';
  }

  @override
  String get routine => 'Routine';

  @override
  String get routineNotOpened =>
      'This routine could not be opened. Close the app and open it again.';

  @override
  String get openingRoutine => 'Opening the routine';

  @override
  String get routineDeleted => 'This routine was deleted.';

  @override
  String get routineEmpty => 'Nothing planned yet';

  @override
  String get routineEmptyHint =>
      'Add the tasks of your week. A time block, such as Work from 08:00 to 16:00, can have other tasks inside.';

  @override
  String get addTask => 'Add a task';

  @override
  String get playingNotRead =>
      'What is playing could not be read, so this routine cannot be played or paused. Close the app and open it again.';

  @override
  String get rename => 'Rename';

  @override
  String get renameRoutine => 'Rename the routine';

  @override
  String get routineNotRenamed => 'The routine was not renamed';

  @override
  String get blockEmpty =>
      'Nothing inside yet. Open another task to place it here.';

  @override
  String get noSchedule => 'No schedule';

  @override
  String get schedule => 'Schedule';

  @override
  String taskInRoutine(String task, String routine) {
    return '$task in $routine';
  }

  @override
  String get scheduleNotSaved => 'The schedule was not saved';

  @override
  String get scheduleChangesLost =>
      'Your changes to this schedule will be lost.';

  @override
  String get taskNotRead =>
      'This task could not be read. Your changes are still here.';

  @override
  String get taskNotOpened =>
      'This task could not be opened. Close the app and open it again.';

  @override
  String get openingTask => 'Opening the task';

  @override
  String get taskGone =>
      'This task is gone. It was deleted, or taken out of the routine.';

  @override
  String get whereItApplies => 'Where does it apply?';

  @override
  String whereItAppliesHint(String task) {
    return 'The schedule can change only here, or be the new usual schedule of $task in every routine that inherits it.';
  }

  @override
  String scheduleNeedsBlock(String block) {
    return 'The schedule takes its days or hours from $block, so it only works in this routine.';
  }

  @override
  String get scheduleOnlyHere => 'This one can only apply in this routine.';

  @override
  String get onlyInThisRoutine => 'Only in this routine';

  @override
  String get everywhereInherited => 'Everywhere it is inherited';

  @override
  String get takeOut => 'Take out';

  @override
  String get takeOutOfRoutine => 'Take out of the routine';

  @override
  String takeOutQuestion(String task) {
    return 'Take $task out?';
  }

  @override
  String takingOut(String routine) {
    return 'It leaves $routine, but stays in your library.';
  }

  @override
  String get takingOutBlock =>
      'The tasks inside stay and keep their days and hours.';

  @override
  String get taskNotTakenOut => 'The task was not taken out';

  @override
  String sayWhen(String task) {
    return 'Say when $task happens in this routine.';
  }

  @override
  String get theUsualSchedule => 'The usual schedule';

  @override
  String get theUsualScheduleHint =>
      'It follows the changes you make to it in other places.';

  @override
  String get newSchedule => 'A new schedule';

  @override
  String get newScheduleHint => 'Where it applies is asked when you save.';

  @override
  String get onlyInThisRoutineHint =>
      'It does not follow the usual schedule of the task.';

  @override
  String get backToUsualSchedule => 'Go back to the usual schedule';

  @override
  String get isABlock =>
      'A time block. Other tasks of the routine can go inside it.';

  @override
  String get placeInRoutine => 'Place in the routine';

  @override
  String get notInABlock => 'Not in a block';

  @override
  String alertsOutsideBlock(String block) {
    return 'Some alerts fall outside $block\'s days or hours.';
  }

  @override
  String useDaysAndHoursOf(String block) {
    return 'Use $block\'s days and hours';
  }

  @override
  String get libraryNotOpened =>
      'Your library could not be opened. Close the app and open it again.';

  @override
  String get openingLibrary => 'Opening your library';

  @override
  String get bossHasNothing => 'The boss has nothing to shout about';

  @override
  String get bossHasNothingHint =>
      'Give him a task: something you want to do, like going to the gym or studying English. Create your own, or take one from the bank.';

  @override
  String get createTask => 'Create a task';

  @override
  String get openTaskBank => 'Open the task bank';

  @override
  String get newTask => 'New task';

  @override
  String inRoutines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'in $count routines',
      one: 'in 1 routine',
      zero: 'not in a routine yet',
    );
    return '$_temp0';
  }

  @override
  String get pickTask => 'Pick a task to change it.';

  @override
  String get taskNotSaved => 'The task was not saved';

  @override
  String get taskNotDeleted => 'The task was not deleted';

  @override
  String deletingTask(String task, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$task is used in $count routines. It will be taken out of them too.',
      one: '$task is used in 1 routine. It will be taken out of it too.',
      zero: 'It will be gone from your library.',
    );
    return '$_temp0';
  }

  @override
  String get bankHint => 'Pick a ready-made task and change what you like.';

  @override
  String get subjectLanguages => 'Languages';

  @override
  String get subjectWork => 'Work';

  @override
  String get subjectHealthyHabits => 'Healthy habits';

  @override
  String get subjectFood => 'Food';

  @override
  String get subjectHome => 'Home';

  @override
  String get subjectPersonalCare => 'Personal care';

  @override
  String get subjectCalm => 'Calm';

  @override
  String get subjectArtAndMusic => 'Art and music';

  @override
  String get subjectMoney => 'Money';

  @override
  String get subjectPeople => 'Family and friends';

  @override
  String get subjectPetsAndPlants => 'Pets and plants';

  @override
  String get search => 'Search';

  @override
  String get category => 'Category';

  @override
  String get allCategories => 'All';

  @override
  String categoryChosen(String category) {
    return 'Category: $category';
  }

  @override
  String get noTaskMatches => 'No task matches your search.';

  @override
  String get showEveryTask => 'Show every task';

  @override
  String get yourLibrary => 'Your library';

  @override
  String get libraryNotRead => 'Your library could not be opened.';

  @override
  String get libraryEmpty =>
      'Your library is empty. Take a task from the bank, or create a new one.';

  @override
  String get start => 'Start';

  @override
  String startTask(String task) {
    return 'Start $task';
  }

  @override
  String get getReady => 'Get ready';

  @override
  String partOf(int number, int total) {
    return 'Part $number of $total';
  }

  @override
  String get rest => 'Rest';

  @override
  String nextPart(String part) {
    return 'Next: $part';
  }

  @override
  String get partDone => 'Done';

  @override
  String get skipRest => 'Skip rest';

  @override
  String get addOneMinute => '+1 minute';

  @override
  String get pauseSupervision => 'Pause';

  @override
  String get goOn => 'Go on';

  @override
  String get leaveSupervision => 'Leave the supervision?';

  @override
  String get leavingSupervision =>
      'Nothing is saved. Next time it starts from the first part.';

  @override
  String get stay => 'Stay';

  @override
  String get notificationMissing =>
      'Without permission there is no notification with the time and the buttons. The supervision goes on all the same, also when you leave the app.';

  @override
  String get supervisionFinished => 'Finished';

  @override
  String partsDoneOf(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$done of $total parts',
      one: '$done of 1 part',
    );
    return '$_temp0';
  }

  @override
  String get outOfTheApp => 'Out of the app';

  @override
  String get bossStart1 => 'Put the phone down. I am not going anywhere.';

  @override
  String get bossStart2 =>
      'I brought a chair and a coffee. This is my favorite show.';

  @override
  String get bossStart3 =>
      'I cleared my whole afternoon for this. No pressure.';

  @override
  String get bossPart1 => 'Go on. I am watching, and I do not blink.';

  @override
  String get bossPart2 => 'Do not look at me. Look at what you are doing.';

  @override
  String get bossPart3 =>
      'My grandmother does this before breakfast. In heels.';

  @override
  String get bossRest1 => 'Breathe. Today the air is on the house.';

  @override
  String get bossRest2 => 'Rest. I am timing it, not enjoying it.';

  @override
  String get bossRest3 => 'Sit down if you like. The chair also works for me.';

  @override
  String get bossHurry1 => 'Done already? My microwave takes longer than that.';

  @override
  String get bossHurry2 => 'That was fast. Suspiciously fast.';

  @override
  String get bossHurry3 => 'Finished? I had not even sat down.';

  @override
  String get bossInsist1 =>
      'Still at it? My coffee went cold, and it blames you.';

  @override
  String get bossInsist2 => 'Take your time. Well, not that much of it.';

  @override
  String get bossInsist3 => 'I am still here. I have named the chair.';

  @override
  String get bossEnd1 => 'So what do I do now with my angry speech?';

  @override
  String get bossEnd2 => 'Well done. If anyone asks, I never said that.';

  @override
  String get bossEnd3 => 'I am not crying. It is the air conditioning.';

  @override
  String get browserSignedIn => 'Done. You can go back to El Patrón.';

  @override
  String get browserNotSignedIn =>
      'You are not signed in. Go back to El Patrón to try again.';

  @override
  String get signInWhy =>
      'An account keeps your tasks and routines the same on your phone and your PC.';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get orWithEmail => 'or';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get signIn => 'Sign in';

  @override
  String get oneMoment => 'One moment…';

  @override
  String get forgotYourPassword => 'Forgot your password?';

  @override
  String get createAnAccount => 'Create an account';

  @override
  String get createAccount => 'Create account';

  @override
  String get createAccountTitle => 'Sign your contract';

  @override
  String get createAccountHint =>
      'Type your email and choose a password. Then type the code that arrives at that email.';

  @override
  String get passwordLength => '8 to 72 characters';

  @override
  String get codeTitle => 'Show me the code';

  @override
  String codeHint(String email) {
    return 'Type the code that arrives at $email.';
  }

  @override
  String get code => 'Code';

  @override
  String get confirm => 'Confirm';

  @override
  String get noCode =>
      'No code? You may already have an account: sign in with Google or recover your password.';

  @override
  String get recoverPassword => 'Recover password';

  @override
  String get sendAnotherCode => 'Send another code';

  @override
  String anotherCodeIn(int seconds) {
    return 'You can ask for another code in $seconds s';
  }

  @override
  String get anotherCodeAsked =>
      'You asked for another code. Only the last one works.';

  @override
  String get neverConfirmed =>
      'This email was never confirmed, so we sent it a new code.';

  @override
  String get forgotTitle => 'It happens to me too';

  @override
  String get forgotHint =>
      'Type your email. If it has an account, a code to choose a new password will arrive.';

  @override
  String get sendCode => 'Send code';

  @override
  String get newPasswordTitle => 'Do not forget this one';

  @override
  String newPasswordHint(String email) {
    return 'If $email has an account, a code will arrive. Type it here and choose a new password.';
  }

  @override
  String get newPassword => 'New password';

  @override
  String get saveAndSignIn => 'Save and sign in';

  @override
  String get continueInBrowser =>
      'Continue in the browser, and come back here when you finish.';

  @override
  String get typeYourPassword => 'Type your password.';

  @override
  String get typeTheCode => 'Type the code from the email.';

  @override
  String get wrongPasswordWithoutCodes =>
      'That email or password is not right. Check both, or continue with Google.';

  @override
  String get wrongPassword =>
      'That email or password is not right. Check both, or recover your password.';

  @override
  String get notConfirmedWithoutCodes =>
      'This email was never confirmed. Continue with Google using this email.';

  @override
  String get notConfirmed =>
      'This email was never confirmed. Type its code, or ask for another.';

  @override
  String get wrongCode =>
      'That code is wrong or no longer works. Check the last email, or ask for another code.';

  @override
  String get codeStillWorks =>
      'Your code was accepted and still works, so no other was sent. Type it again.';

  @override
  String get weakPassword => 'Use a password of 8 to 72 characters.';

  @override
  String get invalidEmail =>
      'Check your email. It should look like name@example.com.';

  @override
  String get serverNotReached =>
      'The server cannot be reached. Check your internet and try again.';

  @override
  String get tooManyAttempts =>
      'Too many attempts. Wait a few minutes and try again.';

  @override
  String get googleCancelled =>
      'You did not finish signing in with Google. Try again, or use your email.';

  @override
  String get otherAccount =>
      'The data on this device belongs to another account. Sign out of that one first.';

  @override
  String get somethingFailed =>
      'Something failed. Try again. If it keeps failing, close the app and open it again.';

  @override
  String get dataNotOpened =>
      'Your data could not be opened. Try again, or close the app and open it again.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get signInUnavailable =>
      'Signing in does not work on this device right now. Your data is safe here. Close the app and open it again later.';

  @override
  String get account => 'Account';

  @override
  String get syncedJustNow => 'Synced just now';

  @override
  String syncedMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Synced $minutes min ago',
      one: 'Synced 1 min ago',
    );
    return '$_temp0';
  }

  @override
  String syncedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Synced $hours hours ago',
      one: 'Synced 1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String syncedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Synced $days days ago',
      one: 'Synced 1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get notSyncedYet => 'Not synced yet';

  @override
  String get syncing => 'Syncing…';

  @override
  String waitingForInternet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Waiting for internet, $count changes to send',
      one: 'Waiting for internet, 1 change to send',
      zero: 'Waiting for internet',
    );
    return '$_temp0';
  }

  @override
  String get signInAgainToSync => 'Sign in again to sync';

  @override
  String get sessionEnded =>
      'Your session ended. Your data stays here, and your changes wait on this device.';

  @override
  String get updateAppToSync => 'Update the app to sync';

  @override
  String get syncFailed => 'The sync failed. It tries again by itself.';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncOff =>
      'Sync is off on this device until the app opens again. Your data stays here.';

  @override
  String get signOut => 'Sign out';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get signOutQuestion => 'Sign out?';

  @override
  String get signingOut =>
      'The data of your account will be deleted from this device. It stays in your account, and your other devices stay signed in. Language, style, colors and appearance stay.';

  @override
  String changesWouldBeLost(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes could not be sent, and they would be lost.',
      one: '1 change could not be sent, and it would be lost.',
    );
    return '$_temp0';
  }

  @override
  String get staySignedIn => 'Stay signed in';

  @override
  String get notSignedOut => 'You were not signed out';

  @override
  String get deleteAccountQuestion => 'Delete your account?';

  @override
  String get deletingAccount =>
      'This cannot be undone. Your account and its data will be deleted from the server and from this device. Your other devices keep their copy until they sign out.';

  @override
  String get removeGoogleAccess =>
      'If you signed in with Google, you can also take away the access of El Patrón in your Google Account, under Security, in your connections to third-party apps.';

  @override
  String typeEmailToDelete(String email) {
    return 'Type $email to confirm';
  }

  @override
  String get accountNotDeleted => 'The account was not deleted';

  @override
  String get chooseWhen => 'Choose when';

  @override
  String leftWithoutWhen(int count, String routines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'After a sync, $count tasks in $routines were left without days or hours. They will not alert until you choose when.',
      one:
          'After a sync, 1 task in $routines was left without days or hours. It will not alert until you choose when.',
    );
    return '$_temp0';
  }

  @override
  String get gotIt => 'Got it';

  @override
  String get deletedElsewhere => 'Deleted on another device';

  @override
  String taskDeletedElsewhere(String task) {
    return '$task was deleted on another device. You can save what you typed as a new task, which will not be in the routines that $task was in.';
  }

  @override
  String get takenOutElsewhere => 'Taken out on another device';

  @override
  String entryTakenOutElsewhere(String task, String routine) {
    return '$task was taken out of $routine on another device. You can add it again with what you chose here.';
  }

  @override
  String get saveAsNew => 'Save as new';

  @override
  String get style => 'Style';

  @override
  String get mainColor => 'Main color';

  @override
  String get buttonColor => 'Button color';

  @override
  String get styleComic => 'Comic';

  @override
  String get stylePixel => 'Pixel art';

  @override
  String get styleNeon => 'Neon';

  @override
  String get styleElegant => 'Elegant';

  @override
  String get originalColor => 'Original';

  @override
  String get colorRed => 'Red';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorYellow => 'Yellow';

  @override
  String get colorGreen => 'Green';

  @override
  String get colorTurquoise => 'Turquoise';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorPurple => 'Purple';

  @override
  String get colorPink => 'Pink';

  @override
  String get colorGray => 'Gray';

  @override
  String get styleNotSaved => 'The style was not saved';

  @override
  String get colorNotSaved => 'The color was not saved';

  @override
  String get howItAlerts => 'How it alerts';

  @override
  String get coverTheScreen => 'Cover the screen';

  @override
  String get alertAsNotification => 'Notification';

  @override
  String get alerts => 'Alerts';

  @override
  String get alertStart => 'Yes, patrón';

  @override
  String get alertSnooze => 'In 5 minutes';

  @override
  String get alertSkip => 'Skip';

  @override
  String alertIn(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'In $minutes minutes',
      one: 'In 1 minute',
      zero: 'It is time',
    );
    return '$_temp0';
  }

  @override
  String get alertBlockStarts => 'Starting now';

  @override
  String get bossAlert1 => 'It is time. I can wait. I just do it very loudly.';

  @override
  String get bossAlert2 => 'I checked the clock twice. It is on my side.';

  @override
  String get bossAlert3 => 'Up. I put my hat on, so this is official.';

  @override
  String get openTheApp => 'Open';

  @override
  String get stillHere => 'El Patrón is still here';

  @override
  String get stillHereDetail =>
      'Your alerts arrive with the window closed. To quit, open the app and go to Settings.';

  @override
  String get alertsOnThisDevice => 'On this device';

  @override
  String get alertsOn => 'On';

  @override
  String get alertsOff => 'Off';

  @override
  String get alertsNotSaved => 'Turning alerts on or off was not saved';

  @override
  String get tryAlert => 'Try it in 10 seconds';

  @override
  String get tryAlertComing => 'It is coming…';

  @override
  String get trialTitle => 'Trial alert';

  @override
  String get trialMessage => 'This is only a trial. Answer it with any button.';

  @override
  String get trialNotShown => 'The alert could not be shown.';

  @override
  String get alertAlreadyShowing => 'An alert is already showing.';

  @override
  String get trialSilent =>
      'The sound could not play. Install gstreamer1.0-plugins-good (gst-plugins-good on Arch and CachyOS), then quit El Patrón and open it again.';

  @override
  String get startWithSession => 'Start with the session';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get autostartNotSaved => 'Starting with the session was not saved';

  @override
  String get appGoesOn =>
      'El Patrón goes on when you close its window. Once you quit it, there are no alerts.';

  @override
  String get quitApp => 'Quit';

  @override
  String get permissionNotifications => 'Notifications are not allowed.';

  @override
  String get permissionFullScreen =>
      'Alerts are not allowed to cover the screen.';

  @override
  String get permissionOverlay =>
      'El Patrón is not allowed to show over other apps.';

  @override
  String get permissionBattery => 'The battery saver can stop alerts.';

  @override
  String get permissionExactAlarms =>
      'Alarms at an exact time are not allowed.';

  @override
  String get fixPermission => 'Fix';

  @override
  String get permissionNotOpened => 'The settings of the system did not open';

  @override
  String get xiaomiSteps =>
      'On a Xiaomi, check also what no app can: autostart, battery without restrictions, lock screen and windows from the background.';

  @override
  String get alertsAreOff => 'Alerts are off on this device.';

  @override
  String get alertsCanFail => 'Alerts can fail: a permission is missing.';

  @override
  String get alertsCannotNotify =>
      'Alerts can fail: this PC does not show notifications.';

  @override
  String get openSettings => 'Open Settings';

  @override
  String get alertsChannel => 'Alerts that cover the screen';

  @override
  String get alertsAgainChannel => 'Alerts that come back, silent';

  @override
  String get noticesChannel => 'Alerts as a notification';

  @override
  String get renewTitle => 'Your alerts run out in 2 days';

  @override
  String get renewMessage => 'Open El Patrón and they go on.';

  @override
  String stepOf(int step, int count) {
    return 'Step $step of $count';
  }

  @override
  String get skipSteps => 'Skip';

  @override
  String get allow => 'Allow';

  @override
  String get allowed => 'Done';

  @override
  String get nothingToAllow => 'All set here.';

  @override
  String get permissionsNotRead =>
      'I could not check the permissions. You will find them later in Settings.';

  @override
  String get allowNotifications => 'Notifications';

  @override
  String get whyNotifications => 'So that I can tell you on time.';

  @override
  String get allowFullScreen => 'Cover the screen';

  @override
  String get whyFullScreen => 'So that you cannot pretend you did not see it.';

  @override
  String get allowOverlay => 'Show over other apps';

  @override
  String get whyOverlay =>
      'So that I show up even when you are busy with something else.';

  @override
  String get allowBattery => 'Battery without limits';

  @override
  String get whyBattery => 'So that saving battery does not put me to sleep.';

  @override
  String get allowExactAlarms => 'Alarms at the exact time';

  @override
  String get whyExactAlarms => 'So that I am on time, not more or less.';

  @override
  String get next => 'Next';

  @override
  String get welcomeTitle => 'I am El Patrón';

  @override
  String get welcomeWhy =>
      'You say what you want to achieve. I make sure you do not forget it.';

  @override
  String get welcomeWorkTitle => 'How we work';

  @override
  String get welcomeRoutine =>
      'You build your routine: which tasks, and at what time.';

  @override
  String get welcomeAlerts =>
      'I tell you when it is time, even if you are busy with something else.';

  @override
  String get welcomePlan => 'You see the plan of your day, task by task.';

  @override
  String get welcomeSupervision =>
      'I watch you while you do it. Without blinking.';

  @override
  String get welcomeDeviceTitle => 'Let me do my job';

  @override
  String get whyStartWithSession =>
      'So that I can tell you things from the moment you turn on the PC.';
}
