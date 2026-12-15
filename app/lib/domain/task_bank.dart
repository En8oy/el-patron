import 'id.dart';
import 'language.dart';
import 'schedule.dart';
import 'task.dart';
import 'task_bank_texts.dart';

enum BankSubject { exercise, languages, study, work, healthyHabits }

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
);
