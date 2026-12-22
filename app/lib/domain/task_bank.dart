import 'id.dart';
import 'language.dart';
import 'schedule.dart';
import 'task.dart';
import 'task_bank_texts.dart';

enum BankSubject {
  exercise,
  languages,
  study,
  work,
  healthyHabits,
  food,
  home,
  personalCare,
  calm,
  artAndMusic,
  money,
  people,
  petsAndPlants,
}

const _everyDay = {1, 2, 3, 4, 5, 6, 7};
const _workdays = {1, 2, 3, 4, 5};

/// Everything of a task of the bank but its words, which are in
/// [bankTexts].
class _BankTask {
  const _BankTask({
    required this.id,
    required this.type,
    required this.closing,
    this.goal,
    required this.usualSchedule,
  });

  final String id;
  final TaskType type;
  final Closing closing;
  final Goal? goal;
  final Schedule usualSchedule;

  Task inLanguage(AppLanguage language) {
    final texts = bankTexts[language]![id]!;
    return Task(
      id: id,
      name: texts.name,
      type: type,
      closing: closing,
      goal: goal,
      messages: texts.messages,
      steps: texts.steps,
      usualSchedule: usualSchedule,
    );
  }
}

const _bank = <BankSubject, List<_BankTask>>{
  BankSubject.exercise: [
    _BankTask(
      id: 'bank-leg-day',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(45),
      usualSchedule: Schedule(
        weekdays: {1, 4},
        frequency: ExactTimes([ClockTime(18, 0)]),
        reminderMinutes: 30,
      ),
    ),
    _BankTask(
      id: 'bank-push-ups',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Repetitions(10),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: Every(60, window: Window(ClockTime(9, 0), ClockTime(17, 0))),
      ),
    ),
    _BankTask(
      id: 'bank-stretching',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(7, 30)]),
      ),
    ),
    _BankTask(
      id: 'bank-squats',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Repetitions(20),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: TimesPerDay(
          3,
          window: Window(ClockTime(9, 0), ClockTime(17, 0)),
        ),
      ),
    ),
    _BankTask(
      id: 'bank-plank',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(2),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(7, 45)]),
      ),
    ),
    _BankTask(
      id: 'bank-run',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(30),
      usualSchedule: Schedule(
        weekdays: {2, 4, 6},
        frequency: ExactTimes([ClockTime(7, 0)]),
        reminderMinutes: 15,
      ),
    ),
    _BankTask(
      id: 'bank-bike',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(40),
      usualSchedule: Schedule(
        weekdays: {7},
        frequency: ExactTimes([ClockTime(9, 0)]),
        reminderMinutes: 30,
      ),
    ),
    _BankTask(
      id: 'bank-yoga',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(20),
      usualSchedule: Schedule(
        weekdays: {3, 6},
        frequency: ExactTimes([ClockTime(8, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-dance',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: {5},
        frequency: ExactTimes([ClockTime(19, 0)]),
      ),
    ),
  ],
  BankSubject.languages: [
    _BankTask(
      id: 'bank-language-practice',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(30),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(18, 30)]),
        reminderMinutes: 10,
      ),
    ),
    _BankTask(
      id: 'bank-vocabulary-review',
      type: TaskType.study,
      closing: Closing.optionalNote,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: TimesPerDay(
          2,
          window: Window(ClockTime(8, 0), ClockTime(20, 0)),
        ),
      ),
    ),
    _BankTask(
      id: 'bank-foreign-show',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(25),
      usualSchedule: Schedule(
        weekdays: {6, 7},
        frequency: ExactTimes([ClockTime(20, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-conversation',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(30),
      usualSchedule: Schedule(
        weekdays: {3},
        frequency: ExactTimes([ClockTime(19, 0)]),
        reminderMinutes: 30,
      ),
    ),
    _BankTask(
      id: 'bank-song-lyrics',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(20),
      usualSchedule: Schedule(
        weekdays: {5},
        frequency: ExactTimes([ClockTime(18, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-foreign-journal',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(21, 30)]),
      ),
    ),
    _BankTask(
      id: 'bank-foreign-podcast',
      type: TaskType.study,
      closing: Closing.optionalNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: {2, 4},
        frequency: ExactTimes([ClockTime(8, 0)]),
      ),
    ),
  ],
  BankSubject.study: [
    _BankTask(
      id: 'bank-focused-study',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(50),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(19, 0)]),
        reminderMinutes: 10,
      ),
    ),
    _BankTask(
      id: 'bank-read',
      type: TaskType.study,
      closing: Closing.optionalNote,
      goal: Minutes(20),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(21, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-review-notes',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: {6},
        frequency: ExactTimes([ClockTime(11, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-online-course',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(40),
      usualSchedule: Schedule(
        weekdays: {2, 4},
        frequency: ExactTimes([ClockTime(20, 0)]),
        reminderMinutes: 10,
      ),
    ),
    _BankTask(
      id: 'bank-flashcards',
      type: TaskType.study,
      closing: Closing.optionalNote,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: TimesPerDay(
          2,
          window: Window(ClockTime(9, 0), ClockTime(20, 0)),
        ),
      ),
    ),
    _BankTask(
      id: 'bank-practice-problems',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(30),
      usualSchedule: Schedule(
        weekdays: {1, 3, 5},
        frequency: ExactTimes([ClockTime(17, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-homework',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(45),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(16, 30)]),
        reminderMinutes: 10,
      ),
    ),
    _BankTask(
      id: 'bank-teach-it',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: {7},
        frequency: ExactTimes([ClockTime(18, 0)]),
      ),
    ),
  ],
  BankSubject.work: [
    _BankTask(
      id: 'bank-work',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
      ),
    ),
    _BankTask(
      id: 'bank-plan-the-day',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(8, 15)]),
      ),
    ),
    _BankTask(
      id: 'bank-check-email',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(9, 0), ClockTime(15, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-deep-work',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(90),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(10, 0)]),
        reminderMinutes: 5,
      ),
    ),
    _BankTask(
      id: 'bank-active-break',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(5),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: Every(
          120,
          window: Window(ClockTime(9, 0), ClockTime(17, 0)),
        ),
      ),
    ),
    _BankTask(
      id: 'bank-close-the-day',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(15, 45)]),
      ),
    ),
    _BankTask(
      id: 'bank-weekly-review',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(30),
      usualSchedule: Schedule(
        weekdays: {5},
        frequency: ExactTimes([ClockTime(14, 0)]),
        reminderMinutes: 15,
      ),
    ),
    _BankTask(
      id: 'bank-look-for-a-job',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(45),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(11, 0)]),
      ),
    ),
  ],
  BankSubject.healthyHabits: [
    _BankTask(
      id: 'bank-drink-water',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: TimesPerDay(
          4,
          window: Window(ClockTime(9, 0), ClockTime(18, 0)),
        ),
      ),
    ),
    _BankTask(
      id: 'bank-walk',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(20),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(13, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-bedtime',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(22, 30)]),
        reminderMinutes: 30,
      ),
    ),
    _BankTask(
      id: 'bank-medicine',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(8, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-rest-your-eyes',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: Every(60, window: Window(ClockTime(9, 0), ClockTime(17, 0))),
      ),
    ),
    _BankTask(
      id: 'bank-no-phone',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(60),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(20, 30)]),
      ),
    ),
    _BankTask(
      id: 'bank-posture',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: TimesPerDay(
          4,
          window: Window(ClockTime(10, 0), ClockTime(17, 0)),
        ),
      ),
    ),
  ],
  BankSubject.food: [
    _BankTask(
      id: 'bank-breakfast',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(8, 30)]),
      ),
    ),
    _BankTask(
      id: 'bank-eat-fruit',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: TimesPerDay(
          2,
          window: Window(ClockTime(10, 0), ClockTime(18, 0)),
        ),
      ),
    ),
    _BankTask(
      id: 'bank-cook',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(40),
      usualSchedule: Schedule(
        weekdays: {2, 4, 7},
        frequency: ExactTimes([ClockTime(14, 0)]),
        reminderMinutes: 30,
      ),
    ),
    _BankTask(
      id: 'bank-plan-meals',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: {6},
        frequency: ExactTimes([ClockTime(10, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-groceries',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {6},
        frequency: ExactTimes([ClockTime(12, 0)]),
        reminderMinutes: 30,
      ),
    ),
    _BankTask(
      id: 'bank-lunch-for-tomorrow',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(20),
      usualSchedule: Schedule(
        weekdays: {1, 2, 3, 4, 7},
        frequency: ExactTimes([ClockTime(20, 0)]),
      ),
    ),
  ],
  BankSubject.home: [
    _BankTask(
      id: 'bank-make-the-bed',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(7, 15)]),
      ),
    ),
    _BankTask(
      id: 'bank-wash-dishes',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(15, 0), ClockTime(21, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-tidy-up',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(19, 30)]),
      ),
    ),
    _BankTask(
      id: 'bank-laundry',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {6},
        frequency: ExactTimes([ClockTime(9, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-trash',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {1, 3, 5},
        frequency: ExactTimes([ClockTime(20, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-clean-bathroom',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(25),
      usualSchedule: Schedule(
        weekdays: {7},
        frequency: ExactTimes([ClockTime(11, 0)]),
      ),
    ),
  ],
  BankSubject.personalCare: [
    _BankTask(
      id: 'bank-brush-teeth',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(2),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([
          ClockTime(7, 30),
          ClockTime(14, 30),
          ClockTime(22, 0),
        ]),
      ),
    ),
    _BankTask(
      id: 'bank-shower',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(7, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-skin-care',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(5),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(22, 10)]),
      ),
    ),
    _BankTask(
      id: 'bank-sunscreen',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(8, 45)]),
      ),
    ),
    _BankTask(
      id: 'bank-clothes-for-tomorrow',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(5),
      usualSchedule: Schedule(
        weekdays: {1, 2, 3, 4, 7},
        frequency: ExactTimes([ClockTime(21, 45)]),
      ),
    ),
  ],
  BankSubject.calm: [
    _BankTask(
      id: 'bank-breathe',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(3),
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: TimesPerDay(
          3,
          window: Window(ClockTime(10, 0), ClockTime(18, 0)),
        ),
      ),
    ),
    _BankTask(
      id: 'bank-meditate',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(7, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-journal',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(21, 15)]),
      ),
    ),
    _BankTask(
      id: 'bank-gratitude',
      type: TaskType.other,
      closing: Closing.requiredNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(22, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-do-nothing',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(20),
      usualSchedule: Schedule(
        weekdays: {7},
        frequency: ExactTimes([ClockTime(17, 0)]),
      ),
    ),
  ],
  BankSubject.artAndMusic: [
    _BankTask(
      id: 'bank-instrument',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(30),
      usualSchedule: Schedule(
        weekdays: {1, 3, 5},
        frequency: ExactTimes([ClockTime(18, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-draw',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(20),
      usualSchedule: Schedule(
        weekdays: {2, 4, 6},
        frequency: ExactTimes([ClockTime(20, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-creative-writing',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(25),
      usualSchedule: Schedule(
        weekdays: {3, 7},
        frequency: ExactTimes([ClockTime(20, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-photo',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {6},
        frequency: ExactTimes([ClockTime(17, 30)]),
      ),
    ),
    _BankTask(
      id: 'bank-crafts',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(60),
      usualSchedule: Schedule(
        weekdays: {7},
        frequency: ExactTimes([ClockTime(16, 0)]),
      ),
    ),
  ],
  BankSubject.money: [
    _BankTask(
      id: 'bank-record-expenses',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(5),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(20, 45)]),
      ),
    ),
    _BankTask(
      id: 'bank-review-budget',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(20),
      usualSchedule: Schedule(
        weekdays: {7},
        frequency: ExactTimes([ClockTime(19, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-pay-bills',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {1},
        frequency: ExactTimes([ClockTime(10, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-save-money',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {5},
        frequency: ExactTimes([ClockTime(12, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-subscriptions',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: {6},
        frequency: ExactTimes([ClockTime(13, 0)]),
      ),
    ),
  ],
  BankSubject.people: [
    _BankTask(
      id: 'bank-call-family',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: {7},
        frequency: ExactTimes([ClockTime(12, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-write-to-a-friend',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {3},
        frequency: ExactTimes([ClockTime(19, 30)]),
      ),
    ),
    _BankTask(
      id: 'bank-time-together',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(60),
      usualSchedule: Schedule(
        weekdays: {5, 6},
        frequency: ExactTimes([ClockTime(20, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-play-with-kids',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(30),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(18, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-plan-outing',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(10),
      usualSchedule: Schedule(
        weekdays: {4},
        frequency: ExactTimes([ClockTime(18, 30)]),
      ),
    ),
  ],
  BankSubject.petsAndPlants: [
    _BankTask(
      id: 'bank-feed-pet',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(7, 30), ClockTime(19, 0)]),
      ),
    ),
    _BankTask(
      id: 'bank-walk-the-dog',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(30),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(8, 0), ClockTime(19, 30)]),
      ),
    ),
    _BankTask(
      id: 'bank-play-with-pet',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(15),
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(20, 15)]),
      ),
    ),
    _BankTask(
      id: 'bank-clean-pet-area',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {2, 4, 6},
        frequency: ExactTimes([ClockTime(18, 45)]),
      ),
    ),
    _BankTask(
      id: 'bank-water-plants',
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: Schedule(
        weekdays: {3, 7},
        frequency: ExactTimes([ClockTime(9, 30)]),
      ),
    ),
  ],
};

/// Ready-made tasks to copy into the library, in [language]. Their ids are
/// only good inside the bank: use [copyFromBank].
Map<BankSubject, List<Task>> taskBank(AppLanguage language) => {
  for (final MapEntry(key: subject, value: tasks) in _bank.entries)
    subject: [for (final task in tasks) task.inLanguage(language)],
};

/// The same task with an id of its own, ready to go into the library.
Task copyFromBank(Task task) => Task(
  id: newId(),
  name: task.name,
  type: task.type,
  closing: task.closing,
  goal: task.goal,
  messages: task.messages,
  steps: task.steps,
  usualSchedule: task.usualSchedule,
  supervision: task.supervision,
  alert: task.alert,
);
