# Styles and colors: design

Extends [the visual design](../design/stage-1a.md), whose dance poster becomes one of four styles. **[User]** marks what the user decided; **[Proposal]** marks our calls.

## 1. Why

The app should look attractive, and each person should be able to make it look their way. [User]

**It would be a failure if:** a combination left a text hard to read; a style looked like the same app with other colors; or a later screen had to be drawn once for each style.

## 2. Scope

**Now:**

1. Four styles: comic (the look of today), pixel art, neon and elegant. [User]
2. Two colors that combine with any style: the main one and the one of the buttons. [User: change the colors and combine them; Proposal: these two]
3. For each of them, the original of the style or one of nine colors. [User]
4. All of it is chosen in Settings. [User]

**Later, not in this design:** suggested themes, which are combinations already made [User: later]; any exact color [User agreed to start with the nine].

**Not planned:** other layouts, sounds, icons or ways of talking for each style; syncing the choice. The icon of the app is one for all; El Patrón himself, added later, is drawn in the way of each style. [User]

**Discarded by the user:** Mexican lottery and film noir.

## 3. What the person sees

Settings gets three choices between the account and the language: [Proposal: the order]

    Style              (•) Comic  ( ) Pixel art  ( ) Neon  ( ) Elegant
    Main color         (•) Original  ( ) ● Red  ( ) ● Orange  …
    Button color       (•) Original  ( ) ● Red  ( ) ● Orange  …
    Language           …
    Appearance         (•) Same as the system  ( ) Light  ( ) Dark

- They are the current `ChoicePicker`, extended so that a choice can show a spot of its color beside its name. The spot has an outline, to be seen on the selected choice too. Color alone never says which one it is.
- A choice is saved at once and the whole app changes with it, without a restart and without leaving Settings. The page itself is the preview.
- Style, colors and appearance are independent: changing one keeps the others.
- They are of this device only, like the language and the appearance, and also apply to the sign-in screens. Signing out keeps them.
- Without a choice, and after updating, the app looks as today: comic with its original colors.
- In Spanish: Estilo, Color principal, Color de los botones; Cómic, Pixel art, Neón, Elegante; Original, Rojo, Naranja, Amarillo, Verde, Turquesa, Azul, Morado, Rosa, Gris.

If saving fails, a message says so and the choice stays as it was, as with the appearance.

## 4. The styles

The user saw all four as mockups of Today, in light and dark, and liked them. [User] The mockups are the target of the look, and this document has their values; where they differ, this document wins. They are in `.superpowers/brainstorm/` on the PC of the author, which git ignores. The sizes of text may move a little so that words fit.

| | Comic | Pixel art | Neon | Elegant |
|---|---|---|---|---|
| Title font | Chango 400 | Pixelify Sans 700 | Righteous 400 | Bodoni Moda 500 |
| Body font | Archivo | Archivo | Figtree | Figtree |
| `h1` / `h2` / `h3` | 32 / 22 / 21 | 36 / 26 / 25 | 34 / 23 / 22 | 35 / 24 / 23 |
| Corner | round, 14 | stepped: two steps of 4 | round, 24 | round, 3 |
| Outline | 2 | 3 | 2 | 1 |
| Tag | pill | square | pill | round, 3 |
| Band | flat | a row of 8px squares hangs from its lower edge | in dark, a 2px line in the ink of the band with a glow, and a glow on the title | a 1px gold line below, and 8 more of padding |
| Primary button | flat | a darker strip of 6 along the bottom | in dark, a glow of its color | flat |

- Stepped corners apply to filled surfaces: cards, notes, filled buttons and selected choices. Outlined controls of pixel art, such as inputs, outline buttons and dialogs, have square corners. [Proposal: as in the mockups]
- Glows are still, never animated. On the title: blur 18, the ink of the band at 55%. Under the line of the band: blur 24, the same ink at 35%. Around the primary button: blur 20, its own color at 40%.
- The strip of the pixel art button is black at 27% over its color.
- **The current section in the bars** keeps the spot behind its icon and the heavier name. In comic the spot has the color of the band, as today. In the other three it has the color of the buttons, because their bands nearly vanish on a dark ground. [Proposal; the mockups drew a line above instead] Its shape is the one of the tag.
- Every font is under the OFL and has every letter and sign of English and Spanish; this was checked. Fonts and their licenses are bundled in the app: nothing is downloaded. They add about 350 KB.
- Text that is not a title always uses a plain font, because pixel letters tire in long texts.

### Original colors

Comic keeps the ones in `theme.dart`. The others, light and then dark:

| Role | Pixel art | Neon | Elegant |
|---|---|---|---|
| Ground | #EDF3FB / #14173A | #F8F5FF / #0B0818 | #F8FAF8 / #0C1512 |
| Ink | #1C2150 / #EAF0FF | #1E1440 / #F1ECFF | #13251E / #EDEBE0 |
| Muted text | #50568A / #A9B4E6 | #5F5486 / #ABA0D0 | #52655C / #A3B3AA |
| Band | #4353D0 / #1D7A55 | #5B21C9 / #150D30 | #12382B / #0F241C |
| Text on band | #FFFFFF / #FFFFFF | #FFFFFF / #FF7CC0 | #F3E9CF / #E3C988 |
| Card | #D3E0F7 / #232859 | #E9E0FF / #1A1238 | #E7EEE9 / #15261F |
| Primary | #C42847 / #FFD23F | #C4147A / #3DE8EC | #12382B / #E3C988 |
| Text on primary | #FFFFFF / #14173A | #FFFFFF / #0B0818 | #F3E9CF / #0C1512 |
| Border | #1C2150 / #7482D8 | #5B21C9 / #6D4BD8 | #8FA398 / #4E665A, darkened or lightened until it reaches 3:1 |
| Gold line | | | #C9A95C / #C9A95C |

The roles that comic derives from these (`secondary`, `muted`, `accent`, `popover`, `input`, `selection`) follow the same relations as in comic. The focus `ring` takes the new role "primary as text" of section 5, so that it is seen with any button color; in comic with its original colors it is the same value as today.

## 5. The colors

The nine, as lightness, chroma and hue in OKLCH: red .55 .20 25, orange .70 .17 55, yellow .85 .17 90, green .55 .14 150, turquoise .64 .11 195, blue .52 .20 262, purple .50 .22 295, pink .57 .22 355, gray .42 0 0.

- **Main color:** paints the band, and tints the ground, the cards, the text and the borders. It is the same color in light and dark.
- **Button color:** paints the primary buttons, the tags and what is selected. Elegant also uses it for the line below the band (.74, C up to .11, h) and, when a main color is chosen too, softly for the text on it.
- **Original** in one of the two keeps that part of the style, so one can change alone. The band and its text belong to the main color: with it in Original, they never change.
- **Each style keeps its character.** Elegant takes a dark, sober version of the main color for the band, and a less intense one for the buttons. Neon deepens the band in light; in dark the band is almost black and the color goes to its text and its glow.
- **A button always looks like the chosen color.** Where the primary color is text or an icon on the ground, a darker or lighter version that reads well takes its place. The mockups showed why: made readable as text, yellow turns brown. That needs a new role, "primary as text", beside `primary`.
- **Destructive** keeps its rust color, adjusted only to stay readable on the tinted ground. With a red or orange button color the two are close, and the words and the warning icon tell them apart. [Proposal] They are never the same color.

The rules of the mockup, which the builder can start from (L, C, h of the main color; gray has no chroma anywhere):

| Role | Light | Dark |
|---|---|---|
| Ground | .98 .008 h | .19 .03 h |
| Card | .93 .035 h | .28 .05 h |
| Ink | .23 .04 h | .96 .012 h |
| Muted text | .45 .05 h | .77 .04 h |
| Border | the ink; elegant .65 .04 h | .60 .08 h |
| Band | L C h; elegant .32 with C up to .07; neon with L up to .46 | L C h; elegant .25 with C up to .07; neon .20 .06 h |
| Text on band | ink or white, the one that contrasts more; elegant .93 .04 and the hue of the button color, or 90 | the same; neon .78 C h |
| Primary | the button color; elegant with C up to .12 | the same, lightened until 3:1 on ground and card; neon with L .82 |

Text on primary is a dark ink or white, the one that contrasts more. When neither reaches 4.5:1, the button gets lighter until one does. A color that the screen cannot show loses chroma until it can.

## 6. Approaches

- **A. Only colors, fonts, corners and borders.** Almost all of it in `theme.dart`. It loses the stepped corners and the glow, so it looks less like the mockups.
- **B. A, plus the details of each style in a few shared pieces (chosen by the user).** The band, the surfaces and the buttons ask the style how to draw themselves. In exchange, the places that draw their own corners today have to use those pieces.
- **C. Screens of its own for each style.** Free to change everything, but every later change would be made four times.

## 7. How it fits the app

- **The theme** takes style, brightness and the two colors, and gives the same `ShadThemeData` that screens read today, with the details of the style attached. Screens write no color, font or corner, and never ask which style it is: only the theme and the shared pieces know it.
- **Shared pieces:** the band; a surface for the cards, now drawn separately in about eight places; and the filled button, tag and selected choice. Outline widths of 2 written in components and in screens (`home_screen.dart`, `sign_in_screen.dart`), and the pill of the bar, come from the style. The buttons, toggles and inputs of `shadcn_ui` only know round corners, so the stepped ones need a shape of our own.
- **Android status bar:** the band is drawn behind it and can now be almost any color, so its icons turn light or dark to suit the band.
- **Title widths:** the limits that keep large titles from breaking were measured for Chango (`_longestWord` in `screen_band.dart` and `heading.dart`, `_longestName` in `home_screen.dart`). They become part of each style.
- **Storage:** three more keys in `device_settings`, so the database needs no migration and nothing is synced. A value that this version does not know counts as none, as with the others.
- **Suggested themes, later:** one is just a style and two colors. Applying it writes the three keys, so nothing here changes for them.

## 8. Testing

- **Contrast of all combinations:** 4 styles, 10 main colors, 10 button colors, light and dark: 800. Every pair of the current theme test reaches 4.5:1, and borders and the focus ring 3:1 on the ground. "Primary text" now means the new role. The current rule that destructive differs from primary by 1.3 stays for the original colors.
- **Comic with original colors** gives exactly the theme of today.
- **Settings:** each choice is saved, changes the app at once, survives a restart and keeps the others; an unknown value; a save that fails; both languages.
- **Layouts:** the main screens in every style, both languages, 200% text and a 320 wide phone, without cut or broken app words. Touch targets stay at 44 or more.
- **By hand:** the four styles on CachyOS, Windows and the Xiaomi, compared with the mockups; on the Xiaomi, also the icons of the status bar.

`docs/superpowers/design/stage-1a.md` is updated with the styles.

## 9. Left to the builder

Names of classes, files and keys, how a style is attached to the theme, how colors are converted, how the stepped shape and the row of squares are drawn, fine sizes of text, and the exact messages. No new package is expected.
