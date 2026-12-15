# Stage 1A visual design

## Direction: dance poster

El Patrón is a boss who shouts, so the app looks like a poster for a dance
night: a loud yellow band with a fat title on a clean ground, big controls
and hard 2px outlines. Light mode is white and yellow with a crimson action
color. Dark mode swaps the roles: a dark brown ground, a crimson band and a
yellow action color. The code is `app/lib/theme.dart`.

The alert screen and the drawing of the boss belong to plan 1B. This file
covers the screens of plan 1A only.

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
| Block card (`card`, `popover`, `secondary`, `muted`, `accent`) | #FFF0C2 | #3A2912 |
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
| `h2` | Chango | 22 | Call-out title |
| `h3` | Chango | 21 | Block title |
| `h4` | Archivo 700 | 17 | Subheading |
| `large` | Archivo 600 | 17 | Row title |
| `p` | Archivo 400 | 17 | Body, input text |
| `lead`, `list` | Archivo 400 | 16 | Band subtitle, lists |
| `small` | Archivo 600 | 15 | Labels, buttons |
| `muted` | Archivo 400 | 14 | Row details, muted color |

Times use tabular figures and Archivo 700 at 17.

## Spacing and shape

- Spacing steps: 5, 8, 12, 14, 16, 24. Screen side padding is 24.
- Corner radius 14 on buttons, inputs, cards and the block card.
- Borders are 2px on inputs and outline buttons, in the border color.
- Controls are 44 high (`sm` and regular), 54 for a primary call to action
  (`lg`), and 44 by 44 for icon buttons. Inputs are at least 44 high.
- A row is at least 60 high. A bottom bar item is 56 high.
- The band has 28 top and 22 bottom padding, the title at 32 with a 1.08
  line height.
- The block card sits inside the list, 10 wider on each side than the rows,
  and holds the block title, its time range, its rows and a progress strip.

## Layout

### Phone

One column, 24 side padding, the band at the top, a bottom bar with Today,
Library and Schedule.

- **Today**: band with the title of the next task, the active routine and
  the date, and a button to switch routine. Rows below (time, name and
  detail, one action). A routine's block is a block card around its rows.
  The call-out band sits at the bottom of the list.
- **Library**: band with the title and an add button. A list of tasks, one
  row each, with the routine count as detail. Tapping a row opens TaskForm.
- **TaskForm with ScheduleEditor**: band with the title. A single column of
  labelled fields. The editor shows how often (a three-way choice), the
  repetitions and minutes between alerts, the days as seven toggles, and a
  summary card with the number of alerts a day. Cancel and Save sit at the
  bottom; Save is wider and primary.
- **Routine with a block**: band with the routine name. Each block is a
  block card with its title, its hours and its tasks. Add task and add block
  are outline buttons at the end.

### Wide window (900 px and up)

The bottom bar becomes a 240 wide side bar on the left. The content is
capped at 1100 and the band still spans the full content width.

- **Today**: two columns. The timeline on the left, the call-out and the
  active routine card on the right.
- **Library**: a list on the left (360) and the selected task's TaskForm on
  the right, so editing needs no new screen.
- **TaskForm with ScheduleEditor**: the form capped at 640 and centered; the
  summary card sits beside it, not below.
- **Routine with a block**: blocks in two columns of block cards; the add
  buttons span the bottom.

## Accessibility

- Text and its ground reach a contrast of at least 4.5:1 in both modes. The
  theme test checks every pair the theme defines. Borders reach 3:1.
- Touch targets are at least 44 by 44, with 8 between neighbors.
- Color never carries meaning alone: a selected toggle also shows a check,
  a done task also shows a tick, and an error also shows text.
- The focus ring is 3px in the ring color with a 2px offset and shows on
  every control.
- Layouts survive long names and 200% text: text wraps, never clips or
  truncates the only copy of a name; rows grow in height; a row's action
  moves under its text when the width runs out; fixed heights are minimums.
  Check every screen at 200% text and a 320 wide phone.
- Reduced motion is honored: no animation is needed to understand a screen.
