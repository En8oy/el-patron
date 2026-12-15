# Stage 1A: Tasks and Routines Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A working app where people build tasks, combine them into weekly routines, press play on one, and see what is due today.

**Architecture:** Pure Dart rules in `lib/domain` decide schedules, the daily plan and the active routine. Drift stores the data in SQLite, and repositories return domain objects as streams. Screens are built from one component per concept, opened empty or filled in.

**Tech Stack:** Flutter 3.50.3, Dart 3.14, shadcn_ui 0.61, drift 2.36, drift_flutter 0.3, build_runner 2.17, uuid 4.7.

**Spec:** `docs/superpowers/specs/2026-12-15-el-patron-design.md` (sections 4.1, 4.2, 5.1, 5.2 and 9)

**Not in this plan:** stage 1 is split into four plans. 1B: alerts, sounds and voice, with `sound` in `TaskForm` and the `occurrences` table. 1C: sessions, notes and history, with the `sessions` table. 1D: installers and releases. 1B starts only after stage 0 is decided.

## Global Constraints

- The app lives in `app/`, package `el_patron`. Nothing is copied from `spike/`.
- Everything is in English: code, app text, documentation and commits. Commits follow `CONTRIBUTING.md`.
- `lib/domain` imports no Flutter and no Drift code.
- Each concept has one component: `TaskForm`, `ScheduleEditor`, `WeekdayPicker`, `FrequencyPicker`, `TimeField`. No screen builds its own version.
- The interface uses [`shadcn_ui`](https://pub.dev/packages/shadcn_ui) for every control. The shared components are built from its widgets. `material_ui` is imported only for what `shadcn_ui` does not offer, such as `ThemeMode`, with `show`.
- Alert times are calculated only by `timesFor`. The preview uses it too.
- Every table has `id` (UUID text), `updatedAt` and `deletedAt`. Deleting sets `deletedAt`; queries hide those rows.
- Times are local to the device. Weekdays are 1 (Monday) to 7 (Sunday), as in `DateTime.weekday`.
- Included text has no real people, cartels, weapons or explicit threats.
- No network access.

## Review Focus

1. A window that ends before it starts, such as 22:00 to 02:00: the editor explains that it must end later the same day, and does not save (Tasks 1 and 5).
2. Deleting a block such as Work from a routine: the tasks inside keep their days and hours (Task 3).
3. A clock change, when 2:30 does not exist: the task is due once that day, not zero or two times (Task 1).
4. A temporary routine whose end date passes while the app is closed: the previous one is active on the next open (Task 2).
5. A very long name, or large system text on the phone: nothing overflows or becomes unreachable (Tasks 5 to 8).

## Files

| File in `app/` | Responsibility |
|---|---|
| `lib/domain/schedule.dart` | Clock times, frequencies, validation and alert times |
| `lib/domain/task.dart` | Task and goal |
| `lib/domain/routine.dart` | Routine, entries and the plan for a day |
| `lib/domain/activation.dart` | Which routine is active |
| `lib/domain/task_bank.dart` | Included tasks |
| `lib/data/database.dart`, `converters.dart` | Drift tables and JSON columns |
| `lib/data/task_repository.dart`, `routine_repository.dart` | Reading and writing domain objects |
| `lib/components/*.dart` | The five shared components, one per file |
| `lib/screens/*.dart` | Today, library, bank, routines and one routine |
| `lib/app.dart`, `lib/main.dart`, `lib/theme.dart` | Start, navigation and look |
| `.github/workflows/app.yml` (repository root) | Tests on every push |

---

### Task 1: Schedules

**Files:**
- Create: `app/` with `flutter create`, `app/lib/domain/schedule.dart`
- Test: `app/test/domain/schedule_test.dart`

**Interfaces:**
- Produces:
  - `class ClockTime implements Comparable<ClockTime> { const ClockTime(int hour, int minute); int get minutes; static ClockTime fromMinutes(int minutes); String toString(); }`, as `HH:mm`
  - `class Window { const Window(ClockTime from, ClockTime to); }`
  - `sealed class Frequency`: `ExactTimes(List<ClockTime> times)`, `Every(int minutes, {Window? window})`, `TimesPerDay(int count, {Window? window})`, `Block(Window window)`
  - `class Schedule { const Schedule({required Set<int> weekdays, required Frequency frequency, int? reminderMinutes}); Schedule within(Schedule? block); }`. Empty `weekdays` or a null `window` mean "the block's".
  - `enum ScheduleProblem { noDays, noTimes, noWindow, windowBackwards, tooOften }`
  - `List<ScheduleProblem> validate(Schedule schedule, {bool insideBlock = false})`
  - `List<ClockTime> timesFor(Frequency frequency)`: sorted, without duplicates
  - `List<DateTime> dueOn(Schedule schedule, DateTime day)`

All classes are immutable and compare by value.

- [ ] **Step 1: Create the app**

```bash
flutter create --platforms=android,linux,windows --org dev.elpatron --project-name el_patron app
cd app && flutter pub add shadcn_ui material_ui uuid drift drift_flutter && flutter pub add --dev drift_dev build_runner
```

Delete the sample test. Android `applicationId` and `namespace`: `dev.elpatron.app`. Visible name: `El Patrón`.

- [ ] **Step 2: Write the failing tests**

```dart
List<String> times(Frequency f) => timesFor(f).map((t) => '$t').toList();
const nineToThree = Window(ClockTime(9, 0), ClockTime(15, 0));

test('exact times are sorted and unique', () => expect(
    times(const ExactTimes([ClockTime(14, 0), ClockTime(8, 30), ClockTime(14, 0)])),
    ['08:30', '14:00']));
test('every hour includes both ends', () => expect(
    times(const Every(60, window: nineToThree)),
    ['09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00']));
test('every 90 minutes stops inside the window', () => expect(
    times(const Every(90, window: nineToThree)).last, '15:00'));
test('every 4 hours does not reach past the end', () => expect(
    times(const Every(240, window: nineToThree)), ['09:00', '13:00']));
test('4 times a day is spread evenly', () => expect(
    times(const TimesPerDay(4, window: nineToThree)), ['09:00', '11:00', '13:00', '15:00']));
test('once a day uses the start', () => expect(
    times(const TimesPerDay(1, window: nineToThree)), ['09:00']));
test('a block is due at its start', () => expect(times(const Block(nineToThree)), ['09:00']));

// within
// 'an entry without days or window takes the block's': Schedule({}, Every(60)) within
//     Schedule({1..5}, Block(08:00–16:00)) → weekdays {1..5}, 9 times from 08:00 to 16:00
// 'an entry with its own days and window keeps them'

// validate
// 'no days' → [noDays]; the same schedule with insideBlock: true → []
// 'ExactTimes([])' → [noTimes]; 'TimesPerDay(0)' → [noTimes]
// 'Every(60) without a window' → [noWindow]; with insideBlock: true → []
// 'window 22:00 to 02:00' → [windowBackwards]; 'window 09:00 to 09:00' → [windowBackwards]
// 'Every(4)' → [tooOften]; 'Every(5)' → []
// 'TimesPerDay(30) from 09:00 to 10:00' → [tooOften]

// dueOn
// 'is empty on other weekdays': {1}, Tuesday 2026-12-15 → []
// 'uses the local date': {2}, 08:30 → [DateTime(2026, 12, 15, 8, 30)]
// 'is due once when the clock skips the time': no duplicates and exactly one result for
//     02:30 on every day of 2027
```

Each comment line is a test with that name and assertion. Alerts must be at least 5 minutes apart.

- [ ] **Step 3: Check that they fail**

Run: `flutter test test/domain/schedule_test.dart`
Expected: FAIL, `ClockTime` not defined.

- [ ] **Step 4: Implement `schedule.dart`**

`TimesPerDay`: time `i` is `from + round(i * (to - from) / (count - 1))`. `timesFor` throws `StateError` for a missing window: callers resolve the block first.

- [ ] **Step 5: Check that they pass, in a zone with clock changes too**

Run: `flutter test && TZ=America/New_York flutter test test/domain/schedule_test.dart && flutter analyze`
Expected: PASS both times, no issues.

- [ ] **Step 6: Commit** as `feat(routines): calculate when scheduled tasks are due`

---

### Task 2: Tasks, routines and play

**Files:**
- Create: `app/lib/domain/task.dart`, `app/lib/domain/routine.dart`, `app/lib/domain/activation.dart`
- Test: `app/test/domain/routine_test.dart`, `app/test/domain/activation_test.dart`

**Interfaces:**
- Consumes: `Schedule`, `dueOn`
- Produces:
  - `enum TaskType { study, exercise, other }`, `enum Closing { requiredNote, optionalNote, quantity }`, with `Closing defaultClosing(TaskType type)`: study → `requiredNote`, exercise → `quantity`, other → `optionalNote`
  - `sealed class Goal`: `Minutes(int value)`, `Repetitions(int value)`
  - `class Task { String id; String name; TaskType type; Goal? goal; Closing closing; List<String> messages; List<String> steps; Schedule? usualSchedule; Task copyWith(...); }`
  - `class RoutineEntry { String id; Task task; String? blockEntryId; Schedule? ownSchedule; bool get inherits; }`
  - `class Routine { String id; String name; List<RoutineEntry> entries; Schedule? scheduleOf(RoutineEntry entry); }`: own schedule, else the task's usual one, then `within` its block
  - `class PlannedTask { RoutineEntry entry; DateTime at; }`, `List<PlannedTask> planFor(Routine routine, DateTime day)`, sorted by time
  - `class Activation { String id; String? routineId; DateTime startedAt; DateTime? until; }`. A null `routineId` means paused. `until` is the last active day.
  - `Activation? activeAt(List<Activation> history, DateTime now)`

- [ ] **Step 1: Write the failing tests**

```dart
// routine_test.dart
// 'the same task has a different schedule in each routine': English inherits 19:00 in one,
//     has its own 11:00 in the other → planFor gives 19:00 and 11:00
// 'an inherited schedule follows the task': change usualSchedule → planFor changes
// 'push-ups every hour inside Work': block Mon–Fri 08:00–16:00, entry Schedule({}, Every(60))
//     → on Tuesday, Work at 08:00 and 9 push-ups; on Saturday, nothing
// 'the plan is sorted by time across tasks'
// 'an entry without any schedule is never due'

// activation_test.dart
// 'the last one played is active'
// 'a pause leaves none active': routineId null → activeAt(...).routineId is null
// 'the previous one returns after the end date': Programmer from Dec 1; Vacation from Dec 20
//     until Jan 6 → Vacation on Jan 6 23:59, Programmer on Jan 7 00:00
// 'playing another during a temporary one replaces it': Gym played Dec 25 → Gym on Jan 7
// 'no history → null'
```

- [ ] **Step 2: Check that they fail**

Run: `flutter test test/domain`
Expected: FAIL, `Task` not defined.

- [ ] **Step 3: Implement the interfaces**

`activeAt` takes the latest activation that has started and has not passed `until`. Nothing runs in the background to end a temporary routine.

- [ ] **Step 4: Check that they pass**

Run: `flutter test && flutter analyze`
Expected: PASS, no issues.

- [ ] **Step 5: Commit** as `feat(routines): plan a day from the active routine`

---

### Task 3: Local database

**Files:**
- Create: `app/lib/data/database.dart`, `converters.dart`, `task_repository.dart`, `routine_repository.dart`
- Test: `app/test/data/task_repository_test.dart`, `app/test/data/routine_repository_test.dart`, `app/test/data/converters_test.dart`

**Interfaces:**
- Consumes: the domain classes
- Produces:
  - `class AppDatabase { AppDatabase([QueryExecutor? executor]); }`: tables `tasks`, `schedules`, `routines`, `routine_entries`, `activations`; `schemaVersion` 1
  - `class TaskRepository { TaskRepository(AppDatabase db); Stream<List<Task>> watchAll(); Future<void> save(Task task); Future<int> routinesUsing(String taskId); Future<void> delete(String taskId); }`
  - `class RoutineRepository { RoutineRepository(AppDatabase db); Stream<List<Routine>> watchAll(); Stream<Routine?> watch(String id); Future<void> save(Routine routine); Future<String> duplicate(String id, {required String name}); Future<void> removeEntry(String entryId); Future<void> delete(String id); Future<void> play(String routineId, {DateTime? until}); Future<void> pause(); Stream<List<Activation>> watchActivations(); }`

- [ ] **Step 1: Write the failing tests**

With `AppDatabase(NativeDatabase.memory())`:

```dart
// converters_test.dart: every Frequency type and both Goal types survive a round trip to JSON
// task_repository_test.dart
// 'saves and reads every field'; 'watchAll emits after a change'
// 'deleting hides the task and removes it from routines'
// 'the deleted row stays with deletedAt set'
// routine_repository_test.dart
// 'keeps the order of entries'
// 'an inherited entry stores no schedule of its own'
// 'a duplicate shares tasks but not entries or own schedules': editing the copy's own
//     schedule leaves the original unchanged; a block inside the copy points to the copy
// 'removing a block keeps the days and hours of the tasks inside': push-ups keep
//     Mon–Fri and Every(60, 08:00–16:00) as their own schedule
// 'deleting a task used as a block does the same'
// 'deleting the active routine leaves none active'
// 'play then pause are both kept in the history'
```

- [ ] **Step 2: Check that they fail**

Run: `flutter test test/data`
Expected: FAIL, `AppDatabase` not defined.

- [ ] **Step 3: Implement the tables and repositories**

`goal`, `messages`, `steps` and `frequency` are JSON text columns with a `type` key for sealed classes; `weekdays` is a bit mask. Writes that touch several tables run in a transaction. The default executor is `driftDatabase(name: 'el_patron')`.

Run: `dart run build_runner build`
Expected: `database.g.dart` is created. Commit it.

- [ ] **Step 4: Check that they pass**

Run: `flutter test && flutter analyze`
Expected: PASS, no issues.

- [ ] **Step 5: Save the schema for future migrations**

Run: `dart run drift_dev schema dump lib/data/database.dart drift_schemas/`
Expected: a file for version 1.

- [ ] **Step 6: Commit** as `feat(routines): store tasks and routines on the device`

---

### Task 4: Visual design [Person]

**Files:**
- Create: `app/lib/theme.dart`, `docs/superpowers/design/stage-1a.md`

- [ ] **Step 1: Make mockups with the frontend-design skill**

Phone and desktop versions of: today, library, `TaskForm` with `ScheduleEditor`, and a routine with a block. Two directions that fit the character, an exaggerated and humorous boss, both possible with `shadcn_ui` widgets and a custom color scheme.

- [ ] **Step 2 [Person]: Choose a direction**

Tasks 5 to 8 wait for this choice. Tasks 1 to 3 do not depend on it.

- [ ] **Step 3: Record colors, type and spacing in `stage-1a.md`, implement them as `ShadThemeData patronTheme(Brightness brightness)`, and commit** as `feat(routines): add the app theme`

---

### Task 5: Schedule components

**Files:**
- Create: `app/lib/components/time_field.dart`, `weekday_picker.dart`, `frequency_picker.dart`, `schedule_editor.dart`
- Test: one file per component in `app/test/components/`

**Interfaces:**
- Consumes: `Schedule`, `validate`, `timesFor`
- Produces:
  - `TimeField({required String label, ClockTime? value, required ValueChanged<ClockTime> onChanged})`
  - `WeekdayPicker({required Set<int> value, required ValueChanged<Set<int>> onChanged})`
  - `FrequencyPicker({required Frequency value, bool insideBlock = false, required ValueChanged<Frequency> onChanged})`
  - `ScheduleEditor({Schedule? value, Schedule? block, required ValueChanged<Schedule> onChanged})`

- [ ] **Step 1: Write the failing tests**

```dart
// 'opens empty and filled in': each component shows exactly the value it receives
// 'returns the same schedule when nothing changes', for each Frequency type
// 'changing the frequency type keeps the window'
// 'the preview lists the times from timesFor': Every(60, 9–12) → '09:00, 10:00, 11:00, 12:00'
// 'a backwards window explains the problem': 'The end must be later than the start, on the same day'
// 'inside a block, days and hours can be left to the block'
// 'works at 320 px wide with text scaled to 200%': no overflow, every control reachable
```

- [ ] **Step 2: Check that they fail.** Run: `flutter test test/components`. Expected: FAIL, components not defined.

- [ ] **Step 3: Implement the components**

They hold no data of their own beyond the text being typed: the parent owns the value. `TimeField` wraps `ShadTimePicker`, and `FrequencyPicker` chooses the type with `ShadSelect`. `ScheduleEditor` shows the first problem from `validate`.

- [ ] **Step 4: Check that they pass.** Run: `flutter test && flutter analyze`. Expected: PASS, no issues.

- [ ] **Step 5: Commit** as `feat(routines): add the shared schedule editor`

---

### Task 6: Library and task bank

**Files:**
- Create: `app/lib/components/task_form.dart`, `app/lib/domain/task_bank.dart`, `app/lib/screens/library_screen.dart`, `task_screen.dart`, `bank_screen.dart`, `app/lib/app.dart`
- Modify: `app/lib/main.dart`
- Test: `app/test/components/task_form_test.dart`, `app/test/domain/task_bank_test.dart`, `app/test/screens/library_test.dart`

**Interfaces:**
- Consumes: `TaskRepository`, `ScheduleEditor`
- Produces:
  - `TaskForm({Task? initial, required ValueChanged<Task> onSave})`
  - `enum BankSubject { exercise, languages, study, work, healthyHabits }`, `const Map<BankSubject, List<Task>> taskBank`, `Task copyFromBank(Task task)`, with a new id
  - `class ElPatronApp { ElPatronApp({required AppDatabase database}); }`

- [ ] **Step 1: Write the failing tests**

```dart
// task_form_test.dart
// 'saving an unchanged task returns an equal task'
// 'changing the type suggests its closing', unless the person already chose one
// 'a name is required'; 'a goal must be greater than zero'; 'empty messages and steps are dropped'
// task_bank_test.dart
// 'every subject has at least 3 tasks'; 'every bank schedule is valid'
// 'a copy has a new id and the same content'
// library_test.dart, with an in-memory database
// 'create, edit and delete a task'
// 'deleting a task in 2 routines warns first': 'Gym is used in 2 routines'
// 'adding from the bank opens TaskForm filled in, and saves only on Save'
```

- [ ] **Step 2: Check that they fail.** Run: `flutter test`. Expected: FAIL, `TaskForm` not defined.

- [ ] **Step 3: Implement the form, the bank and the screens**

The bank includes at least: Leg day, with its exercises as steps; 10 push-ups; Stretching; Language practice; Vocabulary review; Focused study; Read; Check email; Plan the day; Drink water, 4 times from 09:00 to 18:00; and Go to bed on time.

- [ ] **Step 4: Check that they pass.** Run: `flutter test && flutter analyze`. Expected: PASS, no issues.

- [ ] **Step 5: Commit** as `feat(routines): add the task library and bank`

---

### Task 7: Building a routine

**Files:**
- Create: `app/lib/screens/routines_screen.dart`, `routine_screen.dart`, `entry_screen.dart`
- Modify: `app/lib/app.dart`
- Test: `app/test/screens/routine_test.dart`

**Interfaces:**
- Consumes: `RoutineRepository`, `TaskRepository`, `ScheduleEditor`, `TaskForm`
- Produces: the routine list, with its entries grouped under their block

- [ ] **Step 1: Write the failing tests**

```dart
// 'adding a task opens its usual schedule filled in'
// 'saving it unchanged keeps it inherited'
// 'changing it asks where': 'Only in this routine' stores an own schedule;
//     'Everywhere it is inherited' changes the task's usual schedule
// 'an entry with its own schedule can go back to the usual one'
// 'push-ups can be placed inside Work'; 'only entries with a Block frequency can contain others'
// 'a block cannot be placed inside another'
// 'a task can be created without leaving the routine'
// 'duplicating asks for a name and opens the copy'
```

- [ ] **Step 2: Check that they fail.** Run: `flutter test test/screens/routine_test.dart`. Expected: FAIL, `RoutineScreen` not defined.

- [ ] **Step 3: Implement the screens.** Picking a task lists the library first, then the bank.

- [ ] **Step 4: Check that they pass.** Run: `flutter test && flutter analyze`. Expected: PASS, no issues.

- [ ] **Step 5: Commit** as `feat(routines): build weekly routines from reusable tasks`

---

### Task 8: Play and today

**Files:**
- Create: `app/lib/screens/today_screen.dart`, `.github/workflows/app.yml`
- Modify: `app/lib/app.dart`, `app/lib/screens/routines_screen.dart`, `README.md`
- Test: `app/test/screens/today_test.dart`, `app/test/app_test.dart`

**Interfaces:**
- Consumes: `activeAt`, `planFor`, `RoutineRepository.play` and `pause`
- Produces: `TodayScreen({required DateTime Function() now})`, which is the first screen

- [ ] **Step 1: Write the failing tests**

```dart
// today_test.dart, with a fixed clock
// 'shows today's tasks in order and marks the next one'
// 'without an active routine, offers to choose one'
// 'play switches the routine and the list'; 'pause empties it'
// 'play until a date shows when it ends and which one returns'
// 'changes to the next day at midnight without reopening the app'
// app_test.dart: 'create a task from the bank, add it to a routine, play it, see it today'
```

- [ ] **Step 2: Check that they fail.** Run: `flutter test`. Expected: FAIL, `TodayScreen` not defined.

- [ ] **Step 3: Implement the screen and navigation.** A bottom bar on phones and a side bar from 840 px wide: Today, Routines, Library.

- [ ] **Step 4: Add `app.yml`**

Like `spike.yml`, with `contents: read`: `flutter analyze`, `flutter test`, and release builds on Ubuntu and Windows. It also checks that generated code is current: `dart run build_runner build && git diff --exit-code`.

- [ ] **Step 5: Check everything**

Run: `flutter test && flutter analyze && flutter build linux --release && flutter build apk --release`
Expected: PASS, no issues, both builds finish.

- [ ] **Step 6 [Person]: Use it on the PC and the phone**

Create "Better programmer" and "Vacation" with one shared task, switch between them, close the app and open it again. Everything must still be there.

- [ ] **Step 7: Commit** as `feat(routines): play a routine and show today's tasks`
