import 'id.dart';
import 'schedule.dart';
import 'task.dart';

enum BankSubject { exercise, languages, study, work, healthyHabits }

const _everyDay = {1, 2, 3, 4, 5, 6, 7};
const _workdays = {1, 2, 3, 4, 5};

/// Ready-made tasks to copy into the library. Their ids are only good inside
/// the bank: use [copyFromBank].
const taskBank = <BankSubject, List<Task>>{
  BankSubject.exercise: [
    Task(
      id: 'bank-leg-day',
      name: 'Leg day',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(45),
      messages: [
        'Leg day. The stairs already know you are coming.',
        'Nobody skips leg day in this office.',
      ],
      steps: [
        'Warm up, 5 minutes',
        'Squats, 4 sets of 10',
        'Lunges, 3 sets of 12',
        'Glute bridges, 3 sets of 15',
        'Calf raises, 3 sets of 15',
        'Stretch, 5 minutes',
      ],
      usualSchedule: Schedule(
        weekdays: {1, 4},
        frequency: ExactTimes([ClockTime(18, 0)]),
        reminderMinutes: 30,
      ),
    ),
    Task(
      id: 'bank-push-ups',
      name: '10 push-ups',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Repetitions(10),
      messages: [
        'Ten push-ups. The floor has been asking about you.',
        'Down, up, ten times. I will count, slowly.',
      ],
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: Every(60, window: Window(ClockTime(9, 0), ClockTime(17, 0))),
      ),
    ),
    Task(
      id: 'bank-stretching',
      name: 'Stretching',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(10),
      messages: [
        'You are folded like a lawn chair. Stretch.',
        'Reach for your toes. Wave at them if they are too far.',
      ],
      steps: ['Neck and shoulders', 'Back', 'Hips', 'Legs'],
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(7, 30)]),
      ),
    ),
  ],
  BankSubject.languages: [
    Task(
      id: 'bank-language-practice',
      name: 'Language practice',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(30),
      messages: [
        'I want to hear verbs. Conjugated ones.',
        'Today you speak. Tomorrow they understand you. Maybe.',
      ],
      steps: [
        'Listen to something short',
        'Repeat it out loud',
        'Write five sentences of your own',
      ],
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(18, 30)]),
        reminderMinutes: 10,
      ),
    ),
    Task(
      id: 'bank-vocabulary-review',
      name: 'Vocabulary review',
      type: TaskType.study,
      closing: Closing.optionalNote,
      goal: Minutes(10),
      messages: [
        'Yesterday you knew that word. Where did you leave it?',
        'Ten minutes with your words. They miss you.',
      ],
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: TimesPerDay(
          2,
          window: Window(ClockTime(8, 0), ClockTime(20, 0)),
        ),
      ),
    ),
    Task(
      id: 'bank-foreign-show',
      name: 'Watch a show without subtitles',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(25),
      messages: [
        'Yes, I am ordering you to watch television. Without subtitles.',
        'Tell me the plot later. I will know if you made it up.',
      ],
      usualSchedule: Schedule(
        weekdays: {6, 7},
        frequency: ExactTimes([ClockTime(20, 0)]),
      ),
    ),
  ],
  BankSubject.study: [
    Task(
      id: 'bank-focused-study',
      name: 'Focused study',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(50),
      messages: [
        'Fifty minutes, one subject. The phone can wait in the hall.',
        'Sit. Open the book. Amaze me.',
      ],
      steps: [
        'Put the phone out of reach',
        'Choose one topic',
        'Study it',
        'Write down what you learned',
      ],
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(19, 0)]),
        reminderMinutes: 10,
      ),
    ),
    Task(
      id: 'bank-read',
      name: 'Read',
      type: TaskType.study,
      closing: Closing.optionalNote,
      goal: Minutes(20),
      messages: [
        'That book has been holding your page for weeks. Respect it.',
        'Twenty minutes of reading. Captions do not count.',
      ],
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(21, 0)]),
      ),
    ),
    Task(
      id: 'bank-review-notes',
      name: 'Review your notes',
      type: TaskType.study,
      closing: Closing.requiredNote,
      goal: Minutes(15),
      messages: [
        'You wrote it. Now find out what it says.',
        'Your notes from this week want a meeting with you.',
      ],
      usualSchedule: Schedule(
        weekdays: {6},
        frequency: ExactTimes([ClockTime(11, 0)]),
      ),
    ),
  ],
  BankSubject.work: [
    Task(
      id: 'bank-work',
      name: 'Work',
      type: TaskType.other,
      closing: Closing.optionalNote,
      messages: [
        'The office is open. Look busy, or better, be busy.',
        'Eight hours. I brought my own chair.',
      ],
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: Block(Window(ClockTime(8, 0), ClockTime(16, 0))),
      ),
    ),
    Task(
      id: 'bank-plan-the-day',
      name: 'Plan the day',
      type: TaskType.other,
      closing: Closing.requiredNote,
      goal: Minutes(10),
      messages: [
        'What is the plan? "We will see" is not a plan.',
        'Three things for today. Not thirty. Three.',
      ],
      steps: [
        'Look at the calendar',
        'Choose three things to finish',
        'Decide which one goes first',
      ],
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(8, 15)]),
      ),
    ),
    Task(
      id: 'bank-check-email',
      name: 'Check email',
      type: TaskType.other,
      closing: Closing.optionalNote,
      goal: Minutes(15),
      messages: [
        'Open the inbox. Answer, file, close. In and out.',
        'Somebody is "just following up". Make their day.',
      ],
      usualSchedule: Schedule(
        weekdays: _workdays,
        frequency: ExactTimes([ClockTime(9, 0), ClockTime(15, 0)]),
      ),
    ),
  ],
  BankSubject.healthyHabits: [
    Task(
      id: 'bank-drink-water',
      name: 'Drink water',
      type: TaskType.other,
      closing: Closing.optionalNote,
      messages: [
        'Water. The clear one. No, coffee does not count.',
        'Even my cactus drinks more than you.',
      ],
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: TimesPerDay(
          4,
          window: Window(ClockTime(9, 0), ClockTime(18, 0)),
        ),
      ),
    ),
    Task(
      id: 'bank-walk',
      name: 'Go for a walk',
      type: TaskType.exercise,
      closing: Closing.quantity,
      goal: Minutes(20),
      messages: [
        'Outside. The sun has been asking for you by name.',
        'Walk. The sofa will be there when you return. I checked.',
      ],
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(13, 0)]),
      ),
    ),
    Task(
      id: 'bank-bedtime',
      name: 'Go to bed on time',
      type: TaskType.other,
      closing: Closing.optionalNote,
      messages: [
        'Bed. The internet will still be there tomorrow.',
        'One more episode? I was not born yesterday. Lights out.',
      ],
      steps: [
        'Set the alarm for tomorrow',
        'Leave the phone away from the bed',
        'Lights out',
      ],
      usualSchedule: Schedule(
        weekdays: _everyDay,
        frequency: ExactTimes([ClockTime(22, 30)]),
        reminderMinutes: 30,
      ),
    ),
  ],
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
