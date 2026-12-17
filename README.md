# El Patrón

An invasive routine reminder for Android, Windows and Linux. Find your pattern.

**Status:** early prototype. You can build routines from tasks, play one and
see its plan for today. It does not alert you yet, and there is nothing to
install yet: the only way to try it is to run it from source.

## Run it from source

Install [Flutter](https://docs.flutter.dev/install) 3.50.3 and what your
platform needs:

- **Linux:** `clang`, `cmake`, `ninja`, `pkg-config`, the GTK 3 development
  files and the GStreamer ones, which play the sounds. On Ubuntu:
  `sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev`
  To hear the sounds you also need `gstreamer1.0-plugins-good`, or
  `gst-plugins-good` on Arch and CachyOS.
- **Windows:** Visual Studio with the "Desktop development with C++" workload.
- **Android:** the Android SDK and JDK 17, and a phone with USB debugging on.

Then, from the `app` folder:

```sh
flutter pub get
flutter run -d linux    # or windows, or the id that `flutter devices` shows
```

To build it instead:

| Command | Result, inside `app` |
|---|---|
| `flutter build linux --release` | `build/linux/x64/release/bundle/` |
| `flutter build windows --release` | `build/windows/x64/runner/Release/` |
| `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |

Run the tests with `flutter test`.

The sounds in `app/assets/sounds` are made by `tool/make_sounds.dart`. To change
them, edit it and run `dart run tool/make_sounds.dart` from `app`.

## Routines as files

[The routine format](docs/routine-format.md) explains the JSON that describes a
routine, for a person or an AI to write one. The app has the code that reads,
checks and writes it, in `app/lib/domain/routine_format.dart`, but no button
uses it yet.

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
