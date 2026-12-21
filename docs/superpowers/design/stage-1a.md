# Stage 1A visual design

## Direction: dance poster

El Patrón is a boss who shouts, so the app looks like a poster for a dance
night: a loud yellow band with a fat title on a clean ground, big controls
and hard 2px outlines on fields and outline buttons. Light mode is white and
yellow with a crimson action color. Dark mode swaps the roles: a dark brown
ground, a crimson band and a yellow action color. The code is
`app/lib/theme.dart`.

This file describes the screens of plan 1A as they are. The alert screen and
the drawing of the boss belong to plan 1B. What else comes later is under
[Later plans](#later-plans).

## Colors

Screens never write a hex value. They read `ShadTheme.of(context).colorScheme`
and, for the band, the `band` and `bandForeground` getters of the
`PatronColors` extension.

| Role | Light | Dark |
|---|---|---|
| Ground (`background`) | #FFFFFF | #1B1208 |
| Ink (`foreground`) | #1B1208 | #FFF3D1 |
| Muted text (`mutedForeground`) | #5E5140 | #D6C39A |
| Header band (`band`, text `bandForeground`) | #FFC31F, ink | #D10050, white |
| Block card (`card`, `secondary`, `muted`, `accent`) | #FFF0C2 | #3A2912 |
| Popover (`popover`) | #FFFFFF | #3A2912 |
| Primary action (`primary`, text `primaryForeground`) | #D10050, white | #FFC31F, #1B1208 |
| Borders (`border`, `input`) | #1B1208 | #8A7443 |
| Focus ring (`ring`) | #D10050 | #FFC31F |
| Destructive (`destructive`, text `destructiveForeground`) | #8F2D00, white | #FF8A65, #1B1208 |

Primary marks the one thing to do next. Destructive is for deleting and
stays distinct from primary: a rust brown in light mode, a salmon in dark
mode, both readable as text on the ground.

## Type

Titles use Chango 400. Everything else uses Archivo, weights 400 to 700.
Both are bundled, with their OFL licenses, in `app/assets/fonts`.

| Style | Font | Size | Use |
|---|---|---|---|
| `h1` | Chango | 32 | Screen title in the band |
| `h2` | Chango | 22 | Section and dialog titles |
| `h3` | Chango | 21 | Block title, smaller section titles |
| `h4` | Archivo 700 | 17 | Subheading, the time of a row; at 96, the time of a supervision |
| `large` | Archivo 600 | 17 | Row title |
| `p` | Archivo 400 | 17 | Body, input text |
| `lead` | Archivo 400 | 16 | Band subtitle |
| `list` | Archivo 400 | 16 | The alert times in the schedule summary |
| `small` | Archivo 600 | 15 | Labels, buttons |
| `muted` | Archivo 400 | 14 | Row details, muted color |

The text theme has no tabular figures. The places where times line up or run ask
for them: the time column of a row, the alert times of the schedule summary, and
the times of a supervision.

## Spacing and shape

- Spacing mostly uses these steps: 5, 8, 12, 14, 16, 24, and 20 between the parts of the schedule
  editor. Screen side padding is 24.
- Corner radius 14 on buttons, inputs, dialogs and cards.
- Borders are 2px, in the border color, on inputs, selects, outline buttons,
  choices that are not selected and dialogs. Filled and ghost buttons, block
  cards and notes have none.
- Buttons are 44 high (`sm` and regular) or 54 for a primary call to action
  (`lg`), and icon buttons 44 by 44. Inputs are at least 44 high, and choices
  and days at least 46.
- A row is at least 60 high. An item of the bar is at least 56 high.
- The band has 28 top and 22 bottom padding, the title at 32 with a 1.08
  line height.
- The block card sits inside the list, 10 wider on each side than the rows,
  and holds the block title, its hours and its rows.
- A problem is a notice with a warning icon and a 2px border in the destructive
  color. Something only good to know is a note: an info icon and text on the
  block card color.

## Layout

The app has four sections: Today, Routines, Library and Settings. The pages opened
from them, such as a routine or a task, cover the bar.

Every screen exists in English and Spanish, which is often longer. Text wraps and
buttons grow; no text is shortened to fit.

### Phone

One column, 24 side padding, the band at the top, and a bottom bar with Today,
Routines, Library and Settings.

- **Signing in**: what the app shows without an account. The band has the name of
  the app and why it needs an account. Below, an outline `lg` button for Google, a
  line with "or", the email and the password, Sign in, primary and `lg`, an
  outline button to create an account and a ghost one for a forgotten password.
  The other steps have a title in the voice of El Patrón, what to do in plain
  words below it, and a button to go back. A password has an eye beside it that
  shows and hides it. A problem goes below its field, or above the primary button
  when it is about none. While the browser is open for Google, a note and Cancel
  take the place of the form. Content is capped at 480 and centered. It has no bar.
- **Today**: the band has the next task and its time as title, the routine that
  plays and until when, the date, and a button to switch routine. Rows below show
  time, name and detail, and mark the next alert and those that passed. A block
  is a block card around its rows. When tasks will not alert, a notice above
  them says so. A supervised task has an outline Start button below its row, also
  when its time has passed. A block has none.
- **Settings**: band with the title. The language is a choice between the one of the
  system, English and Español, each language in its own words. The appearance is a
  choice between the one of the system, light and dark. A choice is saved at once,
  on this device only, and the whole app changes with it.
- **Routines**: band with the title and a button for a new routine. Each row
  opens its routine, with Play or Pause, Duplicate and Delete below it. The one
  that plays sits on a card and says until when.
- **Library**: band with the title and buttons for a new task and the task bank.
  A list of tasks, one row each, with the goal and the routine count as detail.
  Tapping a row opens TaskForm.
- **Task bank**: band with the title and a button to go back. A search and a
  select of the category, capped like the fields of a form, above the tasks by
  category. The search ignores capitals and accents, finds the start of any word
  of a task or category, and leaves out the categories with nothing to show.
  When nothing matches, it says so and offers to show every task again. The
  choice of a task for a routine has the same list below the library.
- **TaskForm with ScheduleEditor**: band with the title. A single column of
  labelled fields. The editor shows how often (a select: exact times, every so
  many minutes, times a day or time block), the numbers and hours of that
  choice, the days as seven toggles, the reminder, and a summary card with the
  alerts of a day. Cancel and Save sit at the bottom; Save is wider and primary.
  After the type, a choice with hints says whether the task is simple or
  supervised by El Patrón. Supervised, the goal and the steps give way to the
  total time, the rest after each part, the parts and what happens when the time
  of one ends. A duration is two small inputs, minutes and seconds, each with its
  unit beside it. Each part sits on the block card color, with its number and the
  time it gets at the top, its name and repetitions, and four icon buttons to move
  it up or down, duplicate it and remove it. Its own time and rest open with an
  outline button, or are open already when it has them. A part without a
  time yet shows none, and then the total below the parts only counts them. A
  problem goes inside the part it is about. A saved supervised task has an outline
  Start button above the fields, which hides while there are unsaved changes.
- **Supervision**: a page of its own that Start opens. The band has the task, and
  below it "Get ready", the part such as "Part 2 of 5", "Rest" or "Finished".
  Under it, centered, what to do as a heading and the time left, very large. In a
  rest and before the first part, the time comes first and then what is next. In
  extra time it counts up after a plus, and paused it takes the muted color. What
  El Patrón says is on the block card color, with a note below when there will be
  no notification. The buttons stay at the bottom: Done or Skip rest, primary and
  `lg`; "+1 minute" and Pause side by side, or below each other before a label
  breaks; and Leave, a ghost button. Paused, only Go on, primary, and Leave are
  left. With little height or large text all of it scrolls, with the buttons right
  below the time and El Patrón after them. The end has the parts done, the total
  time, the time out of the app if there was any, and Close. Content is capped at
  640.
- **Routine**: band with the routine name, and buttons to go back, play or pause
  it and rename it. Each block is a block card with its title, its days and
  hours and its tasks; the other tasks are rows between them, by time. One
  outline button at the end adds a task. There is none for blocks, because a
  block is a task whose schedule is a time block.
- **Schedule of a task in a routine**: band with both names. It says where the
  schedule comes from and offers the block to place the task in, above the same
  ScheduleEditor. A note says when some alerts fall outside that block.

### Wide window (900 px and up)

The bottom bar becomes a 240 wide side bar on the left. The content is capped at
1100, while the color of the band spans all the width beside the bar.

- **Today**: two columns. The plan on the left; the routine that plays, with a
  button to open it, on the right.
- **Routines**: the routines in two columns.
- **Library**: a list on the left (360, or less when the form needs the room)
  and the selected task's TaskForm on the right, so editing needs no new screen.
  There, the summary stays below the fields.
- **TaskForm with ScheduleEditor** on a page of its own: the fields capped at 640
  with the summary card beside them, centered together.
- **Routine**: the block cards in two columns, with the tasks outside blocks
  together as one more item. The button to add a task spans the bottom.

## Accessibility

- Text and its ground reach a contrast of at least 4.5:1 in both modes. The
  theme test checks every pair the theme defines. Borders reach 3:1.
- Touch targets are at least 44 by 44. Buttons side by side are 8 apart, days
  and the hour and minute of a time 5, and the days of the calendar touch.
- Color never carries meaning alone: a selected choice or day also shows a
  check, the next alert and those that passed also say so, and a problem also
  shows an icon and text.
- The focus ring is the one of `shadcn_ui`: 2px in the ring color, 2px away from
  the control. It shows on buttons, rows, inputs, choices, days and selects. The
  days of the calendar have a fainter one.
- Layouts survive long names and 200% text: text wraps, never clips or
  truncates the only copy of a name; rows grow in height; in Today, the time and
  the mark of a row move above and below its name when the width runs out, and
  the rows of a routine say the time only in their detail; fixed heights are
  minimums. Titles and headings, the bars and the calendar stop growing
  earlier, because their words would break. The band, the dialogs and the
  bottom bar stop at 140%, the side bar at 180% and the calendar at 130%; headings
  have no limit of their own. Where the app's longest word, such as
  "Biblioteca", would not fit, a title, a heading or the bottom bar stops at the
  size that fits: on a 320 wide phone, about 120% in the band, 165% in headings
  and 104% in the bar. Only a long word in the name of a task or routine can
  break. At 320 wide that includes names from the app's own bank, such as
  "Estiramiento". Cancel and Save go below each other before a label breaks.
  Check every screen in both languages at 200% text and a 320 wide phone.
- The message of a failure closes by itself: after 5 seconds when it is short, and
  after a second for each word when it is longer. That time starts again when the
  person touches or scrolls it. Its close button is always visible and 44 by 44.
- The time of a supervision does not grow with the text, because it is already
  large, and shrinks to fit the width. Screen readers announce each part and rest,
  and not the seconds.
- No animation is needed to understand a screen. With reduced motion, the form
  jumps to the first problem instead of scrolling.

## Later plans

None of this is in the app yet:

- Sessions: an action on each row of Today, a tick on what is done, and a
  progress strip in the block card.
- A call-out on Today about the apps that took the time, which needs usage
  tracking.
