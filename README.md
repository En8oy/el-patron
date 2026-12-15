# El Patrón

An invasive routine reminder for Android, Windows and Linux. Find your pattern.

**Status:** early prototype. You can build routines from tasks, play one and
see its plan for today. It does not alert you yet, and there is nothing to
install yet: the only way to try it is to run it from source.

## Run it from source

Install [Flutter](https://docs.flutter.dev/install) 3.50.3 and what your
platform needs:

- **Linux:** `clang`, `cmake`, `ninja`, `pkg-config` and the GTK 3 development
  files. On Ubuntu:
  `sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev`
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

See [CONTRIBUTING.md](CONTRIBUTING.md) before committing.
