# Supervised Tasks and Routine Format Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A task can be supervised: El Patrón leads the person through its parts and rests, also from a notification; and routines have a standard, tested file format.

**Architecture:** Pure Dart in `lib/domain` shares out the time, runs the course of a supervision and reads and writes the format. The screen draws that course and talks to the system only through the `SupervisionDevice` interface, which is silent in tests. Sounds use a package; the Android notification is a foreground service in Kotlin that keeps the process awake while Dart keeps the time.

**Tech Stack:** Flutter 3.50.3, Dart, shadcn_ui, Drift, audioplayers 6.8.1, wakelock_plus 1.8.2, Kotlin.

**Spec:** [2026-12-17-supervised-tasks-design.md](../specs/2026-12-17-supervised-tasks-design.md)

## Global Constraints

- Flutter is at `~/.local/share/flutter/bin` and is not in the PATH. Run commands from `app`.
- Code, comments, documentation and commits are in English. Commits follow `CONTRIBUTING.md`: at most 72 characters, no final period, and a body for `feat` and `fix`. End each with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Never push.
- No text is written in `lib/components`, `lib/screens` or `lib/app.dart`: each is in `app_en.arb` and `app_es.arb`, then `flutter gen-l10n`. Spanish is Mexican and informal (`tú`).
- El Patrón is fictional, exaggerated and humorous: no real people, cartels, weapons, explicit threats or profanity.
- Every screen works in both languages at 320 px with 200% text, with controls of at least 44 by 44 that have names. Use the helpers of `test/components/harness.dart` (`inEveryLanguage`, `expectFits`).
- Limits: 50 parts; a part takes from 5 seconds to 4 hours; a rest, 0 to 4 hours; 12 hours in total.
- A simple task looks and works as before.
- Before each commit: `dart format lib test`, `flutter analyze` without issues and `flutter test` passing. Generated code is committed.

## Review Focus

1. Changing only the usual schedule of a supervised task from a routine: it stays supervised (Task 2).
2. A sound, a notification or a permission that fails: the supervision goes on (Task 5).
3. The app is frozen for longer than several parts and returns: it lands on the right part and does not play every missed sound (Tasks 4 and 5).
4. Touching "Done" twice quickly: the second touch does not skip the rest (Task 5).
5. A file with numbers as text, decimals, negatives, nulls or lists where objects belong: problems with their place, never an exception (Task 8).

## File Structure

| File | Responsibility |
|---|---|
| `lib/domain/supervision.dart` | Parts, sharing out the time, and what is wrong |
| `lib/domain/course.dart` | The course of one supervision over time |
| `lib/domain/routine_format.dart` | Reading and writing the standard format |
| `lib/components/duration_field.dart` | Minutes and seconds |
| `lib/components/supervision_editor.dart` | The fields of a supervision |
| `lib/components/supervision_text.dart` | Parts and times in words |
| `lib/device/supervision_device.dart` | What the supervision asks of the system, its scope and its silent version |
| `lib/device/system_device.dart` | The real one: sounds, screen, and the channel to Android |
| `lib/screens/supervision_screen.dart` | The page that leads the person |
| `android/.../SupervisionService.kt`, `SupervisionChannel.kt` | The notification, the vibration and the lock state |

---

### Task 1: Parts and their time

**Files:** Create `lib/domain/supervision.dart`; test `test/domain/supervision_test.dart`.

**Produces:**

```dart
enum WhenTimeEnds { advance, wait }
class Part { const Part({this.name, this.reps, this.seconds, this.restSeconds}); } // all nullable
class Supervision {
  const Supervision({required this.parts, this.totalSeconds, this.restSeconds = 0,
      this.whenTimeEnds = WhenTimeEnds.advance});
}
class TimedPart { const TimedPart(this.part, {required this.seconds, required this.restAfter}); }
enum SupervisionProblem { noParts, tooManyParts, namelessPart, badReps, missingTime, tooShort, tooLong, badRest, totalTooLong }
typedef FoundProblem = ({SupervisionProblem problem, int? part}); // part from 0, null for the whole
List<FoundProblem> problemsOf(Supervision supervision);
List<TimedPart> timedParts(Supervision supervision); // throws StateError when problemsOf is not empty
int totalSecondsOf(Supervision supervision);          // parts and rests
```

All have value equality. `restAfter` is the part's own rest, else the common one, and 0 for the last. A blank name counts as none. `reps` goes from 1 to 10,000.

Sharing out: `left` = total − rests between parts − own times. Each part without its own time gets `left * reps ~/ allReps` when every one of those has reps, else `left ~/ count`; the seconds left over go one each to the first of them. When all have their own time, `totalSeconds` is ignored. `left` too small gives `tooShort` for each part under 5 seconds.

- [ ] **Step 1: Write the failing tests** (seconds, and rests where they matter)

```dart
// 'English': total 1800, rest 180, 3 named parts -> 480, 480, 480; rests 180, 180, 0
// 'Ladder': total 360, rest 15, reps 3 4 5 6 7 -> 36, 48, 60, 72, 84
// 'Legs': no total, rest 120, 3 parts of 60 -> total 420
// 'the seconds left over go to the first parts': total 100, 3 named parts -> 34, 33, 33
// 'a mix': total 300, parts (60 own), a, b -> 60, 120, 120
// 'shares equally when one has no reps': total 120, parts reps 10 and 'Plank' -> 60, 60
// 'own rest wins, also 0': rest 30, own rests 0 and null -> 0, 30, 0
// 'ignores the total when every part has its time': total 999, 2 parts of 10 -> total 20
// 'the sum is always the total': for totals 200..400 and 1..7 parts with reps 1..n, sum == total
// problems: [] -> noParts; 51 parts -> tooManyParts; Part(seconds: 60) and name '  ' -> namelessPart at 0;
//   no total and no time -> missingTime at that part; own 4 -> tooShort; own 14401 -> tooLong;
//   rest -1 or 14401 -> badRest; reps 0 -> badReps; total 20 with rest 15 and 3 parts -> tooShort;
//   4 parts of 4 hours -> totalTooLong
```

- [ ] **Step 2: Run** `flutter test test/domain/supervision_test.dart`. Expected: it does not compile.
- [ ] **Step 3: Implement** as above.
- [ ] **Step 4: Run it again.** Expected: PASS.
- [ ] **Step 5: Commit** `feat: share out the time of a task between its parts`

### Task 2: Keeping the supervision of a task

**Files:** Modify `lib/domain/task.dart`, `lib/data/converters.dart`, `lib/data/database.dart`, `lib/data/task_repository.dart`, generated code and `drift_schemas/`; test `test/data/converters_test.dart`, `migration_test.dart`, `task_repository_test.dart`.

**Consumes:** `Supervision`. **Produces:** `Task.supervision` (`Supervision?`, in equality and `copyWith`, with `clearSupervision`); nullable text column `tasks.supervision` with `SupervisionConverter`; `schemaVersion` 3.

- [ ] **Step 1: Write the failing tests**

```dart
// converters: a supervision with every field, and one with only names, read back equal;
//   text that is no supervision throws FormatException
// migration: from 1 and from 2, every row stays equal apart from a new null `supervision`,
//   and the tasks are equal to before; from 2 the chosen language stays
// repository: a supervised task is read back equal; saving it simple again reads null;
//   saveUsualSchedule on a supervised task keeps its supervision
```

- [ ] **Step 2: Run** `flutter test test/data`. Expected: FAIL.
- [ ] **Step 3: Implement**, with `if (from < 3) await m.addColumn(tasks, tasks.supervision)`, and run the three commands of "Generated code" in `CONTRIBUTING.md`.
- [ ] **Step 4: Run** `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: keep the supervision of a task`

### Task 3: Supervision in the form

**Files:** Create `lib/components/duration_field.dart`, `supervision_editor.dart`, `supervision_text.dart`; modify `lib/components/task_form.dart`, `lib/components/task_row.dart`, `lib/screens/library_screen.dart`, `lib/screens/today_screen.dart`, the ARB files; test `test/components/duration_field_test.dart`, `supervision_editor_test.dart`, `task_form_test.dart`, `test/screens/today_test.dart`.

**Produces:**

```dart
class DurationField extends StatefulWidget { // two number inputs; empty both = null; 90 s shows 1 and 30
  const DurationField({super.key, required this.label, required this.value, required this.onChanged});
  final String label; final int? value; final ValueChanged<int?> onChanged;
}
class SupervisionEditor extends StatefulWidget {
  const SupervisionEditor({super.key, required this.initial, required this.showProblems, required this.onChanged});
  final Supervision initial; final bool showProblems; final ValueChanged<Supervision> onChanged;
}
extension PartText on Part { String textIn(AppTexts t); }        // '4 reps', 'Squats', 'Squats, 10 reps'
String clockText(int seconds);                                     // '0:36', '8:00', '1:05:00'
extension SupervisionText on Supervision { String summaryIn(AppTexts t); } // '5 parts, 6 min'
```

Texts (English / Spanish): "Supervised by El Patrón" / "Supervisión del patrón"; hint "He leads you part by part, with the rests. For when you really mean to do it." / "Te lleva parte por parte, con los descansos. Para cuando de verdad la vas a cumplir."; "Total time" / "Tiempo total"; "Rest after each part" / "Descanso después de cada parte"; "Parts" / "Partes"; "When the time of a part ends" / "Cuando se acaba el tiempo de una parte"; "Move on" / "Avanzar solo"; "Wait for me" / "Esperarme".

- The switch is a `ChoicePicker` of two choices with hints, "Simple" and "Supervised by El Patrón", after the type. Supervised hides the goal and the steps and shows the editor.
- Each part shows name and repetitions, its time as worked out, and buttons to move up, move down, duplicate and remove, whose spoken labels have its number. Its own time and own rest are behind a "Time of its own" / "Tiempo propio" button, open already when it has one.
- Turning it on the first time makes a `Part(name: step)` for each step, or one empty part. Turning it off and on again loses nothing on either side.
- Saving with problems shows each one beside its part and scrolls to the first, like the rest of the form. A supervised task is saved with `goal: null` and `steps: []`; a simple one with `supervision: null`.
- Library and Today show `summaryIn` where a simple task shows its goal.

- [ ] **Step 1: Write the failing tests**

```dart
// DurationField: 90 -> '1' and '30'; typing 2 and 15 reports 135; both empty reports null
// summary: ladder -> '5 parts, 6 min' and '5 partes, 6 min'; 1 part of 45 s -> '1 part, 45 s'
// form: steps ['Squats','Lunges'] then supervised -> 2 parts with those names; back to simple -> the steps again
// form: ladder typed by hand saves exactly Supervision(total 360, rest 15, reps 3..7), goal null, steps []
// form: the times 0:36, 0:48, 1:00, 1:12, 1:24 show, and change when the total does
// form: duplicate, move and remove change the saved order
// form: without a time, saving is refused and says which part; 'Wait for me' is saved
// form: opening a supervised task and saving it unchanged returns an equal task and has no changes to lose
// a simple task: every existing test of task_form_test.dart passes unchanged
// everything fits in every language at 320 px with 200% text, with 3 parts, one of them with its own time
```

- [ ] **Step 2: Run** `flutter test test/components`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: choose the parts of a supervised task`

### Task 4: The course of a supervision

**Files:** Create `lib/domain/course.dart`; test `test/domain/course_test.dart`.

**Consumes:** `TimedPart`, `WhenTimeEnds`. **Produces:**

```dart
enum Stage { ready, part, rest, finished }
enum CourseEventKind { countdown, partStarted, restStarted, hurried, insisted, finished }
typedef CourseEvent = ({CourseEventKind kind, Duration at});
/// Times are from a clock that only goes forward, such as a Stopwatch.
class Course {
  Course(List<TimedPart> parts, {required WhenTimeEnds whenTimeEnds, required Duration now});
  Stage get stage;  int get partIndex;  bool get isPaused;   // in a rest, the part just ended
  TimedPart get part;  TimedPart? get next;
  Duration remaining(Duration now);   // negative: extra time while waiting
  List<CourseEvent> advance(Duration now);       // everything until now, in order
  List<CourseEvent> finishPart(Duration now);    // only in a part
  List<CourseEvent> skipRest(Duration now);      // only in a rest
  void addMinute(Duration now);  void pause(Duration now);  void resume(Duration now);
  void setAway(bool away, Duration now);
  int get partsDone;  Duration timeSpent(Duration now);  Duration timeAway(Duration now);
}
```

Rules: `ready` lasts 5 s. A stage that ends starts the next one at the exact moment it ended, not when it was noticed. `countdown` comes 3, 2 and 1 seconds before the end of every stage, if it lasts that long. A rest of 0 is skipped without `restStarted`. `finishPart` before a third of the planned time also gives `hurried`. Waiting gives `insisted` every 30 s of extra time. `addMinute` in extra time leaves 1:00 from now. Methods called in another stage do nothing. Every method first advances to `now`. While paused nothing advances. `timeSpent` counts parts and rests without pauses. `timeAway` counts only parts, not paused.

- [ ] **Step 1: Write the failing tests**, for parts of 60 s with 15 s of rest, starting at 0

```dart
// at 5 s: part 0, remaining 60; at 65: rest, remaining 15; at 80: part 1
// advance(0 -> 1 hour) with 3 parts: finished, partsDone 3, timeSpent 210 s, every event in order with its exact `at`
// wait: at 95, part 0, remaining -30, one insisted at 95; at 125 another
// finishPart at 10 (5 s in): hurried, restStarted; at 45: no hurried; in a rest: nothing
// skipRest at 70 -> part 1 with 60 left; on the last part, finishPart -> finished without a rest
// addMinute in a part: 120 left; in a rest: 75; in extra time: 60
// pause at 35, resume at 100: 30 left, timeSpent and timeAway do not grow; pausing twice is the same as once
// setAway(true) at 35 until 85: timeAway 30 (the part), not the 15 of the rest, plus 5 of the next part = 35
// a rest of 0: partStarted right at the end of the part, no restStarted
```

- [ ] **Step 2: Run** `flutter test test/domain/course_test.dart`. Expected: it does not compile.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run it again.** Expected: PASS.
- [ ] **Step 5: Commit** `feat: follow the parts and rests of a supervision`

### Task 5: The supervision screen

**Files:** Create `lib/device/supervision_device.dart`, `lib/screens/supervision_screen.dart`; modify `lib/components/plan_row.dart`, `task_form.dart`, `lib/screens/today_screen.dart`, `task_screen.dart`, the ARB files, `docs/superpowers/design/stage-1a.md`; test `test/screens/supervision_test.dart`, `today_test.dart`, `library_test.dart`.

**Consumes:** `Course`, `timedParts`, `PartText`, `clockText`. **Produces:**

```dart
enum Cue { countdown, partStarts, restStarts, insists, finished }
enum DeviceAction { next, pauseOrResume, addMinute } // next: "Done" or "Skip rest"
class SupervisionNotice { // value equality; texts already in the language of the app
  const SupervisionNotice({required this.title, required this.text, required this.remaining,
      required this.paused, required this.nextLabel, required this.pauseLabel, required this.addLabel});
  final Duration remaining; // negative counts up
}
abstract interface class SupervisionDevice {
  Future<void> start();                         // before the first notice; asks for what it needs
  Future<bool> get canNotify;                   // true where there is no notification to show
  Future<void> play(Cue cue);
  Future<void> keepScreenOn(bool on);
  Future<void> show(SupervisionNotice notice);
  Future<void> stop();
  Stream<DeviceAction> get actions;
  Stream<bool> get locked;
}
class SilentDevice implements SupervisionDevice { const SilentDevice(); }
class DeviceScope extends InheritedWidget { // SilentDevice without one
  const DeviceScope({super.key, required this.device, required super.child});
  static SupervisionDevice of(BuildContext context);
}
class SupervisionScreen extends StatefulWidget {
  const SupervisionScreen({super.key, required this.task, this.elapsed}); // elapsed: a Stopwatch by default
  final Task task; final Duration Function()? elapsed;
}
```

- Layout and buttons as in 3.4 of the spec; primary button first. Texts: "Done" / "Ya terminé", "Skip rest" / "Saltar descanso", "+1 minute" / "+1 minuto", "Pause" / "Pausa", "Go on" / "Seguir", "Leave" / "Salir", "Part 2 of 5" / "Parte 2 de 5", "Rest" / "Descanso", "Next: 5 reps" / "Sigue: 5 reps", "Out of the app" / "Fuera de la app".
- The lines of El Patrón: 3 for each of start, part, rest, hurry, insistence and end, in each language. They change with the part, never repeat twice in a row, and take no space needed by the buttons.
- The primary button ignores touches for 600 ms after the stage changes.
- It checks the time every 200 ms and rebuilds only when something visible changes. Events older than 1 s give no cue; of the others, only the last one does.
- Every call to the device catches its errors. If `canNotify` is false, a `Note` says that the notification will be missing.
- `show` is called when the notice changes in something other than time passing: stage, pause, added minute, language.
- Away means not `resumed` on Linux and Windows, and `hidden` or `paused` on Android; never while `locked`.
- The screen stays on only while in front, not paused and not finished. Leaving the page always calls `stop` and `keepScreenOn(false)`.
- Back and "Leave" pause and ask; staying goes on, unless it was paused already. At the end they close without asking.
- Start: `GrowingButton` "Start" / "Empezar", spoken with the name of the task, on the rows of supervised tasks in Today, and in `TaskForm` through `onStart`, shown only for a saved supervised task without unsaved changes.
- A change of part or rest is announced to screen readers; the seconds are not.

- [ ] **Step 1: Write the failing tests**, with a fake clock and a `RecordingDevice` that keeps its calls

```dart
// the ladder from start to end without touching anything: each part and rest shows, then '5 of 5 parts'
// 'Done' starts the rest; a second touch at once changes nothing; after 600 ms it skips it
// waiting: the time goes past 0:00 and the part stays until 'Done'
// pause stops the time, releases the screen and shows 'Go on'
// each DeviceAction does the same as its button
// returning after 10 minutes away: the right part, and at most one cue
// a device whose every method throws: the supervision reaches the end
// Back asks; staying goes on; leaving calls stop
// the end shows the time away, measured with tester.binding.handleAppLifecycleStateChanged; locked does not count
// Today and the library start a supervised task; simple tasks and blocks have no Start; with unsaved changes it hides
// the language changes during a supervision: it goes on at the same second
// it fits in every language at 320 px with 200% text: ready, part, rest, waiting, paused and end
```

- [ ] **Step 2: Run** `flutter test test/screens`. Expected: FAIL.
- [ ] **Step 3: Implement**, and describe the page and Start in `stage-1a.md`.
- [ ] **Step 4: Run** `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: lead the person through a supervised task`

### Task 6: Sounds and the screen

**Files:** Create `lib/device/system_device.dart`, `tool/make_sounds.dart`, `assets/sounds/{countdown,part,rest,insist,finished}.wav`; modify `lib/main.dart`, `pubspec.yaml`, `README.md`, `.github/workflows/app.yml`; test `test/device/sounds_test.dart`.

**Consumes:** `SupervisionDevice`, `DeviceScope`. **Produces:** `class SystemDevice implements SupervisionDevice`, installed by `main()` around `ElPatronApp`. Its notification methods do nothing until Task 7, and `canNotify` is true.

- `make_sounds.dart` writes the files from sine tones with fades: 16-bit mono at 44,100 Hz, under 1 second each (2 for `finished`), clearly different from each other, peak at 80%. No downloaded sounds.
- One preloaded `AudioPlayer` per cue, stopped and played again. On Android the audio context asks for `gainTransientMayDuck`, so that music only gets quieter, and the focus is released when the sound ends.
- `wakelock_plus` keeps the screen on.
- README and CI: on Ubuntu, `libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev` to build; README also says `gstreamer1.0-plugins-good` to hear them.

- [ ] **Step 1: Write the failing test:** every `Cue` has its asset, each is a valid WAV of that format and length, and running the generator again gives the same bytes.
- [ ] **Step 2: Run** `flutter test test/device`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` and `flutter build linux --release`. Expected: PASS and a build.
- [ ] **Step 5: Commit** `feat: play a sound when a part or a rest changes`

### Task 7: The notification on Android

**Files:** Create `SupervisionService.kt` and `SupervisionChannel.kt` in `android/app/src/main/kotlin/dev/elpatron/app/`, and `res/drawable/ic_supervision.xml`; modify `MainActivity.kt`, `AndroidManifest.xml`, `lib/device/system_device.dart`; test `test/device/system_device_test.dart`.

**Channel** `dev.elpatron.app/supervision`. To Android: `start` (asks for `POST_NOTIFICATIONS` from API 33), `canNotify` → bool, `show` `{title, text, remainingMs, paused, nextLabel, pauseLabel, addLabel}`, `vibrate` `{pattern: List<int>}`, `stop`. From Android: `action` with the name of a `DeviceAction`, and `locked` with a bool.

- A foreground service of type `specialUse`, with its permission and property, started by the first `show` while the app is in front. Later ones only update the notification, so they also work from the background.
- The channel of the notification has low importance and no sound. The notification is ongoing, public on the lock screen, alerts only once, and opens the app where it was. Its countdown is a system chronometer, down or up when `remainingMs` is negative, so nothing is sent each second; paused shows the time as text.
- Three actions through immutable `PendingIntent`s to the service. No media session and no media style: the controls of the music player stay.
- The service holds a partial wake lock while not paused, with a limit of 12 hours, so that Dart keeps the time with the phone locked.
- `locked` is sent on `ACTION_SCREEN_OFF`, on `ACTION_USER_PRESENT`, and on `ACTION_SCREEN_ON` without a keyguard.
- `stop`, the destruction of the activity and `onTaskRemoved` end the service, the notification and the wake lock.
- Cues vibrate: one short pulse for the countdown, longer for a part, two for a rest, three for the end.

- [ ] **Step 1: Write the failing tests** of the Dart side with a mock method channel on `TargetPlatform.android`: each method sends those exact arguments; `action` and `locked` reach their streams; an unknown action is ignored; on Linux nothing is sent.
- [ ] **Step 2: Run** `flutter test test/device`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` and `flutter build apk --release`. Expected: PASS and an APK.
- [ ] **Step 5: Commit** `feat(android): follow a supervision from a notification`

### Task 8: The standard format

**Files:** Create `lib/domain/routine_format.dart`, `docs/routine-format.md`; modify `README.md`; test `test/domain/routine_format_test.dart`.

**Produces:**

```dart
enum FormatIssue { notJson, tooLarge, notARoutine, newerVersion, missing, wrongType, unknownValue,
  outOfRange, tooLong, tooMany, notAllowedHere, badSchedule, badSupervision }
class FormatProblem { final String place; final FormatIssue issue; final String detail; } // detail in English
sealed class ReadResult {}
class ReadRoutine extends ReadResult { final Routine routine; }
class NotRead extends ReadResult { final List<FormatProblem> problems; }
ReadResult readRoutine(String text);
sealed class WriteResult {}
class WrittenRoutine extends WriteResult { final String text; } // indented by 2 spaces
class NotWritten extends WriteResult { final List<FormatProblem> problems; }
WriteResult writeRoutine(Routine routine, {Set<int>? weekdays}); // null: every day
```

Section 4 of the spec is the definition: fields, defaults, limits, writing, reading and versions. Also: `name` of the routine is required with the same limit as a task's; `reminderMinutes` goes from 1 to 1,440; numbers are whole; texts are trimmed, and control characters other than a new line in a message are refused; schedules go through `validate` and supervisions through `problemsOf`. `place` is like `tasks[1].supervision.parts[0].seconds`, or empty for the whole file.

`routine-format.md` explains every field in plain English for a person or an AI, with three complete examples in `json` blocks: a simple day, a supervised ladder and study session, and a week with a block.

- [ ] **Step 1: Write the failing tests**

```dart
// every json block of docs/routine-format.md, and the example of the spec, is read without problems,
//   and writing and reading it again gives the same routine, apart from identifiers
// the example of the spec: 'Escalón' is supervised with reps 3..7; 'Estirarme' is inside 'Trabajo',
//   follows its days and hours through its entry, and its task has no usual schedule
// the same task twice with different schedules: one task, the first as usual, the second in its entry
// writing only Tuesday: no task that is not due on it, and days are ["tue"]
// block on Monday with a task on Tuesday: written outside, with its own days and hours
// an incomplete schedule, or a name of 201 characters: NotWritten with its place
// nothing written has an id; two readings never share one
// version 2 -> only newerVersion; an unknown field -> ignored; 1 MB + 1 byte -> tooLarge; 201 tasks -> tooMany
// wrong types in every field ("60", 1.5, -1, null, [], {}) -> NotRead with that place, never an exception
// several mistakes -> all of them; times and everyMinutes together, or neither -> badSchedule
// goal with supervision, a block in a block, tasks outside a block -> notAllowedHere
```

- [ ] **Step 2: Run** `flutter test test/domain/routine_format_test.dart`. Expected: it does not compile.
- [ ] **Step 3: Implement**, and link the page from the README.
- [ ] **Step 4: Run** `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(routines): define the format to share routines`

### After the tasks: by hand

On CachyOS: the ladder from start to end with music playing, the window minimized during a part, and both languages. On the Xiaomi 15T: the same, the three buttons of the notification, and 10 minutes with the phone locked.
