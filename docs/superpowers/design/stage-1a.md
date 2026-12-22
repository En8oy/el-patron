# Stage 1A visual design

## Direction: a dance poster, or another look

El Patrón is a boss who shouts, so the app first looks like a poster for a dance
night: a loud yellow band with a fat title on a clean ground, big controls
and hard outlines on fields and outline buttons. That is the **comic** style,
the one of the app until a person chooses another in Settings. The other three
are **pixel art**, **neon** and **elegant**. Each style has its own fonts,
shapes, effects and original colors, and keeps the layout, the words and the
sizes of the controls.

Apart from the style, a person chooses a main color and a button color: each is
the original of the style or one of nine. All of it is designed in
[Styles and colors](../specs/2026-12-22-styles-and-colors-design.md).

The code is `app/lib/theme.dart` and `app/lib/theme/`, and the shared pieces in
`app/lib/components`. Screens write no color, font or corner, and never ask
which style it is.

This file describes the screens of plan 1A as they are. The alert screen and
the drawing of the boss belong to plan 1B. What else comes later is under
[Later plans](#later-plans).

## Colors

Screens never write a hex value. They read `ShadTheme.of(context).colorScheme`
and, through the `PatronColors` extension, `band`, `bandForeground`, `bandHover`,
`bandHoverForeground`, `bandRing`, `bandLine` and `primaryText`.

These are the original colors, light and then dark. Comic, with them, is exactly
this table.

| Role | Comic | Pixel art | Neon | Elegant |
|---|---|---|---|---|
| Ground (`background`) | #FFFFFF / #1B1208 | #EDF3FB / #14173A | #F8F5FF / #0B0818 | #F8FAF8 / #0C1512 |
| Ink (`foreground`) | #1B1208 / #FFF3D1 | #1C2150 / #EAF0FF | #1E1440 / #F1ECFF | #13251E / #EDEBE0 |
| Muted text (`mutedForeground`) | #5E5140 / #D6C39A | #50568A / #A9B4E6 | #5F5486 / #ABA0D0 | #52655C / #A3B3AA |
| Header band (`band`) | #FFC31F / #D10050 | #4353D0 / #1D7A55 | #5B21C9 / #150D30 | #12382B / #0F241C |
| Text on band (`bandForeground`) | #1B1208 / #FFFFFF | #FFFFFF / #FFFFFF | #FFFFFF / #FF7CC0 | #F3E9CF / #E3C988 |
| Block card (`card`, `secondary`, `muted`, `accent`) | #FFF0C2 / #3A2912 | #D3E0F7 / #232859 | #E9E0FF / #1A1238 | #E7EEE9 / #15261F |
| Primary action (`primary`) | #D10050 / #FFC31F | #C42847 / #FFD23F | #C4147A / #3DE8EC | #12382B / #E3C988 |
| Text on primary (`primaryForeground`) | #FFFFFF / #1B1208 | #FFFFFF / #14173A | #FFFFFF / #0B0818 | #F3E9CF / #0C1512 |
| Borders (`border`, `input`) | #1B1208 / #8A7443 | #1C2150 / #7482D8 | #5B21C9 / #6D4BD8 | #8FA398 / #4E665A, adjusted to 3:1 |
| Line under the band (`bandLine`) | | | | #C9A95C / #C9A95C |

The popover is the ground in light and the card in dark. Destructive is #8F2D00
in light and #FF8A65 in dark, with the ground as the color of its text.

- **`primary` is only a fill**: primary buttons, tags and what is selected. A
  button always looks like the chosen color, so yellow stays yellow.
- **`primaryText` is that color where it is text, an icon or a ring on the
  ground**: the icons of rows, the focus ring (`ring`), the text cursor and the
  selection. It is a darker or lighter shade when the color itself would not
  read on the ground and the card. In comic with its original colors it is
  `primary`.
- The **main color** paints the band and tints the ground, the cards, the text
  and the borders. The **button color** paints `primary`, and in elegant also the
  line under the band and, when a main color is chosen, softly the text on it.
  Choosing one of the two keeps the rest as the style has it.
- Each style keeps its character: elegant takes a dark, sober version of the
  main color for the band and a less intense one for the buttons, and neon in
  dark keeps its band almost black, with the color in its text and glow.
- `app/lib/theme/palette.dart` builds the colors of a look in OKLCH, and moves
  them until they reach their contrast.

Primary marks the one thing to do next. Destructive is for deleting: a rust
brown in light mode and a salmon in dark mode, never the same color as primary.
With red or orange buttons the two are close, and the words and the warning icon
tell them apart.

## Type

| | Comic | Pixel art | Neon | Elegant |
|---|---|---|---|---|
| Title font | Chango 400 | Pixelify Sans 700 | Righteous 400 | Bodoni Moda 500 |
| Body font | Archivo | Archivo | Figtree | Figtree |
| `h1` / `h2` / `h3` | 32 / 22 / 21 | 36 / 26 / 25 | 34 / 23 / 22 | 35 / 24 / 23 |

Text that is not a title always uses a plain font, weights 400 to 700. The fonts
are bundled, with their OFL licenses, in `app/assets/fonts`.

| Style | Font | Size | Use |
|---|---|---|---|
| `h1` | Title | see above | Screen title in the band |
| `h2` | Title | see above | Section and dialog titles |
| `h3` | Title | see above | Block title, smaller section titles |
| `h4` | Body 700 | 17 | Subheading, the time of a row; at 96, the time of a supervision |
| `large` | Body 600 | 17 | Row title |
| `p` | Body 400 | 17 | Body, input text |
| `lead` | Body 400 | 16 | Band subtitle |
| `list` | Body 400 | 16 | The alert times in the schedule summary |
| `small` | Body 600 | 15 | Labels, buttons |
| `muted` | Body 400 | 14 | Row details, muted color |

The text theme has no tabular figures. The places where times line up or run ask
for them: the time column of a row, the alert times of the schedule summary, and
the times of a supervision.

## Spacing and shape

- Spacing mostly uses these steps: 5, 8, 12, 14, 16, 24, and 20 between the parts of the schedule
  editor. Screen side padding is 24.
- Shapes and effects belong to the style:

  | | Comic | Pixel art | Neon | Elegant |
  |---|---|---|---|---|
  | Corner | round, 14 | stepped: two steps of 4 | round, 24 | round, 3 |
  | Outline | 2 | 3 | 2 | 1 |
  | Tag | pill | square | pill | round, 3 |
  | Band | flat | a row of 8px squares hangs from its lower edge | in dark, a 2px glowing line, and a glow on the title | a 1px gold line, and 8 more of padding |
  | Filled button | flat | a darker strip of 6 along the bottom | in dark, a glow of its color on primary | flat |
  | Current section | spot of the band color | spot of the button color | spot of the button color | spot of the button color |

- The shared pieces draw these: the band (`ScreenBand`), the filled card
  (`Surface`), the filled button (`GrowingButton`), the tag and the selected
  choice or day. The bars in `home_screen.dart` draw the spot of the current
  section. Stepped corners are on filled surfaces only: cards, notes,
  filled buttons and selected choices. Outlined controls of pixel art are square.
- Glows are still, never animated.
- Outlines are in the border color, on inputs, selects, outline buttons, choices
  that are not selected and dialogs, and above the bottom bar or beside the side
  bar. Filled and ghost buttons, block cards and notes have none.
- On Android the icons of the status bar turn light or dark to suit what is
  behind them.
- Buttons are 44 high (`sm` and regular) or 54 for a primary call to action
  (`lg`), and icon buttons 44 by 44. Inputs are at least 44 high, and choices
  and days at least 46.
- A row is at least 60 high. An item of the bar is at least 56 high.
- The band has 28 top and 22 bottom padding, 8 more of each in elegant, and the
  title has a 1.08 line height.
- The block card sits inside the list, 10 wider on each side than the rows,
  and holds the block title, its hours and its rows.
- A problem is a notice with a warning icon and an outline in the destructive
  color. Something only good to know is a note: an info icon and text on the
  block card color.

## El Patrón

El Patrón is the Ó of the name: a ring that is an eye, and an accent that is a
brow. [The brand](../../brand/README.md) has his files and rules.

- `Boss` draws him, in the way and the colors of the look: flat in comic, squares
  in pixel art, tubes in neon, and with a monocle and a cane in elegant. In light
  he is in the color of the text; in dark, in the one of the buttons. In neon he
  has the color of the band and his brow the one of the buttons.
- **He reacts.** Only his brow, his lid and his pupil move, in 320 ms and once.
  With the animations of the system off, he changes at once.
- He is a drawing beside a text that says the same, so screen readers skip him.

| Where | He is |
|---|---|
| Signing in, in the name on the band | watching |
| Today, when no routine plays | asleep |
| Routines, when there is none | suspicious |
| Library, when it is empty | watching |
| Supervision, beside what he says | watching; suspicious when the person hurries or pauses; angry, with his fist up, when time ran out; furious a minute later; proud, raising his brow like a hat, at the end |

## Layout

The app has four sections: Today, Routines, Library and Settings. The pages opened
from them, such as a routine or a task, cover the bar.

Every screen exists in English and Spanish, which is often longer. Text wraps and
buttons grow; no text is shortened to fit.

### Phone

One column, 24 side padding, the band at the top, and a bottom bar with Today,
Routines, Library and Settings.

- **Signing in**: what the app shows without an account. The band has the name of
  the app as its logo and why it needs an account. Below, an outline `lg` button for Google, a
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
- **Settings**: band with the title and, below, the account and then these
  choices:
  - Style: comic, pixel art, neon or elegant.
  - Main color and Button color: the original of the style, or red, orange,
    yellow, green, turquoise, blue, purple, pink or gray. Each color shows a
    spot of it beside its name.
  - Language: the one of the system, English or Español, each language in its own
    words.
  - Appearance: the one of the system, light or dark.

  A choice is saved at once, on this device only, and the whole app changes with
  it, the sign-in screens too. Signing out keeps them. When the app starts, it
  draws nothing until it knows the style, so that no other one shows first.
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

- Text and its ground reach a contrast of at least 4.5:1, `primaryText` on the
  ground and the card too, and the label of a button on the band on its fill
  under the pointer. Borders and the focus ring reach 3:1 on the ground, and the
  ring of the buttons on the band 3:1 on the band.
  `app/test/theme/palette_test.dart` checks it for all 800 looks: 4 styles, 10
  main colors, 10 button colors, light and dark.
- Touch targets are at least 44 by 44. Buttons side by side are 8 apart, days
  and the hour and minute of a time 5, and the days of the calendar touch.
- Color never carries meaning alone: a color is named beside its spot, a
  selected choice or day also shows a check, the next alert and those that
  passed also say so, and a problem also shows an icon and text.
- The focus ring is the one of `shadcn_ui`: 2px in the ring color, which is
  `primaryText`, 2px away from the control. It shows on buttons, rows, inputs,
  choices, days and selects. The days of the calendar have a fainter one.
- The buttons on the band are outline buttons in the color of its text. Under
  the pointer they turn inside out: that color fills them and the label takes
  the one of the band (`bandHover`, `bandHoverForeground`). Their focus ring has
  the color of the text on the band too (`bandRing`), since `ring` is made to
  read on the ground and the card. Comic with its original colors is the
  exception: under the pointer they are filled with the card color and keep
  their label, and their ring is `ring`.
- Layouts survive long names and 200% text: text wraps, never clips or
  truncates the only copy of a name; rows grow in height; in Today, the time and
  the mark of a row move above and below its name when the width runs out, and
  the rows of a routine say the time only in their detail; fixed heights are
  minimums. Titles and headings, the bars and the calendar stop growing
  earlier, because their words would break. The band, the dialogs and the
  bottom bar stop at 140%, the side bar at 180% and the calendar at 130%;
  headings have no limit of their own. Where the app's longest word, such as
  "Biblioteca", would not fit, a title, a heading or the bottom bar stops at the
  size that fits. Each style says how wide its words are. On a 320 wide phone,
  comic stops at about 120% in the band, 165% in headings and 104% in the bar.
  The other title fonts are narrower, so their band reaches 140% and their
  headings stop later, if at all; the bar stops near 105% in all. Only a long
  word in the name of a task or routine can break. At 320 wide that includes
  names from the app's own bank, such as "Estiramiento". Cancel and Save go
  below each other before a label breaks.
  `app/test/screens/styles_test.dart` checks the main screens in every style and
  both languages, also at 200% text on a 320 wide phone. A new screen is checked
  there too, in every style.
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
