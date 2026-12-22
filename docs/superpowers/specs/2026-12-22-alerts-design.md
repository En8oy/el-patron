# Alerts on Linux and Android: design

Extends section 4.2 of [the approved design](2026-12-15-el-patron-design.md) and brings into the app what [the prototype](../spikes/stage-0-results.md) proved. **[User]** marks what the user decided; **[Proposal]** marks our calls.

## 1. Why

The user plays a routine of 14 or 15 tasks a day, and nothing tells them when one is due. [User]

**It would be a failure if:** an alert is missed and nobody notices; an alert locks someone out of their device; or there are so many full-screen alerts that the person learns to ignore them.

## 2. Scope

**Now:**

1. Alerts at the time of each task of the routine that plays, on Linux and on Android. [User]
2. For each task, a choice: cover the screen, or a normal notification. [User]
3. Buttons to start, wait 5 minutes or skip. [Proposal]

**Next, in a design of its own:** an answer on one device takes the alert away from the other. Until then each device alerts on its own, and the person answers on both.

**Later:** Windows; GNOME, whose extension is not built; saving what was done, and history; voice and own sounds; emergency; scolding.

## 3. What the person sees

### 3.1 The full-screen alert

                16:30
       Gym: legs
       "Good technique before weight."

            [ YES, PATRÓN ]
       [ In 5 minutes ]  [ Skip ]

- It shows the time, the name, the goal or parts, and one of the messages of the task at random, not the one of the last time. Without messages, a line of El Patrón. It has the style, colors and language of the app.
- **YES, PATRÓN** closes it. A supervised task opens the app and starts its supervision.
- **In 5 minutes** brings it back, at most twice; then the button is gone.
- **Skip** closes it, only this time.
- It sounds for one minute, and then stays in silence. On Android it also vibrates.
- After 10 minutes without an answer it closes and leaves a notification. So a mistake of ours can never lock anyone out.
- On Linux it covers every monitor, and answering on one closes all. Every button works with the keyboard.
- Several at the same time appear one after another.
- During a supervision, a new alert is only a notification: it does not cover what the person is doing.

### 3.2 The normal notification

The name, the goal and the message, with the normal sound of the system. Touching it opens Today. Two kinds are always like this: the early warning of `reminderMinutes`, and the start of a block.

### 3.3 Choosing

- The form of a task has **How it alerts**: cover the screen, or notification.
- A task without a choice follows its type: study and exercise cover the screen, the others notify. So a routine that is already there works from the first day.
- A routine has **Alerts**, a list of its tasks where several are changed at once.
- The choice belongs to the task, and syncs.
- The file format gains an optional `alert`: `"fullScreen"` or `"notification"`. Older apps ignore it, so the version stays 1.

### 3.4 Settings

A section **Alerts**, of this device only:

- Alerts on or off. On by default.
- **Try it in 10 seconds**, with a real full-screen alert.
- Android: each missing permission with a button to fix it, and the steps of Xiaomi that no app can check: autostart, battery without restrictions, lock screen and windows from the background. While something is missing, Today says that alerts can fail.
- Linux: **Start with the session**, off until the person turns it on, and **Quit**.

## 4. How it works

### 4.1 Shared

A pure function in `lib/domain` gives the alerts of the next 14 days from the routines and activations, with the same calculation as Today. Each has an identity (entry and time), its kind, and its texts. Whatever changes the routines, what plays, the language or the clock calculates them again.

An alert that could not appear on time still does up to 30 minutes late. Older ones are only seen in Today. What was already answered on this device is remembered there, so that it does not come back after a restart.

### 4.2 Android

- Dart gives the list to Kotlin, which stores it and sets only the next one with `setAlarmClock`. When it fires, it sets the one after. So it works with the app closed.
- It sets it again after a restart, an update of the app, or a change of the clock or time zone.
- Full screen is an activity of its own over the lock screen, as in the prototype, with its own Dart entry point.
- **A change made on the PC reaches the alarms of the phone when the app is opened there.** Nothing syncs in the background yet.
- When 2 days of alerts are left, a notification asks to open the app.

### 4.3 Linux

- The app that is open decides when. For each monitor it launches its own executable with `--alert`, which covers it with `gtk-layer-shell`, and learns the answer from its exit code. If that process dies, it comes back after 2 seconds, up to 5 times; then a notification takes its place.
- Closing the window hides it, and the app goes on. Opening the app again shows that same window. The first time, a notification says so.
- During a supervision that has not finished, closing asks whether to leave it, and the window hides only then. Hidden and unfinished, it would turn every later alert into a notification without saying why.
- **Start with the session** writes a file in `~/.config/autostart`, which opens the app without its window. Turning it off deletes it.
- With the app closed for good there are no alerts, and Settings says so.
- An alert cannot cover the lock screen. It is there on return, and a notification goes with it.
- Without `layer-shell` it is an ordinary full-screen window.

### 4.4 Data

`tasks` gains a synced column, `alert`, that accepts null. It needs a local migration and one of the server. **The hosted project has to get it before this app is used with the account; that step is done only with the user's permission.** What is answered and the settings of 3.4 stay on the device.

## 5. Approaches

**Linux**

- **A. The app itself stays in the background (recommended).** One program, one database, and what the prototype proved. It has to be running.
- **B. A separate service of the system.** Survives closing the app, but it is a second program to install, update and share the database with.

**Android**

- **A. Our own alarms in Kotlin, as in the prototype (recommended).** It already covered the locked Xiaomi, and we control sound and screen.
- **B. A package of alarms or notifications.** Less code, but full screen over HyperOS would have to be proved again, and its screen is less ours.
- **C. A permanent service.** A notification always there, more battery, and HyperOS kills it anyway.

## 6. Order of the work

1. The choice for each task, with its column, form, list and format.
2. The shared calculation and the alert screen.
3. Linux. The user can use it from here.
4. Android.
5. Trying it on the real devices.

## 7. Testing

- Automatic: the calculation (blocks, warnings, several at once, midnight, clock changes, what plays ends), snoozing, late alerts, answers, the format, the migration, and the screens in both languages, all styles, 200% text and 320 px.
- By hand on Hyprland: two monitors, full-screen video, locked, asleep, app hidden, starting with the session.
- By hand on the Xiaomi, which the prototype left untested: locked for 8 hours, after a restart, Do Not Disturb, removed from recents, and without each permission.
- What was not tried is said.
