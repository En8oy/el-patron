# The El Patrón routine format

El Patrón is an app that reminds a person of their tasks and can lead them
through each one. This format describes one routine: the tasks of a week, or of
some of its days, and when each one is due.

**If you are an AI writing a routine:** answer with only the JSON object. No text
before or after it, and no comments inside it. Write the names and messages in
the language of the person.

The file is JSON in UTF-8, of 1 MiB (1,048,576 bytes) at most. All numbers are
whole, without quotes or decimals. Leave out an optional field that you do not
need: never write `null`. Fields that are not on this page are ignored.

## The routine

| Field | Value |
|---|---|
| `format` | Required. Always `"el-patron-routine"` |
| `version` | Required. Always `1` |
| `name` | Required. The name of the routine, up to 200 characters |
| `tasks` | List of tasks, up to 200, counting the ones inside blocks. Empty by default |

## A task

Only `name` is required.

| Field | Value |
|---|---|
| `name` | Up to 200 characters |
| `type` | `"study"`, `"exercise"` or `"other"` (default) |
| `goal` | What to reach each time: `{ "minutes": 30 }` or `{ "reps": 20 }`, one of the two, from 1 to 10,000. Not with `supervision` |
| `steps` | List of what to do, in order: up to 50 texts of 1,000 characters. Empty by default. Not with `supervision` |
| `messages` | List of what the app says to push the person: up to 50 texts of 1,000 characters. Empty by default |
| `closing` | What the app asks at the end: `"requiredNote"`, `"optionalNote"` or `"quantity"`. By default, `requiredNote` for `study`, `quantity` for `exercise` and `optionalNote` for `other` |
| `alert` | How the app alerts: `"fullScreen"` covers the screen, `"notification"` is a normal notification. By default, `fullScreen` for `study` and `exercise`, and `notification` for `other`. Leave it out, unless the person asks for one of them |
| `schedule` | When it is due. Without it, the task never alerts |
| `supervision` | The parts that the app leads the person through, one by one. Without it, the task is simple |
| `tasks` | The tasks inside a block. Only when its `schedule` has `"block": true` |

Spaces around a text are removed, and then it cannot be empty. Texts have no tabs
or other control characters; only `messages` can have new lines, as `\n`.

Tasks that are equal in everything but `schedule` and `tasks` become one task
that is due at all those times. Use that to do the same thing at different hours
on different days.

## `schedule`

`days`, and exactly one of the four ways to repeat:

| Field | Value |
|---|---|
| `days` | List of `"mon"`, `"tue"`, `"wed"`, `"thu"`, `"fri"`, `"sat"` and `"sun"`. At least one |
| `times` | One way: a list of exact times, such as `["08:00", "20:30"]`. Without `from` and `to` |
| `everyMinutes` | Another: every so many minutes, from 5 to 10,000. It starts at `from` and does not go past `to` |
| `timesPerDay` | Another: how many times a day, from 1 to 10,000, spread evenly from `from` to `to`, both included. One time is at `from` |
| `block` | Another: `true` makes the task a block, a span of the day such as work or school, with other tasks inside. It is due once, at `from` |
| `from`, `to` | The hours for the last three ways. Both are required, and `to` is later than `from` on the same day |
| `reminderMinutes` | Optional. An early warning, from 1 to 1,440 minutes before |

Times are `"HH:MM"` with 24 hours and two digits each, from `"00:00"` to
`"23:59"`. Alerts of a task must be at least 5 minutes apart.

**Inside a block**, a task can leave out `days`, and then it takes those of the
block. It can also leave out `from` and `to` together, and take its hours. It
still needs one of `times`, `everyMinutes` or `timesPerDay`. The days and hours
that it does have can be outside those of the block: it is due when it says. A
block cannot be inside another.

## `supervision`

The app goes through the parts in order, with a countdown for each part and each
rest. Use it when the person wants to be led: sets of exercise, study sessions,
cleaning room by room. All times are in **seconds**.

| Field | Value |
|---|---|
| `parts` | Required. From 1 to 50 parts |
| `totalSeconds` | Time for everything, rests included, from 5 to 43,200 (12 hours). Required when a part has no `seconds` |
| `restSeconds` | Rest after each part but the last, from 0 to 14,400 (4 hours). 0 by default |
| `whenTimeEnds` | `"advance"` (default) goes on by itself when the time of a part ends; `"wait"` waits until the person says that they finished |

Each part needs `name`, `reps` or both:

| Field of a part | Value |
|---|---|
| `name` | Up to 200 characters |
| `reps` | Repetitions, from 1 to 10,000 |
| `seconds` | Its own time, from 5 to 14,400 (4 hours) |
| `restSeconds` | The rest after this part, in place of the common one, from 0 to 14,400 |

**How the time is shared out:**

1. The rests and the parts with their own `seconds` are taken from `totalSeconds`.
2. The parts without `seconds` share what is left: in proportion to their `reps`
   if all of them have some, or equally if not. Seconds left over by rounding go
   to the first ones.
3. If every part has its own `seconds`, `totalSeconds` is not used. Leave it out:
   if it is there, it must still be in its range.

Each part must get from 5 seconds to 4 hours, and everything together, with the
rests, at most 12 hours.

For example, 360 seconds with 15 of rest and parts of 3, 4, 5, 6 and 7 `reps`:
the four rests take 60, and the 300 left are 12 for each of the 25 repetitions.
The parts get 36, 48, 60, 72 and 84 seconds.

## Examples

### A simple day

```json
{
  "format": "el-patron-routine",
  "version": 1,
  "name": "Quiet Sunday",
  "tasks": [
    {
      "name": "Drink water",
      "schedule": { "days": ["sun"], "everyMinutes": 120, "from": "09:00", "to": "21:00" }
    },
    {
      "name": "Walk",
      "type": "exercise",
      "goal": { "minutes": 30 },
      "messages": ["The sofa will still be there.", "Shoes on.\nNow."],
      "schedule": { "days": ["sun"], "times": ["10:30"], "reminderMinutes": 15 }
    },
    {
      "name": "Plan the week",
      "closing": "requiredNote",
      "steps": ["Look at the calendar", "Choose three things that matter"],
      "schedule": { "days": ["sun"], "times": ["19:00"] }
    }
  ]
}
```

### A supervised ladder and study session

The ladder shares its time by repetitions. The study session is 30 minutes: two
rests of 3, the review with its own 4 minutes, and 10 for each of the other two.

```json
{
  "format": "el-patron-routine",
  "version": 1,
  "name": "Martes con el patrón",
  "tasks": [
    {
      "name": "Escalón de lagartijas",
      "type": "exercise",
      "messages": ["El piso te espera."],
      "schedule": { "days": ["tue"], "times": ["18:00"], "reminderMinutes": 10 },
      "supervision": {
        "totalSeconds": 360,
        "restSeconds": 15,
        "parts": [{ "reps": 3 }, { "reps": 4 }, { "reps": 5 }, { "reps": 6 }, { "reps": 7 }]
      }
    },
    {
      "name": "Estudiar inglés",
      "type": "study",
      "schedule": { "days": ["tue"], "times": ["20:00"] },
      "supervision": {
        "totalSeconds": 1800,
        "restSeconds": 180,
        "whenTimeEnds": "wait",
        "parts": [
          { "name": "Vocabulario" },
          { "name": "Escuchar un pódcast" },
          { "name": "Repasar", "seconds": 240 }
        ]
      }
    }
  ]
}
```

### A week with a block

Stretching takes its days and hours from work, the report is only on Fridays, and
reading is the same task at two different hours.

```json
{
  "format": "el-patron-routine",
  "version": 1,
  "name": "My week",
  "tasks": [
    {
      "name": "Work",
      "schedule": {
        "days": ["mon", "tue", "wed", "thu", "fri"],
        "block": true,
        "from": "09:00",
        "to": "17:00"
      },
      "tasks": [
        { "name": "Stretch", "goal": { "minutes": 5 }, "schedule": { "timesPerDay": 3 } },
        { "name": "Send the report", "schedule": { "days": ["fri"], "times": ["16:00"] } }
      ]
    },
    {
      "name": "Read",
      "type": "study",
      "goal": { "minutes": 20 },
      "schedule": { "days": ["mon", "wed"], "times": ["21:00"] }
    },
    {
      "name": "Read",
      "type": "study",
      "goal": { "minutes": 20 },
      "schedule": { "days": ["sat"], "times": ["11:00"] }
    }
  ]
}
```

## Usual mistakes

The app refuses a file with any mistake, and gives the place of each one, such as
`tasks[1].supervision.parts[0].seconds`. Lists count from 0.

- Text or a code fence around the JSON, comments, or a comma after the last item.
- Numbers in quotes or with decimals: `60`, not `"60"` or `60.0`.
- Minutes where seconds go: 3 minutes of rest are `"restSeconds": 180`.
- Times such as `"8:00"`, `"8 am"` or `"24:00"`: write `"08:00"` or `"23:59"`.
- Days in another language or with capitals: `"mon"`, not `"lunes"` or `"Mon"`.
- `times` and `everyMinutes` together, or a `schedule` with `days` alone.
- `from` and `to` with `times`, or one without the other.
- Hours past midnight, such as from `"22:00"` to `"02:00"`: write two tasks.
- `goal` or `steps` together with `supervision`: make each step a part.
- A part without `seconds` when there is no `totalSeconds`.
- A `totalSeconds` that the rests use up, so that the parts get nothing.
- `tasks` in a task that is not a block, or a block inside a block.
