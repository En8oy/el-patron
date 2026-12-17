# Supervised tasks and the routine format: design

Extends [the approved design](2026-12-15-el-patron-design.md). **[User]** marks what the user decided; **[Proposal]** marks our calls.

## 1. Why

- People should really do a task, not only mark it done: "the boss is behind you, watching". [User]
- It is for any task: study, exercise, cleaning. [User] So nothing is called a "set"; a task has **parts**.
- The biggest dream for the app is that people share their routines, whole or only one day, and that others import and do them. [User] That needs one standard format from the start. [User]
- This is a quick first version. [User]

## 2. Scope

**Now:**

1. Supervised tasks: choosing the parts, sharing out the time, and the screen where El Patrón leads the person through them.
2. The standard format: its documentation, and tested code that writes, reads and checks it. Nothing on screen uses it yet.

**Later, not in this design:** buttons to copy, import, export or share; "copy instructions for the AI"; MCP [User: all of these]; saving what was done, sessions and history (plan 1C); alerts that open the supervision (plan 1B); counting repetitions with sensors; supervised tasks in the bank.

**It would be a failure if:** a simple task became harder to create; the rest ended without the person noticing; or a file from another person could change or delete what one already has.

## 3. Supervised tasks

### 3.1 In the form of a task

A task is simple, as today, until the person turns on **Supervisión del patrón** / **Supervised by El Patrón**. [User] Then the form shows, in place of the goal and the steps:

| Field | Rule |
|---|---|
| Total time | Optional. Minutes and seconds. Includes the rests. |
| Rest after each part | Minutes and seconds; 0 means none. There is none after the last part. |
| Parts | At least one. Each has a name, repetitions, its own time and its own rest, all optional, but it needs a name or repetitions. |
| When the time of a part ends | **Move on** (default) or **Wait for me**. [User: that the person chooses] |

- Parts can be added, duplicated, removed and moved up or down.
- Turning it on for the first time makes one part from each step. While the form is open, turning it off brings back the goal and the steps as they were, and on again the parts.
- A saved task has either a goal and steps, or supervision, never both.
- The form always shows the time of each part and the total, as they change.

### 3.2 Sharing out the time

The person gives each part its time, or a total that the app shares out, or a mix. [User] The rules [Proposal]:

1. Take from the total the rests and the parts with their own time.
2. The parts without a time share what is left: by repetitions when all of them have some, equally otherwise.
3. Seconds are whole. Those left over by rounding go one each to the first parts that share, so the sum is always exact.
4. Without a total, every part needs its own time, and the total is the sum.
5. When every part has its own time, a total is not needed: the form shows the sum and ignores the one typed.

| Example | Result |
|---|---|
| English: 30 min, 3 parts, 3 min of rest | 30 − 6 = 24, so 8:00 each |
| Ladder: 6 min, parts of 3, 4, 5, 6 and 7, 15 s of rest | 5 min for 25 repetitions: 0:36, 0:48, 1:00, 1:12, 1:24 |
| Legs: 3 parts of 1 min with their own time, 2 min of rest | 7:00 in total |

Saving is refused, saying why, when there are no parts, a part has no name and no repetitions, a time is missing, or a part gets less than 5 seconds. Limits: 50 parts, 4 hours for a part or a rest, and 12 hours in total.

### 3.3 Starting

A **Start** button [Proposal]:

- in Today, on each row of a supervised task, also when its time passed. A block has none: it can be supervised, but only starts from its form.
- in the form of a saved supervised task, so it can be tried without a routine. With unsaved changes it is hidden.

Today shows "5 parts, 6 min" as the detail of the task, where a simple one shows its goal.

### 3.4 The supervision screen

A page of its own, covering the bar:

```
Escalón                     Escalón
Parte 2 de 5                Descanso

     4 reps                     0:12
      0:31                  Sigue: 5 reps

[ Ya terminé ]              [ Saltar descanso ]
[ +1 minuto ] [ Pausa ]     [ +1 minuto ] [ Pausa ]
Salir                       Salir
```

- It opens with a count of 5 seconds, so there is time to put the phone down.
- Rests always end by themselves and the next part starts. [User]
- **Move on:** at 0:00 the rest starts. **Wait for me:** the clock goes on counting the extra time, and El Patrón insists every 30 seconds until "Done".
- "Done" ends a part early. In less than a third of its time, El Patrón doubts it with a line, without stopping anything.
- El Patrón has lines for the start, the parts, the rests, the doubts, the insistence and the end, written for each language, with the character of section 4.3 of the main design.
- The end shows the parts done, the time spent and the time away. Leaving before asks for confirmation, and pauses meanwhile.
- **Sound:** a short sound at the start and end of each part and rest and in the last 3 seconds, and vibration on Android, because the phone may be on the floor. They are included with the app and work offline.
- **Screen:** it stays on while the supervision is in front, not while paused.
- **Time** comes from the clock, not from counting ticks, so a slow app never falls behind.
- **Leaving the app never pauses or punishes.** The supervision goes on with its sounds, so that a person can change the music at the gym or study in another app. [User]
  - **On Android** a permanent notification, like the one of a music player, shows the part or rest, its countdown and three buttons: "Done" or "Skip rest", "Pause" or "Go on", and "+1 minute". [User: the notification and its buttons; Proposal: which ones] Touching it returns to the supervision. It needs a foreground service, and goes on with the phone locked. Without permission for notifications, the app says what will be missing and the supervision works all the same.
  - **On PC** it goes on while the window exists: behind another, minimized or in another workspace. There is no notification.
- **Music keeps playing:** the sounds of the supervision lower it for a moment and never stop it, and the notification does not take the place of the music player's.
- **Time away.** The end shows how long the person was out of the app during the parts. [User] It is a fact, not a scolding, because they may have been studying there. [Proposal] Rests, pauses and a locked phone do not count. On PC, away means that the window does not have the focus. Which apps were open, such as YouTube, arrives with usage tracking (stage 3), which needs its own permission.
- Closing the app, also from the recent apps of Android, ends the supervision. Nothing is saved: **finishing does not mark the task as done in Today yet.** That arrives with sessions and history.

It follows the accessibility rules of [the visual design](../design/stage-1a.md): 200% text, 320 px, both languages. Screen readers hear each change of part, not each second.

## 4. The standard format

A JSON file in UTF-8 that describes a routine, whole or of some days. The same one is for people sharing, for an AI writing it and for MCP. [User] Names are in English, hours are `HH:MM` and durations are in seconds. [Proposal]

```json
{
  "format": "el-patron-routine",
  "version": 1,
  "name": "Mi semana",
  "tasks": [
    {
      "name": "Tomar agua",
      "schedule": { "days": ["mon", "tue"], "everyMinutes": 60, "from": "09:00", "to": "16:00" }
    },
    {
      "name": "Escalón",
      "type": "exercise",
      "messages": ["El piso te espera."],
      "schedule": { "days": ["tue"], "times": ["18:00"], "reminderMinutes": 10 },
      "supervision": {
        "totalSeconds": 360,
        "restSeconds": 15,
        "whenTimeEnds": "advance",
        "parts": [{ "reps": 3 }, { "reps": 4 }, { "reps": 5 }, { "reps": 6 }, { "reps": 7 }]
      }
    },
    {
      "name": "Trabajo",
      "schedule": { "days": ["mon"], "block": true, "from": "08:00", "to": "16:00" },
      "tasks": [
        { "name": "Estirarme", "goal": { "minutes": 5 }, "schedule": { "timesPerDay": 3 } }
      ]
    }
  ]
}
```

| Field of a task | Value |
|---|---|
| `name` | Required |
| `type` | `study`, `exercise` or `other` (default) |
| `goal` | `{ "minutes": n }` or `{ "reps": n }`. Not with `supervision` |
| `closing` | `requiredNote`, `optionalNote` or `quantity`. By default, the one of the type |
| `messages`, `steps` | Lists of texts. `steps` not with `supervision` |
| `schedule` | `days`, plus exactly one of `times`, `everyMinutes`, `timesPerDay` or `"block": true`; `from` and `to` for the last three; `reminderMinutes` optional. Without it, the task never alerts |
| `supervision` | `parts` is required; `totalSeconds`, `restSeconds` (default 0) and `whenTimeEnds` (`advance`, the default, or `wait`) are optional. A part has `name`, `reps`, `seconds` and `restSeconds` |
| `tasks` | Only in a block: the tasks inside. They can leave out `days`, `from` and `to`, and then take those of the block. No block inside another |

**Writing.** It writes a whole routine, or only some weekdays: the tasks due on them, with their `days` cut to those, and the blocks around them. It writes the schedule of each task as it is in that routine, so one that takes its hours from its block still does. A task due on a day that its block does not have is written outside the block, with all its days and hours; so is one whose block is no longer a block, or that is a block itself. What the limits or the rules below do not allow, such as an incomplete schedule, is returned as a list of problems in place of the file, so the app never writes a file that it cannot read. It never writes identifiers, dates, which routine plays, settings, or anything about what the person did.

**Reading.** It returns a new routine with new tasks, or every problem found, each with its place, such as `tasks[1].supervision.parts[0]`, so that a person or an AI can correct them. It never reads half a file, saves nothing by itself, and never touches what already exists. Equal tasks that differ only in their schedule become one task: the first complete schedule is its usual one and the others belong to their entries. When one of them has no schedule, the task has no usual schedule, and every schedule belongs to its entry: otherwise that one would start to alert. One that takes days or hours from its block always belongs to its entry, because a usual schedule needs its own.

**Versions.** A newer `version` is refused, saying that the app must be updated. Unknown fields of version 1 are ignored. A change that old apps would misunderstand raises the version.

**Files from others are not trusted.** Everything is checked with the same rules as the forms, all text is shown as plain text, and there are limits: 1 MB, 200 tasks, 200 characters for a name, 1,000 for a message or step, and 50 messages or steps per task.

`docs/routine-format.md` documents it with examples that the tests read, so it cannot go out of date. That page is also what will be given to an AI later.

## 5. Approaches

For getting routines in and out:

- **A. A file in a standard format, with copy and paste later (chosen by the user).** Free, works offline and with any AI, and MCP and sharing can use the same format and checks. The person copies and pastes by hand.
- **B. An AI inside the app.** More comfortable, but needs internet, a server and money for each use.
- **C. MCP from now.** Needs accounts and sync, from stage 2, to work well on the phone.

For storing the parts: as one JSON column of the task, like the frequency of a schedule (chosen: parts only exist with their task, and sync keeps treating a task as one row), or as a table of their own, which adds sync conflicts between the parts of one task for no gain.

## 6. Testing

- Sharing out the time: each example above, rounding, mixes, and what is refused.
- The course of a supervision, with a fake clock: moving on, waiting, pausing, adding a minute, skipping a rest, finishing early, the buttons of the notification, and the time away.
- The format: writing and reading again gives the same routine; one test for each rule; files that are broken, too large, newer or hostile.
- An existing database opens with all its tasks, simple as before.
- Both languages, 320 px and 200% text, for the form and the supervision.
- By hand on CachyOS and the Xiaomi: the sounds over music, the vibration, the screen staying on, and the notification with its buttons, also with the phone locked for several minutes, because Xiaomi restricts background apps.

## 7. Left to the builder

The packages or native code for sound, the notification and keeping the screen on, the sounds themselves, the exact texts, and how the screens are divided into components. The order is: the parts and their time, the form, the supervision screen, the notification on Android, and the format.
