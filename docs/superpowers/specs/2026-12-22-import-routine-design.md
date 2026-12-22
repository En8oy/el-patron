# Import a routine from a file: design

Extends [the design of the routine format](2026-12-17-supervised-tasks-design.md#4-the-standard-format), which left the buttons for later. **[User]** marks what the user decided; **[Proposal]** marks our calls.

## 1. Why

The user has their whole week written in the standard format, 38 entries, and wants it in the app without typing it. [User]

**It would be a failure if:** an import changed or deleted what the person already has; a failure left half a routine or loose tasks; or a refused file did not say what to correct.

## 2. Scope

**Now:** choose a file, see what it has, and save it as a new routine. On Linux, Windows and Android.

**Later, not in this design:** pasting text; opening a file with El Patrón from the system; exporting and sharing; replacing or merging with an existing routine; monthly schedules.

## 3. What the person sees

**Import** is in the band of Routines, beside "New routine", and beside "Create routine" while there are none. [Proposal]

1. It opens the file chooser of the system. Cancelling it does nothing.
2. A valid file opens a dialog. Nothing is saved yet:

       Import "Mi semana"?
       38 tasks, every day.
       It is added as a new routine. Nothing you have changes.
       You already have a routine with this name.     <- only when true
                                   [Cancel]  [Import]

3. "Import" saves it and opens the routine. It does not start to play: the person presses Play when they want. [Proposal]

With the same name it can still be imported, and both stay: names are not unique. [Proposal]

A file that cannot be used opens a dialog with the reason, and nothing is saved:

- Each problem has its place, such as `tasks[1].schedule`, and what is wrong in the language of the app. The first 5 are shown, and how many more there are. [Proposal]
- A newer version says to update the app. A file that is too large, is not JSON or is not a routine says only that, without places.
- A file that cannot be opened, or a chooser that fails, says so and can be tried again.

If saving fails, the app says that the routine was not imported, as with the other actions of the screen.

## 4. How it works

- **Choosing:** `file_selector`, from the Flutter team, which covers the three platforms. It sits behind a small interface in `lib/device`, so that tests need no system dialog. On PC it filters by `.json`. On Android it filters by type: `application/json`, `text/plain` and `application/octet-stream`, because other apps send JSON as any of those. Photos and videos cannot be chosen, and the reader refuses what is not a routine.
- **Reading:** the size is checked against the 1 MiB of the format. On PC this comes before reading the content. On Android the chooser reads the file first, so a very large file of those types can still fill the memory. Then the bytes are decoded as UTF-8, where a failure counts as not JSON, and go to `readRoutine`, which only gains the total count of problems.
- **Saving:** a new method of `RoutineRepository` saves the new tasks and then the routine in one transaction: everything or nothing. The reader gives new identifiers, so it cannot touch existing rows.
- **Sync:** an imported routine is made of ordinary rows, so it reaches the other devices of the account like any other.
- **Texts:** in English and Spanish, one for each `FormatIssue`.

No change to the format, the database or the server.

## 5. Approaches

- **A. Choose a file (chosen by the user).** What they asked for, on PC and phone. Adds one dependency.
- **B. A file, and also pasting text.** Handy when an AI writes the routine on the phone, but it is another screen.
- **C. Open the file with El Patrón from the system.** Handy for a file received in a chat, but each platform needs its own setup.

B and C can come later over the same reading, dialog and saving.

## 6. Testing

- Saving: the routine read back equals the one of the file, blocks and supervision included; a failure halfway leaves no task and no routine; importing twice gives two independent routines.
- Screen: a valid file, cancelling the chooser and the dialog, a repeated name, each kind of refusal, more than 5 problems, a file that cannot be opened, and a failure to save. In both languages, at 200% text and 320 px.
- By hand on Linux, with the real file of the user, which stays out of the repository. Android and Windows are tried when there is a device at hand, and what was not tried is said.
