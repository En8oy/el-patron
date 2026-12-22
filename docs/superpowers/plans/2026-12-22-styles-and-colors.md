# Styles and Colors Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** In Settings, a person chooses one of four styles and two colors, and the whole app changes at once.

**Architecture:** A `Look` (style and two optional colors) and a brightness give the `ShadThemeData` that screens already read. What `ShadThemeData` cannot hold, such as stepped corners and glows, is a `StyleDetails` that shared pieces read from an inherited `StyleScope`. The look is stored in three keys of `device_settings`.

**Tech Stack:** Flutter 3.50.3 (`~/.local/share/flutter/bin`), shadcn_ui 0.61.2, Drift. No new package.

**Spec:** [2026-12-22-styles-and-colors-design.md](../specs/2026-12-22-styles-and-colors-design.md)

## Global Constraints

- Flutter is not in the PATH. Run its commands from `app`.
- Work on the branch `styles-and-colors`, started from `account-and-sync`. Never `git push`. Do not touch `supabase/` or the hosted project, and do not start the local Supabase.
- Code, comments, documentation and commits are in English. Commits follow `CONTRIBUTING.md`: at most 72 characters, no final period, a body for `feat` and `fix`. End each with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- No text is written in `lib/components`, `lib/screens` or `lib/app.dart`: each is in `app_en.arb` and `app_es.arb`, then `flutter gen-l10n`. Spanish is Mexican and informal (`tú`).
- Comic with original colors stays exactly as today, in both modes.
- Screens write no color, font or corner, and never ask which style it is. Only `lib/theme.dart`, `lib/theme/` and shared pieces in `lib/components` do.
- Text reaches 4.5:1 on its ground; borders and the focus ring 3:1. Controls are at least 44 by 44. Glows never move.
- Fonts are bundled with their OFL license; nothing is downloaded by the app.
- Before each commit: `dart format lib test`, `flutter analyze` without issues, `flutter test` passing.

## Review Focus

1. Yellow or orange buttons in light: the icons in the rows and the focus ring, which sit on the ground, can still be seen (Task 1).
2. Red buttons: deleting never has the same color as the primary action (Task 1).
3. A pixel art button that is turned off looks turned off, and its focus ring is whole (Task 3).
4. Changing the style with a half-written form open in the library: what was typed stays (Task 4).
5. Opening the app with a saved style: comic never shows first (Task 4).

## File Structure

| File | Responsibility |
|---|---|
| `app/lib/domain/look.dart` | The styles, the colors and the choice of a person |
| `app/lib/theme/oklch.dart` | OKLCH to `Color`, contrast, and moving a color until it reads |
| `app/lib/theme/palette.dart` | The color scheme of a look |
| `app/lib/theme/style_details.dart` | Fonts, sizes, shapes and effects of each style, and `StyleScope` |
| `app/lib/theme/stepped_border.dart` | The stepped corner |
| `app/lib/theme.dart` | Joins them in a `ShadThemeData`; font licenses |
| `app/lib/components/surface.dart` | A filled card in the shape of the style |
| `app/lib/components/screen_band.dart`, `growing_button.dart`, `choice_picker.dart`, `weekday_picker.dart`, `tag.dart` | Draw the details |
| `app/lib/data/settings_repository.dart`, `app/lib/app.dart`, `app/lib/screens/settings_screen.dart` | Store, apply and choose the look |

---

### Task 1: The colors of every look

**Files:** Create `app/lib/domain/look.dart`, `app/lib/theme/oklch.dart`, `app/lib/theme/palette.dart`, `app/test/theme/palette_test.dart`. Modify `app/lib/theme.dart`, `app/lib/components/task_row.dart:95`, `app/test/theme_test.dart`.

**Produces:**

```dart
enum PatronStyle { comic('comic'), pixel('pixel'), neon('neon'), elegant('elegant'); final String code; }
enum PatronColor { red('red'), orange('orange'), yellow('yellow'), green('green'), turquoise('turquoise'),
  blue('blue'), purple('purple'), pink('pink'), gray('gray'); final String code; }
class Look { const Look({this.style = PatronStyle.comic, this.main, this.accent}); } // null is original; has == and hashCode

typedef Oklch = ({double l, double c, double h});
Color toColor(Oklch color);                 // loses chroma until sRGB can show it
double contrast(Color a, Color b);
ShadColorScheme colorsOf(Look look, Brightness brightness);
Color swatchOf(PatronColor color);          // the spot in Settings
ShadThemeData patronTheme(Brightness brightness, [Look look = const Look()]);
// in PatronColors: primaryText (color as text, icon or ring on the ground) and bandLine (the gold line; the band in other styles)
```

- [ ] **Step 1:** Before changing anything, write a test in `palette_test.dart` that pins comic as today: copy every value of `_colors` for both modes, `band` and `bandForeground` included, and expect them from `colorsOf(const Look(), mode)`. Also expect `primaryText == primary` and `ring == primary` there.
- [ ] **Step 2:** Write the matrix test, over `PatronStyle.values`, `[null, ...PatronColor.values]` twice and both modes (800 looks). For each:
  - every pair of the current theme test, now with `primaryText` instead of `primary` on `background` and `card`: at least 4.5;
  - `border`, `input` and `ring` on `background`: at least 3;
  - in dark, a chosen `primary` on `background` and `card`: at least 3;
  - `destructive != primary`.

  Collect the failures of all looks and expect the list to be empty, so that one run shows them all.
- [ ] **Step 3:** Write tests of what belongs to each color: changing only `accent` leaves `background`, `card`, `band`, `bandForeground` and `border` as they were; changing only `main` leaves `primary`. In comic and pixel, `band == swatchOf(main)` in both modes and, in light, `primary == swatchOf(accent)` (yellow stays yellow). `toColor((l: .5, c: 0, h: 0))` has equal channels, and `toColor((l: .55, c: .4, h: 150))` does not throw and stays in range. For the original colors of each style, destructive on primary is over 1.3.
- [ ] **Step 4:** Run `flutter test test/theme/palette_test.dart`. Expected: FAIL, `look.dart` does not exist.
- [ ] **Step 5:** Implement. The original values are the table of section 4 of the spec, and the derived ones the rules of section 5. Details that they leave open:
  - lightness moves in steps of .01, towards dark in light mode and towards light in dark mode, until the target; the same loop takes the elegant border to 3:1 and `destructive` (from `#8F2D00` and `#FF8A65`) to 4.5 on ground and card;
  - when `primary` equals `destructive` after that, move `destructive` one more step;
  - dark ink is `(l: .2, c: .02, h: h)`;
  - gray uses chroma 0 in every role;
  - `popover` is the ground in light and the card in dark; `selection` is `primaryText` at `0x40`.
- [ ] **Step 6:** `task_row.dart` uses `primaryText` for its icon. In `theme_test.dart`, "primary text" uses the new role. `grep -rn 'colorScheme.primary\b\|colors.primary\b' lib` leaves only fills.
- [ ] **Step 7:** Run `flutter test`. Expected: PASS. Commit `feat(theme): derive the colors of every look`.

### Task 2: Fonts, shapes and details of each style

**Files:** Create `app/lib/theme/style_details.dart`, `app/lib/theme/stepped_border.dart`, `app/test/theme/style_details_test.dart`, and in `app/assets/fonts`: `PixelifySans-Variable.ttf`, `Righteous-Regular.ttf`, `BodoniModa-Variable.ttf`, `Figtree-Variable.ttf`, with `OFL-pixelify-sans.txt`, `OFL-righteous.txt`, `OFL-bodoni-moda.txt`, `OFL-figtree.txt`. Modify `app/lib/theme.dart`, `app/pubspec.yaml`, `app/test/theme_test.dart`, `app/test/components/harness.dart`, `README.md` if it lists the fonts.

**Consumes:** `Look`, `colorsOf`.

**Produces:**

```dart
class StyleDetails {
  final String titleFamily, bodyFamily;
  final FontWeight titleWeight;
  final double h1, h2, h3, radius, outline;
  final double longestTitle;      // "Biblioteca" at h1, plus 1 per letter
  final double longestHeading;    // "Languages" in font sizes, plus .4
  final double longestSection;    // "Biblioteca" in the bar, as the current section
  final OutlinedBorder surface;   // cards, filled buttons, selected choices
  final OutlinedBorder tag;
  final bool barSpotIsBand;       // comic only
  final BandEdge bandEdge;        // enum: none, squares, glow (dark only), line
  final double bandExtraPadding;  // 8 in elegant
  final double buttonStrip;       // 6 in pixel
  final bool glows;               // neon; drawn in dark only
}
StyleDetails detailsOf(PatronStyle style);
class StyleScope extends InheritedWidget { static StyleDetails of(BuildContext context); } // comic without a scope
class SteppedBorder extends OutlinedBorder { const SteppedBorder({super.side, this.step = 4}); } // two steps per corner
```

- [ ] **Step 1:** Download the four fonts and their `OFL.txt` from `https://github.com/google/fonts/tree/main/ofl` (`pixelifysans`, `righteous`, `bodonimoda`, `figtree`) into a new empty folder outside the repository, check them with `fc-scan`, copy them in, and declare them in `pubspec.yaml` as Archivo is. Files with one axis file for all weights list each weight used: Pixelify Sans 700, Bodoni Moda 500, Figtree 400 to 700.
- [ ] **Step 2:** Write the tests:
  - `detailsOf` gives each row of the table of section 4 of the spec, with fonts, weights, sizes, `radius` 14, 0, 24, 3 and `outline` 2, 3, 2, 1;
  - comic keeps `longestTitle` 222, `longestHeading` 7.4 and `longestSection` 73;
  - for each style, with its real fonts loaded, the measured width of each of those words is not over its limit, and the limit is not over 1.1 times it;
  - `patronTheme(mode, Look(style: s))` has the title and body families, sizes, radius and outline of the style in `textTheme`, buttons, inputs, selects and the time picker; titles of a variable font carry the `wght` variation;
  - weights 400, 600 and 700 of Figtree differ in width, like the test of Archivo;
  - the path of `SteppedBorder()` in a 40 by 40 box does not contain (1, 1), (5, 1) or (1, 5), and contains (5, 5), (9, 1), (1, 9) and (20, 20), the same in the four corners;
  - the six fonts are in the manifest, their files are bundled, and their licenses are listed.
- [ ] **Step 3:** Run them. Expected: FAIL.
- [ ] **Step 4:** Implement. `patronTheme` reads fonts, sizes, radius and outline from `detailsOf(look.style)`. In a box too small for its corners, `SteppedBorder` shrinks the step. In `harness.dart`, `loadTitleFont` and `loadBodyFont` take an optional `PatronStyle`, and `titleTexts` finds the title font of any style.
- [ ] **Step 5:** Run `flutter test`. Expected: PASS. Commit `feat(theme): add the fonts and shapes of four styles`.

### Task 3: The shared pieces draw the style

**Files:** Create `app/lib/components/surface.dart`, `app/test/components/styled_pieces_test.dart`. Modify `screen_band.dart`, `heading.dart`, `growing_button.dart`, `choice_picker.dart`, `weekday_picker.dart`, `tag.dart`, `note.dart`, `problem_notice.dart`, `plan_row.dart`, `schedule_editor.dart`, `supervision_editor.dart`, `edit_form.dart`, `confirm_dialog.dart` in `app/lib/components`; `home_screen.dart`, `routine_screen.dart`, `routines_screen.dart`, `supervision_screen.dart`, `sign_in_screen.dart` in `app/lib/screens`; `testApp` in the tests, which takes an optional `Look`.

**Consumes:** `StyleScope`, `StyleDetails`, `SteppedBorder`, `primaryText`, `bandLine`.

**Produces:** `class Surface extends StatelessWidget { const Surface({super.key, this.color, this.padding = EdgeInsets.zero, required this.child}); }`, by default in the card color.

- [ ] **Step 1:** Write tests that pump each piece in the four styles and both modes:
  - `Surface`, the filled `GrowingButton` and a selected choice are painted in `details.surface`; an outline button and an unselected choice keep square corners in pixel;
  - the pixel button has the strip: 6 high, black at 27%;
  - a filled pixel button with `onPressed: null` is painted at the opacity that `ShadButton` gives the others, and does not report taps;
  - a focused pixel button shows the whole ring, outside its shape, in `colorScheme.ring`;
  - the band of pixel has a row of 8 by 8 squares under its edge that takes no room in the layout and no taps; neon has its line and glow in dark and nothing in light; elegant has a line of 1 in `bandLine` and 8 more of padding above and below;
  - the title of the band has a shadow only in neon dark;
  - the spot of the current section has `band` in comic and `primary` in the others, with the icon in the matching foreground;
  - the band gives `SystemUiOverlayStyle.dark` icons over yellow and light ones over blue, and does so again after the look changes;
  - `Tag` has the shape of the style.
- [ ] **Step 2:** Run them. Expected: FAIL.
- [ ] **Step 3:** Implement. `ShadButton` and `ShadToggle` only know round corners: when `surface` is a `SteppedBorder`, paint the fill behind them with a `ShapeDecoration` and give them transparent backgrounds, so that taps, labels and the focus ring stay theirs. Do not clip them: it would cut the ring. Glow values are in section 4 of the spec. Every filled card in `lib` becomes a `Surface`; every outline of 2 takes `details.outline`; the title limits come from the details. The band sets the icons of the status bar with an `AnnotatedRegion`, from which ink contrasts more with it.
- [ ] **Step 4:** `grep -rnE 'width: 2\b|StadiumBorder|color: .*\.card\b' lib/components lib/screens` finds nothing that belongs to the style. Run `flutter test`. Expected: PASS, with no change in the tests of screens. Commit `feat(theme): draw the details of each style`.

### Task 4: Choosing it in Settings

**Files:** Modify `app/lib/data/settings_repository.dart`, `app/lib/app.dart`, `app/lib/screens/settings_screen.dart`, `app/lib/components/choice_picker.dart`, `app/lib/l10n/app_en.arb`, `app_es.arb` and what `flutter gen-l10n` writes, `app/test/data/settings_repository_test.dart`, `app/test/screens/settings_test.dart`, `app/test/app_test.dart`.

**Produces:**

```dart
Stream<Look> watchLook();                    // keys: style, main_color, accent_color
Future<void> setStyle(PatronStyle style);
Future<void> setMainColor(PatronColor? color);
Future<void> setAccentColor(PatronColor? color);
// Choice gets `final Color? spot;`
```

Texts, English / Spanish: `style` Style / Estilo; `mainColor` Main color / Color principal; `buttonColor` Button color / Color de los botones; `styleComic` Comic / Cómic; `stylePixel` Pixel art / Pixel art; `styleNeon` Neon / Neón; `styleElegant` Elegant / Elegante; `originalColor` Original / Original; `colorRed` Red / Rojo; `colorOrange` Orange / Naranja; `colorYellow` Yellow / Amarillo; `colorGreen` Green / Verde; `colorTurquoise` Turquoise / Turquesa; `colorBlue` Blue / Azul; `colorPurple` Purple / Morado; `colorPink` Pink / Rosa; `colorGray` Gray / Gris; `styleNotSaved` The style was not saved / El estilo no se guardó; `colorNotSaved` The color was not saved / El color no se guardó. The last sentence of `signingOut` becomes "Language, style, colors and appearance stay." / "El idioma, el estilo, los colores y la apariencia se quedan."

- [ ] **Step 1:** Repository tests: without keys, `Look()`; each setter changes its part and keeps the others; null removes the key; the unknown values `style=lottery` and `main_color=beige` give comic and null and keep the valid `accent_color`; a change of the language does not emit a look again.
- [ ] **Step 2:** Settings tests, in the way of those of the appearance:
  - Style, Main color and Button color are between the account and the language, with Comic, Original and Original chosen;
  - choosing Pixel art, Purple and Yellow changes the theme of the app at once, each keeps the others, all survive closing and opening, and Dark keeps them;
  - Original goes back to the color of the style;
  - each color has a spot of `swatchOf`, with an outline;
  - with the `full` trigger, "The style was not saved" and "The color was not saved", and the choice stays;
  - with a half-written task in the library at desktop size, changing the look through the repository keeps the text and the section;
  - with `style=neon` and a dark system, every frame from the first `pump` until the app shows has no ground of another color than the one of neon, once the setting was read; before that only the background shows, without band or text;
  - signed out, the sign-in screen has the chosen look;
  - in both languages at 320 px and 200% text, the page passes `expectFits` in each style.
- [ ] **Step 3:** Run them. Expected: FAIL.
- [ ] **Step 4:** Implement. `ElPatronApp` watches the look beside the language and the appearance, wraps `ShadApp` in a `StyleScope` and passes both themes. The key of `ShadApp` does not change with the look, so open pages stay. `_Background` takes the look once it is known. The spot is a circle of 16, outlined in the ink of its choice, between the check and the name.
- [ ] **Step 5:** Run `flutter gen-l10n`, then `flutter test`. Expected: PASS. Commit `feat(settings): choose the style and its colors`.

### Task 5: Every screen in every style, and the documents

**Files:** Create `app/test/screens/styles_test.dart`. Modify what it finds, `docs/superpowers/design/stage-1a.md`, `README.md` if it describes the look or the settings.

- [ ] **Step 1:** Write `styles_test.dart`: with the real fonts loaded, for each style and each language, at 320 px with 200% text, at 390 px with 100% and at 1280 px with 100%: Sign in, Today with a block and a supervised task, Routines, one routine, Library with a task form, Task bank, Supervision and Settings. Each passes `expectFits` and throws no overflow. Names that people write go in `names`.
- [ ] **Step 2:** Run it, and fix what it finds in the details of the style, not in the screens.
- [ ] **Step 3:** Update `stage-1a.md`: the direction names the four styles and says that the dance poster is comic; colors, type and shape have a column or table per style; Settings lists the new choices; the bar, contrast and "Colors" sections describe `primaryText` and the pieces. Remove what is no longer true.
- [ ] **Step 4:** Run `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze` and `flutter test`. Expected: all pass. Commit `test(theme): check every screen in every style` and `docs(design): describe the styles and colors`.
- [ ] **Step 5:** Run the app on Linux and take a picture of Today and Settings in each style, light and dark, to compare with the mockups. Ask the user before using their real database: use a copy or an empty one. Leave Windows and the Xiaomi, with the icons of its status bar, to the user.
