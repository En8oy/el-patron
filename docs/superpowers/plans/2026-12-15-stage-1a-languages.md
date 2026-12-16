# Stage 1A: English and Spanish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The whole app, with its task bank, works in English and Spanish, follows the language of the system, and lets the person choose another one.

**Architecture:** Flutter's `gen-l10n` turns one ARB file per language into the class `AppTexts`. Widgets read it from the context; helpers that build sentences receive it as a parameter. The chosen language is a row in a new local table, and the bank keeps one structure with its texts per language.

**Tech Stack:** Flutter 3.50.3 with `flutter_localizations` and `gen-l10n`, intl (the version Flutter pins), drift 2.36, shadcn_ui 0.61.

**Spec:** `docs/superpowers/specs/2026-12-15-el-patron-design.md` (sections 4.10, 4.1 and 5.2)

**Not in this plan:** alerts, voice and message packs (plan 1B, which writes every text in both languages), other languages, and right-to-left layouts.

## Global Constraints

- The app lives in `app/`. Code, comments, documentation and commits are in English. Commits follow `CONTRIBUTING.md`.
- `lib/domain` imports no Flutter and no Drift code.
- No text a person reads or a screen reader speaks is written in `lib/components`, `lib/screens` or `lib/app.dart`. It comes from `AppTexts`. The only exception is the name "El Patrón".
- A sentence is one message with placeholders. It is never joined from translated pieces, except a list of parts separated by commas.
- English texts stay exactly as they are today.
- Spanish is Mexican, informal (`tú`), and uses the words in the glossary below. Included text has no real people, cartels, weapons, explicit threats or profanity.
- What people write is never translated.
- Hours use 24 hours in both languages.
- The interface uses `shadcn_ui` for every control. No new dependencies besides `flutter_localizations` and `intl`. No network access.
- Nothing overflows or becomes unreachable at 320 px with 200% text, in either language.
- Generated files are committed, and CI checks that they are current.

## Glossary

| English | Spanish | English | Spanish |
|---|---|---|---|
| Today | Hoy | Task bank | Banco de tareas |
| Routines | Rutinas | Time block | Bloque de tiempo |
| Library | Biblioteca | Usual schedule | Horario habitual |
| Settings | Ajustes | Exact times | Horas exactas |
| Task | Tarea | Every | Cada cierto tiempo |
| Play / Pause | Activar / Pausar | Times a day | Veces al día |
| Playing | Activa | Reminder | Recordatorio |
| Alert | Alerta | Steps | Pasos |
| The boss | El patrón | Messages from the boss | Mensajes del patrón |
| Save / Cancel / Delete | Guardar / Cancelar / Borrar | Goal | Meta |

## Review Focus

1. Changing the language while a form has unsaved changes: the form stays open, with everything typed (Task 1).
2. An existing database from the first version: it opens with every task, routine and activation, and follows the system language (Task 1).
3. A system in Mexican Spanish, or one that lists French first and Spanish second: the app is in Spanish. Only French: English (Task 1).
4. A name with `{`, `'` or `$`: it appears as written in every sentence, in both languages (Task 2).
5. Spanish texts are longer: at 320 px with 200% text, no title breaks mid-word and no button is cut off (Task 5).

## Files

| File in `app/` | Responsibility |
|---|---|
| `l10n.yaml`, `lib/l10n/app_en.arb`, `app_es.arb` | Every text of the interface |
| `lib/l10n/app_texts*.dart` | Generated from them |
| `lib/l10n/texts.dart` | `context.texts`, and the rules for lists and days |
| `lib/domain/language.dart` | The languages of the app |
| `lib/data/settings_repository.dart` | The choices kept on this device |
| `lib/screens/settings_screen.dart` | Choosing the language |
| `lib/domain/task_bank.dart`, `task_bank_texts.dart` | The structure of the bank, and its texts per language |

---

### Task 1: Languages and the setting

**Files:**
- Create: `app/l10n.yaml`, `app/lib/l10n/app_en.arb`, `app/lib/l10n/app_es.arb`, `app/lib/l10n/texts.dart`, `app/lib/domain/language.dart`, `app/lib/data/settings_repository.dart`, `app/lib/screens/settings_screen.dart`, `app/drift_schemas/drift_schema_v2.json`
- Modify: `app/pubspec.yaml`, `app/lib/data/database.dart`, `app/lib/app.dart`, `app/lib/screens/home_screen.dart`, `app/lib/screens/today_screen.dart`, `app/test/components/harness.dart`, `.github/workflows/app.yml`
- Test: `app/test/data/settings_repository_test.dart`, `app/test/data/migration_test.dart`, `app/test/screens/settings_test.dart`, `app/test/l10n/texts_test.dart`

**Interfaces:**
- Consumes: `AppDatabase`, `ElPatronApp({database, now})`, `ChoicePicker`, `BandPage`, `SingleWrite`
- Produces:
  - `enum AppLanguage { english('en', 'English'), spanish('es', 'Español'); final String code; final String ownName; }`
  - `class SettingsRepository { SettingsRepository(AppDatabase db); Stream<AppLanguage?> watchLanguage(); Future<void> setLanguage(AppLanguage? language); }`, where null means the language of the system
  - `class AppTexts`, generated, and `extension on BuildContext { AppTexts get texts; }`
  - Table `device_settings`: `key` (text, primary key) and `value` (text). It is not a `SyncedTable`. `schemaVersion` is 2
  - In the test harness: `ShadApp testApp({required Widget home, Locale locale = const Locale('en')})`, with the theme and the texts. Every test that builds its own `ShadApp` uses it

- [ ] **Step 1: Set up the translations**

Run: `flutter pub add flutter_localizations --sdk=flutter && flutter pub add intl:any`, and set `generate: true` under `flutter:`. `l10n.yaml`:

```yaml
arb-dir: lib/l10n
template-arb-file: app_en.arb
output-class: AppTexts
output-localization-file: app_texts.dart
nullable-getter: false
```

In `app.yml`, the step that checks generated code also runs `flutter gen-l10n` before `git diff --exit-code`.

- [ ] **Step 2: Write the failing tests**

```dart
// settings_repository_test.dart
// 'follows the system until a language is chosen': watchLanguage().first is null
// 'keeps the chosen language': set spanish, open a new repository on the same db -> spanish
// 'goes back to the system': set spanish, then null -> null
// 'ignores a language this version does not know': store 'fr' by hand -> null

// migration_test.dart, from a file made with the v1 schema in drift_schemas/
// 'keeps everything from version 1': a task with its schedule, a routine with an entry and an
//   activation are equal before and after, and watchLanguage().first is null

// texts_test.dart
// 'both languages have the same texts': the message keys of app_es.arb equal those of app_en.arb,
//   and each message uses the same placeholders

// settings_test.dart, on ElPatronApp with tester.platformDispatcher.localesTestValue
// [es_MX] -> finds 'Hoy';  [fr, es] -> 'Hoy';  [fr] -> 'Today'
// 'choosing a language changes the app at once and stays': system en, open Settings, choose
//   'Español' -> 'Ajustes' shows; build the app again on the same db -> 'Hoy'
// 'a form keeps what was typed when the language changes': at 1200 px, open a new task, type
//   'Guitarra', call setLanguage(spanish) on the same db -> the field still has 'Guitarra'
// 'a database that cannot be read follows the system'
```

- [ ] **Step 3: Run them and see them fail**

Run: `flutter test test/data test/l10n test/screens/settings_test.dart`
Expected: FAIL, because the repository, the table and the texts do not exist.

- [ ] **Step 4: Implement the table and the repository**

Add the table, `schemaVersion` 2 and `onUpgrade` from 1, which only creates `device_settings`. Dump the schema: `dart run drift_dev schema dump lib/data/database.dart drift_schemas/`, and generate the migration test helpers from that folder.

- [ ] **Step 5: Wire the app and the screen**

- `ElPatronApp` listens to `watchLanguage()` and passes `locale` (null follows the system), `supportedLocales` with English first, and `AppTexts.delegate` to `ShadApp`. Until the first value arrives it shows only the background color, so no text flashes in the wrong language. An error counts as null, and never replaces a value already read.
- A "Settings" action with `LucideIcons.settings` sits in the band of Today in all its states, also while loading and after an error. It opens `SettingsScreen`, a pushed page with Back.
- `SettingsScreen` has one `ChoicePicker` called "Language" with "Same as the system" first, then each language by `ownName`, which is never translated. Choosing saves at once through `SingleWrite`; the error is "The language was not saved".
- Move to the ARB files the texts of the bar (Today, Routines, Library), of Today's band, and of this screen. Widget keys stop using labels.

- [ ] **Step 6: Run the tests**

Run: `dart run build_runner build && flutter gen-l10n && flutter test && flutter analyze`
Expected: PASS, with no change to what the existing tests expect in English.

- [ ] **Step 7: Commit**

```bash
git commit -m "feat: follow the language of the system or the one chosen"
```

### Task 2: Shared components and sentences

**Files:**
- Modify: every file in `app/lib/components/` that holds text, `app/lib/l10n/texts.dart`, both ARB files
- Test: `app/test/components/schedule_text_test.dart`, `app/test/components/playing_text_test.dart`, `app/test/l10n/texts_test.dart`

**Interfaces:**
- Consumes: `AppTexts`, `context.texts`, `testApp`
- Produces, in place of the getters and functions that return English today:
  - `frequency.textIn(AppTexts t)`, `schedule.textIn(t)`, `goal.textIn(t)`, `taskDetail(Task task, AppTexts t)`, `problem.messageIn(t)`
  - `dayText(DateTime day, {required DateTime now, required AppTexts t})`, `weekdayName(int weekday, AppTexts t)`, `playing.status(now, t)`, `playing.afterwards(t)`, `playing.duration(now, t)`, `deletingPlayingText(routine, next, {now, t})`
  - `listed(List<Object> items, AppTexts t)`

- [ ] **Step 1: Write the failing tests**

| Case | English | Spanish |
|---|---|---|
| Mon to Fri, exact 17:30 | Mon to Fri, at 17:30 | Lun a vie, 17:30 |
| Mon, Wed, exact 08:00 and 14:00 | Mon and Wed, at 08:00 and 14:00 | Lun y mié, 08:00 y 14:00 |
| Every day, every 60 from 08:00 to 16:00 | Every day, every hour, 08:00 to 16:00 | Todos los días, cada hora, de 08:00 a 16:00 |
| Every 90 min, no window | every 90 minutes | cada 90 minutos |
| 1 and 4 times a day, no window | once a day; 4 times a day | una vez al día; 4 veces al día |
| Goal 1 and 10 | 1 repetition; 10 repetitions | 1 repetición; 10 repeticiones |
| December 15, 2026, seen in 2026 | Tuesday, December 15 | martes 15 de diciembre |
| The same day, seen in 2025 | Tuesday, December 15, 2026 | martes 15 de diciembre de 2026 |
| Playing until December 18 | Vacation is playing until Friday, December 18 | Vacation está activa hasta el viernes 18 de diciembre |
| List of Trabajo, Inglés | Trabajo and Inglés | Trabajo e Inglés |
| List of Agua, Hielo | Agua and Hielo | Agua y Hielo |

Also: a routine called `{Plan} $a 'b'` appears exactly so in `playing.status` and in the delete dialog, in both languages.

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/components test/l10n`
Expected: FAIL, because the functions do not take the texts.

- [ ] **Step 3: Implement**

- Days and months come from `DateFormat` (`MMMMEEEEd`, `yMMMMEEEEd`, `yMMMM`, `EEEE`, `E`) with `t.localeName`. The day toggles use `Mo Tu We Th Fr Sa Su` and `Lu Ma Mi Ju Vi Sá Do`, from the ARB files.
- Counts are ICU plurals. `listed` joins with "and" or "y"; "y" becomes "e" before a word that starts with the sound i: `i`, `í` or `hi`, but not `hia`, `hie` or `hio`.
- `TextListField` receives whole texts from its parent (title of an item, name for adding, name for removing) instead of joining `name` with English words.
- Enum labels leave the enums: a `switch` on the value returns the text.

- [ ] **Step 4: Run all the tests**

Run: `flutter test && flutter analyze`
Expected: PASS. The English expectations of existing tests do not change.

- [ ] **Step 5: Commit**

```bash
git commit -m "feat: write schedules, dates and forms in English and Spanish"
```

### Task 3: Screens

**Files:**
- Modify: every file in `app/lib/screens/`, both ARB files
- Test: `app/test/l10n/no_written_text_test.dart`, `app/test/screens/spanish_test.dart`

**Interfaces:**
- Consumes: everything Task 2 produces
- Produces: no new names

- [ ] **Step 1: Write the failing tests**

`no_written_text_test.dart` reads the Dart files of `lib/components`, `lib/screens` and `lib/app.dart`, and fails with file and line for every string literal that contains a word of two letters or more. It skips imports, comments, `ValueKey`, `PageStorageKey` and "El Patrón". Any other exception is listed in the test with its reason.

`spanish_test.dart` runs the app in Spanish on a real in-memory database:

```dart
// 'the whole path in Spanish': empty Today -> 'El patrón está callado'; create the routine 'Semana',
//   add a task to it, activate it, see 'Semana está activa' in Hoy, pause it, delete it
// 'a copy is named in the language of the app': duplicating 'Semana' suggests 'Copia de Semana'
// 'no alerts today names the day': on a Saturday -> 'Semana no tiene alertas los sábados.'
// 'counts': 'sin tareas', '1 tarea', '3 tareas'; 'en 1 rutina', 'en 2 rutinas'
```

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/l10n test/screens/spanish_test.dart`
Expected: FAIL, listing the texts still written in the screens.

- [ ] **Step 3: Move every text to the ARB files**

The boss keeps his character. These are fixed:

| English | Spanish |
|---|---|
| The boss is quiet | El patrón está callado |
| He does not like it. Play a routine, and its tasks of the day show up here. | Y no le gusta. Activa una rutina y aquí verás sus tareas del día. |
| The boss has nothing to shout about | El patrón no tiene nada que gritarte |
| Give him a task: something you want to do, like going to the gym or studying English. Create your own, or take one from the bank. | Dale una tarea: algo que quieras hacer, como ir al gimnasio o estudiar inglés. Crea la tuya o toma una del banco. |
| The boss wants a plan | El patrón quiere un plan |
| A routine is a plan for your whole week, made of tasks and when to do them. Make one for work, another for vacation. | Una rutina es el plan de toda tu semana: qué tareas y a qué hora. Haz una para el trabajo y otra para las vacaciones. |
| What he shouts when it is time. | Lo que te grita cuando llega la hora. |
| You write what you did. No note, no finish. | Escribes lo que hiciste. Sin nota no terminas. |

- [ ] **Step 4: Run all the tests**

Run: `flutter test && flutter analyze`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git commit -m "feat: show every screen in English and Spanish"
```

### Task 4: Task bank in Spanish

**Files:**
- Create: `app/lib/domain/task_bank_texts.dart`
- Modify: `app/lib/domain/task_bank.dart`, `app/lib/screens/bank_screen.dart`, `app/lib/screens/task_picker_screen.dart`
- Test: `app/test/domain/task_bank_test.dart`, `app/test/screens/spanish_test.dart`

**Interfaces:**
- Consumes: `AppLanguage`
- Produces: `Map<BankSubject, List<Task>> taskBank(AppLanguage language)` in place of the constant; `class BankTexts { final String name; final List<String> messages; final List<String> steps; }`; `copyFromBank(Task task)` unchanged

- [ ] **Step 1: Write the failing tests**

```dart
// 'both languages have the same tasks': ids, order, type, closing, goal and usualSchedule are equal;
//   each task has as many messages and steps in one language as in the other
// 'every task has a name and messages': none is empty in either language
// 'a copy keeps the language it was made in': in Spanish, save '10 lagartijas' from the bank, change
//   to English -> the library still shows '10 lagartijas' and the bank offers '10 push-ups'
```

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/domain/task_bank_test.dart`
Expected: FAIL: `taskBank` is not a function.

- [ ] **Step 3: Split the structure from the texts**

`task_bank.dart` keeps the structure of each task once. `task_bank_texts.dart` has the texts by id and language. The English ones do not change. The Spanish ones are:

| Id | Name | Messages | Steps |
|---|---|---|---|
| `bank-leg-day` | Día de pierna | "Hoy toca pierna. Las escaleras ya saben que vienes." / "En esta oficina nadie se salta el día de pierna." | Calentamiento, 5 minutos / Sentadillas, 4 series de 10 / Desplantes, 3 series de 12 / Puentes de glúteo, 3 series de 15 / Elevaciones de pantorrilla, 3 series de 15 / Estiramiento, 5 minutos |
| `bank-push-ups` | 10 lagartijas | "Diez lagartijas. El piso anda preguntando por ti." / "Abajo, arriba, diez veces. Yo cuento, y cuento despacio." | |
| `bank-stretching` | Estiramiento | "Pareces silla de jardín doblada. Estírate." / "Tócate la punta de los pies. Si no llegas, salúdalos de lejos." | Cuello y hombros / Espalda / Cadera / Piernas |
| `bank-language-practice` | Practicar idiomas | "Quiero oír verbos. Y bien conjugados." / "Hoy hablas. Mañana te entienden. A lo mejor." | Escucha algo corto / Repítelo en voz alta / Escribe cinco frases tuyas |
| `bank-vocabulary-review` | Repasar vocabulario | "Ayer te sabías esa palabra. ¿Dónde la dejaste?" / "Diez minutos con tus palabras. Te extrañan." | |
| `bank-foreign-show` | Ver una serie sin subtítulos | "Sí, te estoy ordenando ver la tele. Sin subtítulos." / "Luego me cuentas de qué trató. Si lo inventas, me voy a dar cuenta." | |
| `bank-focused-study` | Estudio concentrado | "Cincuenta minutos, una sola materia. El celular espera en el pasillo." / "Siéntate. Abre el libro. Sorpréndeme." | Deja el celular lejos / Elige un solo tema / Estúdialo / Escribe lo que aprendiste |
| `bank-read` | Leer | "Ese libro lleva semanas cuidándote la página. Respétalo." / "Veinte minutos de lectura. Los memes no cuentan." | |
| `bank-review-notes` | Repasar tus notas | "Tú lo escribiste. Ahora averigua qué dice." / "Tus notas de la semana quieren una junta contigo." | |
| `bank-work` | Trabajo | "La oficina está abierta. Haz como que trabajas. O mejor, trabaja." / "Ocho horas. Yo traje mi propia silla." | |
| `bank-plan-the-day` | Planear el día | "¿Cuál es el plan? «Ahí vemos» no es un plan." / "Tres cosas para hoy. No treinta. Tres." | Revisa el calendario / Elige tres cosas que vas a terminar / Decide cuál va primero |
| `bank-check-email` | Revisar el correo | "Abre el correo. Contesta, archiva y cierra. Entras y sales." / "Alguien «nomás quería dar seguimiento». Hazle el día." | |
| `bank-drink-water` | Tomar agua | "Agua. La transparente. No, el café no cuenta." / "Hasta mi cactus toma más agua que tú." | |
| `bank-walk` | Salir a caminar | "Para afuera. El sol anda preguntando por ti." / "Camina. El sillón va a seguir ahí cuando vuelvas. Ya revisé." | |
| `bank-bedtime` | Dormir a tiempo | "A la cama. El internet va a seguir ahí mañana." / "¿Un capítulo más? No nací ayer. Apaga la luz." | Pon la alarma de mañana / Deja el celular lejos de la cama / Apaga la luz |

Subjects: Ejercicio, Idiomas, Estudio, Trabajo, Hábitos saludables.

- [ ] **Step 4: Run all the tests**

Run: `flutter test && flutter analyze`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git commit -m "feat(routines): offer the task bank in Spanish"
```

### Task 5: Spanish on every screen size

**Files:**
- Modify: the tests that check screens at 320 px and 200% text, any component that does not hold Spanish, `README.md`, `docs/superpowers/design/stage-1a.md`
- Test: the same files in `app/test/`

**Interfaces:**
- Consumes: everything above
- Produces: no new names

- [ ] **Step 1: Run the layout tests in both languages**

Every existing test that checks a screen or component at 320 px or with 200% text runs once per language. Settings joins them. Each also checks that no word of a band title is split between two lines.

Run: `flutter test`
Expected: the cases that do not hold Spanish FAIL. If none does, record it in the report.

- [ ] **Step 2: Fix the layout, not the text**

Let the component wrap or grow, as it does in English. Shorten a Spanish text only when it stays natural and keeps the glossary.

- [ ] **Step 3: Look at every screen in Spanish**

Render each screen at 390x844 and 1280x800, light and dark, to pictures outside the repository, and look at them: nothing in English, nothing cut off, accents and `¿ ¡ ñ` drawn in both fonts.

- [ ] **Step 4: Update the documents**

`README.md` says which languages the app speaks and how to add a text or a language. `stage-1a.md` lists the Settings screen and its action in Today's band.

- [ ] **Step 5: Run everything and build**

Run: `flutter test && TZ=America/New_York flutter test && flutter analyze && flutter build linux --release && flutter build apk --release`
Expected: PASS, and both builds finish.

- [ ] **Step 6: Commit**

```bash
git commit -m "feat: fit Spanish on every screen size"
```

- [ ] **Step 7: Try it by hand (the user)**

On the PC and the phone: the app opens in the language of the system, what was saved before is still there, and Settings changes the language at once and keeps it after closing.
