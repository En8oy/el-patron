# El Patrón

An invasive routine reminder for Android, Windows and Linux. Find your pattern.

**Status:** early prototype. You can build routines from tasks, play one and
see its plan for today. On Linux and Android it also alerts you when each task is
due. On Windows it does not yet, and there is nothing to install yet: the only
way to try it is to run it from source.

## Your account

The app needs an account, so that your phone and your PC have the same tasks and
routines. You sign in with Google, or with an email and a password of 8 to 72
characters.

Creating an account with an email, and recovering a password, need emails with
a code, which the hosted project does not send yet. Until then the app offers
only Google and signing in to an account that already exists. A build with
`--dart-define=EMAIL_CODES=true` offers both, once the project sends those
emails: [steps 5 and 6 of the setup](docs/supabase-setup.md#5-set-up-your-own-email-service).

- The first time on a device, El Patrón introduces himself before the sign-in, and
  offers what the alerts need there: the permissions on Android, and starting with
  the session on Linux. You can skip it: **Settings** has the same.
- Only the first sign-in on a device needs internet. After it the app works with
  or without it, and sends your changes when it can.
- Signing out deletes the tasks and routines from that device, after sending to
  your account the changes not sent yet. If some cannot be sent, the app warns
  you first. The language, the appearance, the style and the colors stay on each
  device.
- You can delete your account, with everything in it, from Settings.

The app talks to the project's hosted Supabase.
[Setting up the hosted project](docs/supabase-setup.md) says how it was set up.

## Alerts on Linux

At the time of a task, El Patrón covers every monitor until you answer, or shows
a normal notification, as the task says. An alert that nobody answers closes
after 10 minutes and leaves a notification.

- The app has to be open. While alerts are on, closing its window only hides it.
  Opening the app again shows that same window. During a supervised task it first
  asks whether to leave it.
- **Start with the session**, in **Settings**, opens it without its window when
  you log in. It needs a desktop that reads `~/.config/autostart`, as GNOME and
  KDE Plasma do. In one that does not, such as Hyprland or Sway on their own, make
  the desktop run the program with `--background`.
- Without a service that shows notifications, such as `mako` or `dunst`, those of
  the alerts are lost after 30 minutes. **Today** says so meanwhile.
- The alert goes over everything in desktops with the `wlr-layer-shell` protocol,
  such as Hyprland, Sway and KDE Plasma on Wayland. In the others, such as GNOME,
  it is an ordinary window in full screen.
- It cannot cover the lock screen: a notification goes with it.

## Alerts on Android

At the time of a task, El Patrón covers the screen, also over the lock screen,
or shows a normal notification, as the task says. The app can be closed.

- It needs permissions, which **Settings** lists while they are missing. Without
  them, an alert that covers the screen is only a notification with the sound of
  an alarm.
- Phones of some brands, such as Xiaomi, also stop the apps that they do not
  know. Allow the steps that **Settings** shows.
- The phone knows the alerts of the next 14 days. A notification asks you to open
  the app when 2 days are left, and what you change on another device arrives
  when you open it.
- After a restart there are no alerts until you unlock the phone once.

## Run it from source

Install [Flutter](https://docs.flutter.dev/install) 3.50.3 and what your
platform needs:

- **Linux:** `clang`, `cmake`, `ninja`, `pkg-config`, the GTK 3 development
  files, those of `gtk-layer-shell`, which covers the screen, and the GStreamer
  ones, which play the sounds. On Ubuntu:
  `sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev libgtk-layer-shell-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev`
  A build also needs `libgtk-layer-shell0`, or `gtk-layer-shell` on Arch and
  CachyOS, where it runs.
  To hear the sounds you also need `gstreamer1.0-plugins-good`, or
  `gst-plugins-good` on Arch and CachyOS.
- **Windows:** Visual Studio with the "Desktop development with C++" workload.
- **Android:** the Android SDK and JDK 17, and a phone with USB debugging on.

Then, from the `app` folder:

```sh
flutter pub get
flutter run -d linux
```

Use `-d windows`, or the id that `flutter devices` shows. On Linux there is a
single El Patrón at a time: with one already open, maybe hidden, this only shows
its window and ends.

### Against a local server

To try changes to the server without touching the hosted one, run Supabase on
your PC. It needs [Docker](https://docs.docker.com/get-started/get-docker/),
running, and [Node.js](https://nodejs.org/), for `npx`. Start it from the root of
the repository. The first time it downloads several images.

```sh
npx supabase@3.7.0 start
npx supabase@3.7.0 status    # shows the publishable key
```

Then, from the `app` folder, with that key, which begins with `sb_publishable_`:

```sh
flutter run -d linux --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_KEY=<publishable key> --dart-define=EMAIL_CODES=true
```

Keep `EMAIL_CODES=true`: without it the app offers no way to create an account
with an email, and the local server has no Google.

On an Android phone or emulator that address is the device itself, so send its
port to your PC first:

```sh
adb reverse tcp:54321 tcp:54321
```

Create an account with any email: the local server sends nothing out, and shows
the email with the code at <http://127.0.0.1:54324>. Signing in with Google is
not set up in the local server. When you finish, `npx supabase@3.7.0 stop` stops
it and keeps its data.

To build it instead, adding the same `--dart-define` options:

| Command | Result, inside `app` |
|---|---|
| `flutter build linux --release` | `build/linux/x64/release/bundle/` |
| `flutter build windows --release` | `build/windows/x64/runner/Release/` |
| `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |

Run the tests with `flutter test`. Those that need the local server are left out:
[CONTRIBUTING.md](CONTRIBUTING.md#server-tests) explains how to run them.

The sounds in `app/assets/sounds` are made by `tool/make_sounds.dart`. To change
them, edit it and run `dart run tool/make_sounds.dart` from `app`.

## How it looks

In Settings you choose one of four styles, comic, pixel art, neon and elegant, a
main color and a color for the buttons, and light or dark.
[Styles and colors](docs/superpowers/specs/2026-12-22-styles-and-colors-design.md)
describes them.

El Patrón himself reacts to what you do. [The brand](docs/brand/README.md) has the
logo, the mascot and the icons, and how to use them.

## Routines as files

In Routines, Import reads a routine from a JSON file. You see how many tasks it
has and on which days, and it is added as a new routine: nothing you have
changes. A file that cannot be used says what to correct.
[The routine format](docs/routine-format.md) explains that JSON, for a person or
an AI to write one.

## Languages

The app speaks English and Spanish. It follows the language of the system, or the
one chosen in the Settings section. A system in any other language gets English.

No text is written in the code of the screens: each one is a message in
`app/lib/l10n`, with one file per language. To add a text:

1. Add it to `app_en.arb`, with each of its placeholders and their types, and to
   `app_es.arb` with the same key and placeholders.
2. Run `flutter gen-l10n` from `app`, and commit the files it writes.
3. Use it as `context.texts.yourKey`.

The tasks of the bank are the exception: their texts are in
`app/lib/domain/task_bank_texts.dart`.

To add a language, such as French:

1. Copy `app_en.arb` to `app_fr.arb`, set its `@@locale` to `fr`, translate it and
   run `flutter gen-l10n`.
2. Add it to `AppLanguage` in `app/lib/domain/language.dart`, with its code and
   its own name. Settings offers it from there.
3. Add the texts of the bank in that language to `task_bank_texts.dart`.
4. Run the tests. They fail when a text, a placeholder or a task of the bank is
   missing, and when a title does not fit on one of the screens they open.

See [CONTRIBUTING.md](CONTRIBUTING.md) before committing.
