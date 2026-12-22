# The brand

El Patrón is the logo, a letter of the name and the mascot at once. The accent of
the "Ó" is his brow, and the letter is his eye.

![Every style, in light and dark](overview.png)

## Files

| Folder | What it has |
|---|---|
| `logo` | The name in each style, for light and dark grounds. `one-color-*` has the name and the symbol in black and in white |
| `mascot/<style>` | The six moods as a face, and three poses of all of him, for light and dark grounds |
| `icon` | The icon of the app. `icon-small.svg` is a simpler drawing for 32 px and less, and `store-512.png` is the one for stores |

The SVG files have no live text. Those of neon in dark have a glow, which is a
filter: for print, or where filters are not drawn, use `neon-light`.

## Which one to use

- **Outside the app, always comic**: the icon, the stores, the repository and
  anything printed. One face is what people remember.
- **The other styles live inside the app**, where the person chose them. There
  the name is written in the title font of the style.
- On a colored ground, or with one ink, use `one-color-*`.

## Moods

| Mood | Meaning | Pose |
|---|---|---|
| Watching | The usual one, and the logo | hands on his hips |
| Suspicious | You postpone, pause or hurry | |
| Angry | It is time | fist up |
| Furious | You ignored him | |
| Proud | You did it | raises his brow like a hat |
| Asleep | No routine plays | |

He is a boss that makes you laugh: never with weapons, money or anything of
organized crime.

## Rules

- **Space:** leave around the logo at least the thickness of the brow.
- **Size:** the name from 96 px or 25 mm wide, the symbol from 24 px or 8 mm. Below
  that, `icon-small.svg`.
- **Colors of comic:** yellow `#FFC31F`, ink `#1B1208`, pink `#D10050`, white.
- **Do not** straighten the brow of the logo, mirror it (the accent would lean the
  wrong way), stretch it, outline it, add shadows or put it on a busy picture.
- Write the name with its accent: El Patrón.

## Changing it

`make_brand.py` writes every file here and the icons of Android, Windows and
Linux. The app draws him with `app/lib/components/boss_face.dart`, which has the
same shapes: change both.

The name and the drawings have had no trademark search. Do one before publishing
the app: Patrón is also a well-known brand of tequila.
