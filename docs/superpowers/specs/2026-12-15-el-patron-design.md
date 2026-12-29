# El Patrón: design

Status: approved by the user on 2026-12-15, including the task and routine model (4.1), shared components (5.1) and local data (5.2).

Markers: **[User]** = requested or decided by the user. **[Proposal]** = our call, open to correction.

## 1. Intent

A routine app that behaves like an invasive boss. When an activity is due, it covers the PC and phone screens. It records the time spent and what was learned. If the person does not comply, it tells them which apps took their time.

**Why [User]:** to focus and to record time spent on routines (study, exercise or others), not for the exercise itself. Usage tracking exists so people can see what distracts them, not to spy on them.

**Who for [User]:** the author first, then other people with their own accounts.

## 2. Goals

- Personalized full-screen alerts on Windows, Linux (Hyprland and Ubuntu) and Android. [User]
- One account syncs phone and PC. [User]
- Sessions with recorded time and a closing note. [User: the notes; Proposal: the flow]
- A report of apps used on PC and phone, with suggested limits. [User]
- Connect several Google and Outlook accounts, import several calendars, and create routines that also appear in them. [User]
- A single repository with installation instructions and compiled downloads. [User]

## 3. Out of scope

- Reading, storing or requesting access to email. [User]
- Closing or blocking apps. [User]
- Verifying completion with a camera or sensors. [Proposal]
- iOS and macOS in the first version; the design must not rule them out. [User]
- Identifying websites inside a browser: only the browser is reported. [Proposal]

**It fails if:** an alert can be missed without noticing; the app prevents using the device in an emergency; it punishes background music; or it stores private content.

## 4. Behavior

### 4.1 Tasks, routines and schedules

- **Task:** something the person does, such as Gym, English, Work or 10 push-ups. It is created once, kept in the person's library and reused in any routine. [User]
- **Routine:** a named plan for the whole week, such as "Better programmer" or "Vacation", built from tasks. [User]
- **Entry:** a task placed in a routine, with its schedule there.

**Task.** It has a name, personalized messages, a type (study, exercise, other), a goal (minutes or repetitions), a closing type (required note, optional note, quantity), an optional list of steps, such as the exercises of a leg day, and a usual schedule. Study requires a note by default; exercise asks to confirm the quantity, with an optional note. [Proposal]

**Schedule.** Weekdays plus one frequency [User: the frequencies; Proposal: the details]:

| Frequency | Example | Times |
|---|---|---|
| Exact times | 8:30 and 14:00 | As written |
| Every so often | Every hour, 9:00 to 16:00 | From the start to the end of the window, both included |
| Times per day | 4 times, 9:00 to 15:00 | Spread evenly, both ends included; once a day uses the start |

A schedule can add a reminder some minutes before, as a normal notification. Times are local to each device. [Proposal]

**Inheriting a schedule.** Adding a task to a routine opens its usual schedule already filled in, to keep it or change it. [User] An inherited schedule follows later changes to the usual one. Editing it from a routine asks whether to change only that routine, which then gets its own schedule, or the usual schedule everywhere. [Proposal]

**Time blocks.** A task such as Work, 8:00 to 16:00, can be a block that contains other entries, such as 10 push-ups every hour. [User] Entries inside use the block's days and hours unless they set their own. A block starts with a normal notification and has no session, so it never holds back the alerts inside it. [Proposal]

**Play.** Exactly one routine is active, or none. Playing one pauses the previous one. [User] More rules [Proposal]:

- Play can have an end date; the previous routine then becomes active again.
- Switching during the day cancels the pending occurrences of the previous routine, without counting them as misses.
- A routine can be duplicated. The copy uses the same tasks and can be edited separately.
- A task keeps a single history across routines. Editing a task or schedule never changes what was already recorded.
- Deleting a task removes it from every routine, after a warning, and keeps its history.

**Task bank.** The app includes ready-made tasks grouped by subject, with at least 5 in each: exercise, languages, study, work, healthy habits such as drinking water, food, home, personal care, calm, art and music, money, family and friends, and pets and plants. A search finds them by the name of the task or of the subject, and a choice shows a single subject. [User] Adding one copies it to the library, where it can be changed freely. The bank ships with the app and works offline; sharing tasks between people is out of scope. [Proposal]

### 4.2 Alert

At the set time the alert covers the screen of every device that is on. It shows the message, the goal and these actions:

- **YES, PATRÓN** (start): opens the session and removes the alert from the other devices.
- **Snooze 5 min:** at most twice per occurrence, counted across connected devices. Offline, each device applies its own maximum.
- **Skip this task:** removes only this occurrence; the day's other tasks continue. [User]
- **Emergency, do not disturb today:** silences every alert on the account until the end of the day. [User] It also stops usage tracking and scolding for that day, and can be turned off earlier from the app. [Proposal]
- **Already done:** available on every task, by holding for 3 seconds. Opens the closing step and asks for the time or quantity, marked as "self-reported". [User: the action; Proposal: the details]

A skipped or silenced occurrence can still be completed later that day from the app. [Proposal]

On Android the alert turns the screen on even when locked and sounds like an alarm. On PC it sounds if the user session is open. Sound can be muted per task. [Proposal]

If the device was off, or the PC was locked, the alert appears on login or unlock if the occurrence is still pending that day. Several pending alerts appear one at a time, oldest first. [Proposal]

When a task repeats during the day, an unanswered occurrence is missed as soon as the next one is due, so alerts never pile up. Progress reads "6 of 8 today", and missed ones can be made up from the app until the day ends. [Proposal]

On PC, a system notification with the same message accompanies every alert, because the alert cannot cover a lock screen. [User] It is removed when the alert is answered. Whether it shows while locked depends on the lock screen and its settings. [Proposal]

If the alert window is closed any other way, it reappears within 10 seconds while the app is alive. The app does not try to survive being killed, or force-stopped on Android. [Proposal]

### 4.3 Sounds, messages and voice

- Each task can use an included sound or the person's own audio. [User]
- Each task can have several messages; each alert picks one at random without repeating the previous one. [User]
- The alert can speak the message. [User] It uses the voices installed on each system, offline and free. On Linux they may sound robotic or be missing; the chosen audio then plays instead. [Proposal]
- People can also record or import their own voice. [Proposal]
- **Character:** the app speaks as "El Patrón", a kingpin who intimidates you into complying. [User] He is fictional, exaggerated and humorous; included text has no real people, cartels, weapons or explicit threats. [Proposal]
- Message packs by tone: friendly, **patrón** and **unfiltered**, with profanity. The default is patrón; unfiltered is opt-in. Messages people write themselves are not censored. [Proposal]
- Messages sync. Personal audio stays on the device where it was added; other devices play the included sound. [Proposal]

### 4.4 Session

On start, the alert shrinks to a small window (a persistent notification on Android) with a timer, Pause and Done. Reaching the goal notifies without covering the screen. Done opens the closing step. Finishing before the goal saves the real time and marks the occurrence "partial". Only one session can run at a time per account. [Proposal]

More rules [Proposal]:

- A session can be paused or finished from any connected device.
- If another task comes due during a session, its alert appears and the session pauses, then resumes once the alert is answered and its session, if any, ends.
- After 30 min paused, or at twice the time goal (60 min for repetition goals), the app asks whether the person is still there. With no answer in 10 min, it closes the session as "partial", counting time up to the question, and asks for the note later.
- After a shutdown or crash, the session is restored as paused, with time up to the last saved mark (every minute).
- A session that crosses midnight belongs to the day it started.
- If two offline devices create sessions for the same occurrence, both are kept and overlapping time counts once.

### 4.5 Occurrence states

`pending → in session → done | partial`, `pending → skipped`, `pending → emergency` (all of that day's pending ones), `pending → cancelled` when switching routines, or `pending → missed` when the task's next occurrence is due or the local day ends. From `skipped` or `emergency` an occurrence can move to `in session` or `done` the same day. The same applies to `missed` occurrences made up that day. Emergencies and cancellations do not count as misses in the totals; skips do.

### 4.6 Usage tracking

- The tracking window runs **from the alert time until the occurrence is done, partial or cancelled, its next occurrence is due, or the day ends**. Skipping does not close it, so the app can show where that time went; Emergency closes all windows. Nothing is recorded outside it. Overlapping windows do not duplicate time in the daily total.
- The foreground app counts while the screen is unlocked. Background apps, such as music, do not. On PC, counting stops after 5 min without keyboard or mouse: undercounting a video is better than accusing someone who walked away. [Proposal]
- Stored: device, app identifier and name, and time interval. **Never** window titles, addresses or content.
- Each app is marked per activity type as "helps me", "distracts me" or "unclassified". All start unclassified and are reported neutrally; only distracting ones cause scolding.
- Requires explicit consent on each device. Without it the app works, but has no reports. People can delete their records. Intervals are deleted after 90 days. [Proposal]

### 4.7 Scolding and recommendations

Shown when closing a session, when a snoozed alert returns, and in a summary of the previous day on first use in the morning. Example:

> You didn't do your 15 push-ups. Since 7:00 you spent 42 min on TikTok and 18 min on Instagram.

These are templates; no AI is used. If a distracting app appears in 3 of a task's last 5 occurrences, the app suggests a daily limit in minutes. The limit only warns and is measured inside tracking windows. On Android the warning may be a few minutes late, to avoid a permanent service. [Proposal]

### 4.8 History

A daily list with state, time, quantity and note. Weekly totals per task, across routines. [Proposal]

### 4.9 Calendars

- People connect several Google and Microsoft accounts and choose which calendars to import.
- Each calendar has a level: **invasive**, **normal notification** (default) or **view only**. [Proposal]
- An invasive event behaves like an "other" task lasting as long as the event, but expires when the event ends: no alert or tracking after that. The note is optional. All-day events never cover the screen. [Proposal]
- A routine's entries can be published to a chosen calendar as recurring events while the routine is active. The app is the source of truth for them and the external calendar for its own events: outside changes to published entries are not imported. Events created by the app are marked so they are not imported again. [Proposal]

### 4.10 Languages

The app speaks English and Spanish. [User] More rules [Proposal]:

- It uses the language of the system. Systems in any other language get English. Settings can fix the language on each device, and the choice is not synced.
- Spanish is Mexican and informal (`tú`). El Patrón's lines are written for each language, not translated word for word.
- What people write is never translated: names, notes and messages. A task copied from the bank keeps the language it was copied in.
- Dates, plurals and lists follow each language. Hours use 24 hours in both.
- Message packs exist in both languages, and the voice uses the language of the app.

**Ways considered:** Flutter's own system, with one text file per language (chosen: it is official, works offline and handles plurals); a third-party package, which adds a dependency for the same result; and our own maps of texts, which would need plural and date rules written by hand.

## 5. Architecture

```
Flutter app (Windows, Linux, Android)
  ├─ shared interface and logic
  ├─ local SQLite database (Drift) + change queue
  └─ native modules: Alert · Usage · Background
            │
        Supabase: Auth · Postgres with RLS · Realtime · Edge Functions
            │
        Google Calendar API · Microsoft Graph · FCM
```

Native modules expose the same interface to Dart; the rest of the app does not know the operating system.

**Rust on PC.** The user wants to practice Rust with this project. [User] It is used in one module for Windows and Linux, connected with `flutter_rust_bridge`: foreground app, inactivity and usage interval calculation. [Proposal] It arrives in stage 3; stage 0 checks that it compiles and connects on Windows and Linux. The alert window uses Flutter's native code on each system, the GNOME extension is JavaScript and the Android modules are Kotlin.

| System | Alert | Foreground app | Background |
|---|---|---|---|
| Windows | Borderless topmost window, one per monitor | Active window API | Tray, starts with the session |
| Hyprland | Overlay layer with `layer-shell`, one per monitor | Hyprland IPC | User service or autostart |
| Ubuntu (GNOME) | Our GNOME Shell extension; without it, an ordinary, less reliable full-screen window | The same extension | Autostart |
| Android | Exact alarm and full-screen intent; overlay permission while in use | `UsageStatsManager` | Alarms, and a foreground service during sessions |

If a permission or the extension is missing, the app says so and uses the best option available: a maximum-priority notification, or a report without that device. The device is flagged "non-invasive alerts" until fixed. [Proposal]

### 5.1 Shared components

Each concept has one component and one set of rules, used everywhere it appears. Screens differ only in the data they pass in and what they do with the result. [User] They are built from `shadcn_ui`, the library used for the whole interface. [User] The components are [Proposal]:

| Component | Edits | Used to |
|---|---|---|
| `TaskForm` | Name, type, goal, messages, sound, steps and closing type; contains `ScheduleEditor` | Create a task, edit one, and review one from the bank before adding it |
| `ScheduleEditor` | Days, frequency and reminder; contains the three below | Set a usual schedule, inherit one, or give a routine entry its own |
| `WeekdayPicker` | Days of the week | Inside `ScheduleEditor` |
| `FrequencyPicker` | Exact times, every so often, or times per day | Inside `ScheduleEditor` |
| `TimeField` | One time of day | Every time in the app |

- Creating opens a component empty; editing, inheriting and adding from the bank open the same one already filled in. [User]
- When a task is added to a routine, `ScheduleEditor` opens with its usual schedule. Saving it unchanged keeps it inherited; changing it asks whether the change is only for this routine or everywhere. [Proposal]
- A bank task has the same structure as a library task, so adding it is a copy, not a conversion. [Proposal]
- Validation and the calculation of alert times live in shared Dart code outside the interface. The preview in `ScheduleEditor` and the real alerts use the same calculation, so they cannot disagree. [Proposal]

### 5.2 Local data

Each device keeps a complete SQLite database through Drift, a Dart library with checked queries and migrations. The app always reads and writes there, online or not; Supabase only receives and delivers changes. [User: an offline database; Proposal: SQLite with Drift]

| Table | Holds |
|---|---|
| `tasks` | The library, with steps and messages |
| `schedules` | Days, frequency, window and reminder |
| `routines` | Plans |
| `routine_entries` | A task in a routine, its parent block, and its own schedule or none if inherited |
| `activations` | Which routine was active and when |
| `device_settings` | Choices for this device only, such as the language and the appearance; never synced |
| `occurrences` | What was due, its state, and a copy of the name and goal at that time |
| `sessions` | Recorded time, quantity and note |

Every synced row has a UUID, an update time and a deletion mark from stage 1, so stage 2 does not have to rebuild the tables. The exact columns are left to the builder. [Proposal]

### 5.3 Sync

- An account is required to use the app. [User] It arrives in stage 2; stage 1 builds have no sign-in, and their data is uploaded on the first one. Identifiers are UUIDs from stage 1. [Proposal]
- Sign-in uses email and password, or Google, with password recovery by email. Only the first sign-in on a device needs internet. An expired session asks to sign in again, but never stops alerts or hides local data. [Proposal]
- Signing out deletes that device's data, after warning about changes not yet synced. [Proposal]
- Alerts are calculated from local data, so they fire offline.
- Synced: account, tasks, schedules, routines, entries, activations, occurrences, sessions, notes, app classification, limits and usage intervals.
- An occurrence identifier derives from its entry, date and time, so every device refers to the same one.
- Conflicts: for tasks, schedules, routines, entries and activations the last change wins; for occurrences a completed state beats any other, and `emergency` and `skipped` beat pending and missed. Sessions are never overwritten.
- PCs receive changes through Realtime. Android receives them through FCM when the app is closed.

### 5.4 Security

- Row Level Security on every table: each person sees only their own data.
- Calendar tokens are stored encrypted on the server and never sent to devices. Only calendar permissions are requested.
- Deleting the account removes all data and tokens. Google access is also revoked; for Microsoft the app explains how to remove it. The app first asks whether to delete published events.
- A privacy notice is required before opening to the public.

## 6. Distribution

- One repository with a README: installation per system, permissions and development setup.
- Code, documentation and commits are in English. [User] The app speaks the languages in section 4.10, and people can write their own messages and notes in any language.
- Commits follow Conventional Commits. [User]
- GitHub Actions runs the tests on every change. Tagging a `v*` version builds and publishes to GitHub Releases: signed `.apk`, `.exe` installer, `.deb` and AppImage.
- Binaries are not stored in the code. Keys live in GitHub secrets.
- The `.exe` is unsigned at first; Windows shows a warning, explained in the README.
- Google Play comes later. It restricts full-screen alerts and usage access, so both need justification. Direct `.apk` downloads do not depend on it, but Google is extending developer verification to apps outside Play: registration is needed before opening to the public. The README will explain Android's "restricted settings".

## 7. Stages

Each stage has its own plan and leaves something usable, except stage 0.

0. **Throwaway risk test:** full-screen alert on Hyprland, Ubuntu, Windows and Android. If any fails, the design is revised.
1. **Tasks, routines, task bank, alerts, sounds and voice, sessions, notes and history**, local only, with automatic builds.
2. **Account and sync.**
3. **Usage tracking, scolding and limits.**
4. **Google and Outlook calendars**, in production but not verified by Google, which then shows a warning and allows 100 people in all. With test users, it would expire the connection every 7 days.
5. **Public opening:** privacy notice, domain, Google verification and developer registration.

## 8. Approaches considered

- **A. Flutter for everything (chosen by the user).** The same screens on every system, and it leaves the door open to Apple. In exchange, alerts and usage need native code; the PC usage part is in Rust.
- **B. Tauri on PC and Kotlin on Android.** More direct control, but every screen is built twice.
- **C. Installable web app.** Rejected: it cannot cover the screen or know which apps are used.

Backend: Supabase (accepted by the user) instead of a custom server, to avoid focusing on the backend.

## 9. Testing

- Components: each shared component opens empty and filled in, and returns the same data it was given when nothing changes.
- Unit: occurrence calculation for every frequency, inherited schedules, switching routines, states, conflicts, usage windows and scolding text, including clock and time zone changes.
- Integration: RLS policies with two users, and sync between two devices, online and offline.
- Manual per version: alerts on each system with several monitors, full-screen video, a locked device and a reboot.

**Available devices [User]:** PCs with CachyOS and Hyprland, a Xiaomi 15T (the user said 15T Pro, but the phone reports 15T), and access to Ubuntu and Windows machines. Exact versions are recorded in stage 0. Xiaomi restricts background apps, so the app includes a guide to enable autostart, unrestricted battery, pop-up windows and the lock screen. Stage 0 must test the alert with the phone locked, after several idle hours and after a reboot.

## 10. Left to the builder

Flutter packages, state management, exact table schema, AppImage format, and visual design, which is shown to the user before it is built.

## 11. Name and repository

Name: **El Patrón**, from the repository the user created, [`En8oy/el-patron`](https://github.com/En8oy/el-patron). [User] It plays on the boss who gives orders and the pattern that becomes a habit. Tagline: "Find your pattern." [Proposal]

Base identifier: `elpatron`. Name availability must be checked before publishing the first `.apk`, because changing the identifier later creates a different app.
