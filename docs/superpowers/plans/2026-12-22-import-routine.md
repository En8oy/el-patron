# Import a Routine Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** From Routines, a person chooses a file in the standard format, sees what it has, and saves it as a new routine.

**Architecture:** `lib/device/routine_file.dart` opens the chooser of the system and turns a file into the `ReadResult` that `readRoutine` already gives. `RoutineRepository.add` saves the new tasks and the routine in one `saving`. `RoutinesScreen` joins both with two dialogs, and takes the chooser as a parameter so that tests replace it.

**Tech Stack:** Flutter 3.50.3 (`~/.local/share/flutter/bin`), shadcn_ui, Drift, and one new package: `file_selector` ^1.1.0.

**Spec:** [2026-12-22-import-routine-design.md](../specs/2026-12-22-import-routine-design.md)

## Global Constraints

- Flutter is not in the PATH. Run its commands from `app`.
- Work on the branch `import-routine`, started from `develop`. Never `git push`. Do not touch `supabase/`, the database schema or the format.
- Code, comments, documentation and commits are in English and follow `CONTRIBUTING.md`: at most 72 characters, no final period, a body for `feat` and `fix`. End each commit with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- No text is written in `lib/components` or `lib/screens`: each is in `app_en.arb` and `app_es.arb`, then `flutter gen-l10n`. Spanish is Mexican and informal (`tú`).
- `lib/domain` imports no Flutter, no Drift and no `file_selector`.
- The real routine of the user never enters the repository, not even as a test file.
- Before each commit: `dart format lib test`, `flutter analyze` without issues, `flutter test` passing.

## Review Focus

1. A file saved by Windows Notepad, with a byte order mark: it is read as usual (Task 1).
2. A file that is not text, whatever its name says: it says that it is not JSON, and never crashes (Task 1).
3. A routine whose tasks are inside blocks: they are still in their block after importing (Task 2).
4. The page closes while the chooser is open: nothing is shown or saved, and nothing throws (Task 3).
5. A name of 200 characters, or many problems, on a small screen with large text: the buttons can still be reached (Task 3).

---

### Task 1: From a file to a routine

**Files:** Create `app/lib/device/routine_file.dart`, `app/test/device/routine_file_test.dart`. Modify `app/pubspec.yaml`, `app/pubspec.lock`, the plugin files that Flutter generates in `app/linux` and `app/windows`, `app/lib/domain/routine_format.dart:22`, `app/lib/domain/routine_format_reader.dart:30`.

**Produces:**

```dart
const maxRoutineBytes = 1024 * 1024;               // routine_format.dart, was _maxBytes
typedef ChooseFile = Future<XFile?> Function();    // routine_file.dart, which also exports XFile
Future<XFile?> chooseRoutineFile();                // null when the person cancels
Future<ReadResult> readRoutineFile(XFile file);    // throws an Exception when it cannot be opened
```

- [ ] **Step 1:** Create the branch and commit the spec and this plan: `docs(routines): design and plan importing a routine`.
- [ ] **Step 2:** Run `flutter pub add file_selector:^1.1.0`.
- [ ] **Step 3: Write the failing tests** in `routine_file_test.dart`, with files made by `XFile.fromData`:

```dart
const valid = '{"format":"el-patron-routine","version":1,"name":"Mañana"}';
XFile fileOf(List<int> bytes) => XFile.fromData(Uint8List.fromList(bytes));
FormatIssue issueOf(ReadResult r) => (r as NotRead).problems.single.issue;

test('reads a routine in UTF-8', ...);          // (r as ReadRoutine).routine.name == 'Mañana'
test('reads one with a byte order mark', ...);  // [0xEF, 0xBB, 0xBF, ...utf8.encode(valid)]: the same name
test('refuses what is not text', ...);          // [0xFF, 0xD8, 0xFF, 0xE0]: FormatIssue.notJson
test('refuses an empty file', ...);             // []: FormatIssue.notJson
test('refuses a large one without reading it', ...);
    // a fake XFile whose length() is maxRoutineBytes + 1 and whose readAsBytes() fails the test: tooLarge
test('throws an Exception when the file is gone', ...); // XFile('/nowhere/routine.json'): throwsA(isA<Exception>())
```

- [ ] **Step 4:** Run `flutter test test/device/routine_file_test.dart`. Expected: it does not compile, `routine_file.dart` is missing.
- [ ] **Step 5:** Rename `_maxBytes` to the public `maxRoutineBytes`, and implement `routine_file.dart`. Bytes that are not UTF-8 give `NotRead` with one `notJson` problem, whose place is empty. `chooseRoutineFile` calls `openFile`, with an `XTypeGroup(label: 'JSON', extensions: ['json'])` everywhere but on Android, which filters by the types in section 4 of the spec.
- [ ] **Step 6:** Run the tests of the file and `test/domain/routine_format_test.dart`. Expected: PASS. Run `flutter build linux --debug`. Expected: it builds.
- [ ] **Step 7:** Commit: `build(routines): read a routine from a file of the system`.

### Task 2: Save it whole or not at all

**Files:** Modify `app/lib/data/routine_repository.dart`, `app/test/data/routine_repository_test.dart`.

**Produces:** `Future<void> RoutineRepository.add(Routine routine)`: saves the tasks of a routine that is new with all of them, then the routine, together.

- [ ] **Step 1: Write the failing tests**, with routines read by `readRoutine` from the third example of `docs/routine-format.md` (a block with two tasks inside, and Read at two hours) and from its second (supervision):

```dart
test('adds a new routine with its tasks', ...);
    // await routines.watch(r.id).first == r, for both
test('keeps the tasks of a block inside it', ...);
    // 'Stretch' and 'Send the report' have the blockEntryId of the entry of 'Work'
test('adds the same file twice as two routines', ...);
    // two readRoutine of the same text: 2 routines, 8 tasks, and no task id in both
test('adds nothing when it fails halfway', ...);
    // a trigger that aborts inserts in routine_entries: add throws, watchAll of tasks and routines are empty
test('changes nothing that was there', ...);
    // a stored task and routine with the names of the new ones are equal before and after
```

The week of the third example has 4 different tasks (Work, Stretch, Send the report and Read) and 5 entries.

- [ ] **Step 2:** Run `flutter test test/data/routine_repository_test.dart`. Expected: `add` is not defined.
- [ ] **Step 3:** Implement `add` inside one `_db.saving`: `TaskRepository(_db).save` for each different task by id, then `save(routine)`.
- [ ] **Step 4:** Run the tests again. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(routines): save a routine together with its new tasks`.

### Task 3: Import from the screen

**Files:** Create `app/lib/components/import_dialog.dart`, `app/test/screens/import_test.dart`. Modify `app/lib/screens/routines_screen.dart`, `app/lib/components/schedule_text.dart`, `app/lib/l10n/app_en.arb`, `app/lib/l10n/app_es.arb` and what `gen-l10n` writes, `README.md`.

**Consumes:** `ChooseFile`, `chooseRoutineFile`, `readRoutineFile`, `RoutineRepository.add`.

**Produces:**

```dart
RoutinesScreen({..., ChooseFile chooseFile = chooseRoutineFile});
String? daysText(Set<int> weekdays, AppTexts t);   // schedule_text.dart, was _days
Future<bool> askImport(BuildContext context, Routine routine, {required bool nameTaken});
Future<void> showNotRead(BuildContext context, List<FormatProblem> problems);
String issueText(FormatIssue issue, AppTexts t);
```

**Texts:**

| Key | English | Spanish |
|---|---|---|
| `importRoutine` | Import | Importar |
| `importQuestion(name)` | Import "{name}"? | ¿Importar "{name}"? |
| `importSummary(tasks, days)` | {tasks}, {days}. | {tasks}, {days}. |
| `importAdds` | It is added as a new routine. Nothing you have changes. | Se agrega como rutina nueva. No cambia nada de lo que ya tienes. |
| `importNameTaken` | You already have a routine with this name. | Ya tienes una rutina con este nombre. |
| `routineNotImported` | The routine was not imported | La rutina no se importó |
| `fileNotOpened` | The file could not be opened | No se pudo abrir el archivo |
| `fileNotUsable` | This file cannot be imported | Este archivo no se puede importar |
| `moreProblems(count)` | And 1 more problem. / And {count} more problems. | Y 1 problema más. / Y {count} problemas más. |
| `issueNotJson` | It is not a valid JSON file | No es un archivo JSON válido |
| `issueTooLarge` | It is larger than 1 MB | Pesa más de 1 MB |
| `issueNotARoutine` | It is not a routine of El Patrón | No es una rutina de El Patrón |
| `issueNewerVersion` | It needs a newer version of the app. Update it and try again | Necesita una versión más nueva de la app. Actualízala e inténtalo de nuevo |
| `issueMissing` | It is missing | Falta |
| `issueWrongType` | It has the wrong kind of value | El tipo de valor no es correcto |
| `issueUnknownValue` | It is not one of the possible values | No es uno de los valores posibles |
| `issueOutOfRange` | The number is too low or too high | El número es muy bajo o muy alto |
| `issueTooLong` | The text is too long | El texto es muy largo |
| `issueTooMany` | There are too many | Hay demasiados |
| `issueNotAllowedHere` | It cannot go here | No puede ir aquí |
| `issueBadSchedule` | The schedule is not valid | El horario no es válido |
| `issueBadSupervision` | The times of the supervision are not valid | Los tiempos de la supervisión no son válidos |

- [ ] **Step 1: Write the failing tests** in `import_test.dart`, with an in-memory database as in `routine_test.dart` and a `chooseFile` that returns `XFile.fromData`:

```dart
testImport('imports a file and opens it', ...);
    // from the empty state: tap 'Import'; 'Import "My week"?', '5 tasks, Mon to Sat.'; nothing stored yet;
    // tap 'Import' of the dialog: one routine and 4 tasks stored, RoutineScreen shown, no activation
testImport('cancelling the chooser does nothing', ...);  // null: no dialog, no toast, nothing stored
testImport('cancelling the summary saves nothing', ...);
testImport('says when the name is taken, and still imports', ...);  // stored 'my WEEK': the notice, then 2 routines
testImport('lists the first 5 problems and counts the rest', ...);
    // 7 tasks without a name: 'tasks[0].name: It is missing' to tasks[4], not tasks[5], 'And 2 more problems.'
testImport('says only why, without places, for the whole file', ...);  // notJson, notARoutine, newerVersion
testImport('says when the file cannot be opened', ...);  // chooseFile throws PlatformException: the toast, and Import works again
testImport('says when it cannot be saved', ...);  // a repository whose add throws: 'The routine was not imported', nothing stored
testImport('shows nothing when the page closed meanwhile', ...);  // complete the chooser after replacing the page: no exception
testImport('everything is reachable', ...);
    // inEveryLanguage at 320 by 568 and 200% text: a 200-letter name taken, and 7 problems; expectReachableControls and tap the last button
test('every issue has its own text', ...);  // FormatIssue.values in both languages: all different
```

The third example is due Monday to Saturday, so its summary is `5 tasks, Mon to Sat.` The days are those of every `routine.scheduleOf(entry)`. Without any, the summary is only the task count and a period.

- [ ] **Step 2:** Run `flutter test test/screens/import_test.dart`. Expected: it does not compile, `chooseFile` is not a parameter.
- [ ] **Step 3:** Add the texts to both `.arb` files and run `flutter gen-l10n`.
- [ ] **Step 4:** Implement `import_dialog.dart` over `showAppDialog`. The action of `askImport` is a primary button, not the destructive one of `confirm`; `showNotRead` has only "Close". `notJson`, `tooLarge`, `notARoutine` and `newerVersion` show no place; the others are `place: text`, one per line.
- [ ] **Step 5:** Add the import to `RoutinesScreen`, with the icon `LucideIcons.upload`: a `BandAction` before "New routine", and the `more` of the `EmptyState`. One `write(fileNotOpened, ...)` chooses and reads; a second `write(routineNotImported, ...)` asks and saves with `add`; then `_open(id)`. Names are compared trimmed and in small letters. Check `mounted` after each wait before using the context.
- [ ] **Step 6:** Run `flutter test`. Expected: PASS, with `no_written_text_test.dart`, `texts_test.dart` and the layout tests of the screens that now have one more button.
- [ ] **Step 7:** Add to `README.md` one paragraph: how to import, that it is added as a new routine, and a link to `docs/routine-format.md`.
- [ ] **Step 8:** Commit: `feat(routines): import a routine from a file`.

### Task 4: Try it for real

- [ ] **Step 1:** Validate `/home/monkeyden8oy/mi-rutina.el-patron.json` with `readRoutineFile`, then `add` it to a temporary database outside the repository. Expected: 38 entries, and the routine read back is equal.
- [ ] **Step 2:** Run `flutter build linux --release`. Expected: it builds.
- [ ] **Step 3:** The user opens the app with their account and imports the file: signing in is theirs to do. Check with them the summary, the plan of today and the gym supervision.
- [ ] **Step 4:** Report what was not tried: Android and Windows, unless there was a device at hand.
