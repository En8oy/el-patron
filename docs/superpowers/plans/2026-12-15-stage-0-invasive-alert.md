# Stage 0: Invasive Alert Risk Test Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove on real devices that the alert covers the screen on Hyprland, Ubuntu, Windows and Android, and that Rust connects to Flutter on PC.

**Architecture:** A throwaway Flutter app in `spike/alert`. On PC, the main process launches its own executable once per monitor with `--alert`; each process reports the action through its exit code, and a supervisor relaunches it if it closes any other way. On Android, an exact alarm opens an activity over the lock screen. On GNOME, an extension draws the alert.

**Tech Stack:** Flutter stable, Kotlin, C++ (Flutter runners), gtk-layer-shell, GJS, Rust with `flutter_rust_bridge` 2.x, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-15-el-patron-design.md` (sections 4.2, 5, 7 and 9)

## Global Constraints

- Throwaway code: everything lives in `spike/`. Nothing is copied into stage 1 without a new decision.
- Everything is in English: code, app text, documentation and commits. Commits follow `CONTRIBUTING.md`.
- Visible name: `El Patrón`. Android identifier: `dev.elpatron.spike`, different from the final one.
- Main button: `YES, PATRÓN`. Test message: `El Patrón doesn't ask twice.`
- No real people, cartels, weapons or explicit threats in the text.
- Usage tracking returns only the app identifier and name. **Never** window titles.
- The alert reappears within 10 seconds if closed any other way.
- **Safety net for this test:** every alert closes itself after 60 seconds, so nobody gets trapped.
- Steps marked **[Person]** need the user: `sudo`, touching the phone or using another machine.
- Pushing to the public repository needs the user's confirmation.

## Review Focus

1. Full-screen video or game when the alert fires: it must be covered (Tasks 2, 3 and 5).
2. Messages with quotes, accents, emoji or a leading `--`: shown intact (Task 1).
3. Phone rebooted before the alert time: the alarm is still scheduled (Task 3).
4. Monitor unplugged while the alert is open: it stays on the other, without endless relaunches (Tasks 1 and 2).
5. Android permission denied: the app says which one is missing; it does not fail silently (Task 3).

## Files

| File | Responsibility |
|---|---|
| `spike/alert/lib/alert_args.dart` | Arguments and exit codes |
| `spike/alert/lib/alert_supervisor.dart` | Launch, relaunch and close alerts |
| `spike/alert/lib/alert_screen.dart` | Alert screen |
| `spike/alert/lib/platform_api.dart` | Channel to native code |
| `spike/alert/lib/main.dart` | Chooses alert mode or control mode |
| `spike/alert/linux/runner/my_application.cc`, `spike/alert/windows/runner/*` | Alert window per monitor |
| `spike/alert/android/app/src/main/kotlin/dev/elpatron/spike/*` | Alarm, reboot and activity |
| `spike/alert/rust/` | Foreground app |
| `spike/gnome/el-patron@elpatron.dev/` | GNOME extension |
| `.github/workflows/spike.yml` | Builds on Windows and Ubuntu |
| `docs/superpowers/spikes/stage-0-results.md` | Versions, results and decision |

---

### Task 1: Tools, base app and supervisor

**Files:**
- Create: `spike/alert/` with `flutter create`, `lib/alert_args.dart`, `lib/alert_supervisor.dart`, `lib/alert_screen.dart`, `lib/platform_api.dart`, `docs/superpowers/spikes/stage-0-results.md`
- Modify: `spike/alert/lib/main.dart`
- Test: `spike/alert/test/alert_args_test.dart`, `alert_supervisor_test.dart`, `alert_screen_test.dart`

**Interfaces:**
- Produces:
  - `enum AlertAction { start(10), skip(11), timeout(12); final int code; static AlertAction? fromCode(int code); }`
  - `class AlertArgs { final int monitor; final String message; List<String> toArgs(); static AlertArgs? parse(List<String> args); }`. Format: `['--alert', '--monitor=0', '--message-b64=<base64url of UTF-8>']`. `parse` returns `null` without `--alert`.
  - `typedef Launch = Future<AlertProcess> Function(AlertArgs args);` and `abstract class AlertProcess { Future<int> get exitCode; void kill(); }`
  - `class AlertSupervisor { AlertSupervisor(Launch launch, {Duration relaunchDelay = const Duration(seconds: 2), int maxRelaunches = 5}); Future<AlertAction?> show(String message, {required int monitorCount}); }`
  - `class PlatformApi { Future<int> monitorCount(); Future<void> schedule(Duration delay, String message); Future<List<String>> missingPermissions(); Future<void> openPermission(String name); Future<String> launchMessage(); }` over `MethodChannel('elpatron/platform')`

- [ ] **Step 1: Install Flutter and create the app**

```bash
git clone -b stable https://github.com/flutter/flutter.git ~/.local/share/flutter
export PATH="$HOME/.local/share/flutter/bin:$PATH"
flutter create --platforms=android,linux,windows --org dev.elpatron --project-name alert spike/alert
flutter doctor
```

Set `applicationId` and `namespace` to `dev.elpatron.spike`. Expected: `flutter doctor` reports no Android or Linux errors. Record versions in `stage-0-results.md`. Do not edit shell configuration files without asking.

- [ ] **Step 2: Write the failing tests**

```dart
// alert_args_test.dart
for (final m in ['Get up 💪', 'say "now"', '--alert', 'señor', '']) {
  test('keeps "$m"', () {
    final a = AlertArgs.parse(AlertArgs(monitor: 1, message: m).toArgs())!;
    expect((a.monitor, a.message), (1, m));
  });
}
test('control mode without --alert', () => expect(AlertArgs.parse([]), isNull));
test('unknown code', () => expect(AlertAction.fromCode(0), isNull));

// alert_supervisor_test.dart, with a fake AlertProcess and relaunchDelay: Duration.zero
// 'launches one alert per monitor': monitorCount 2 → monitors [0, 1]
// 'one action closes the others': monitor 0 exits with 10 → returns start and kills 1
// 'relaunches when closed any other way': exits with 0, then 11 → 2 launches, returns skip
// 'stops relaunching a monitor after 5 attempts': monitor 1 always exits with 1 →
//     6 launches of 1; 0 stays alive and its action is returned
// 'returns null when no monitor can show it'

// alert_screen_test.dart
// 'shows the message and YES, PATRÓN'; 'YES, PATRÓN → start'; 'Skip this task → skip';
// 'after 60 seconds → timeout' (tester.pump(const Duration(seconds: 60)))
```

Each comment line is a test with that name and assertion.

- [ ] **Step 3: Check that they fail**

Run: `cd spike/alert && flutter test`
Expected: FAIL, classes not defined.

- [ ] **Step 4: Implement the interfaces and `AlertScreen({required String message, required void Function(AlertAction) onAction})`**

In `main.dart`: with `AlertArgs`, show `AlertScreen`, and the action calls `exit(action.code)`. Without them, show a panel with a message field, seconds to wait (10 by default), a `Test` button and the last action received. Real launches use `Process.start(Platform.resolvedExecutable, args.toArgs())`.

- [ ] **Step 5: Check that they pass**

Run: `flutter test && flutter analyze`
Expected: PASS, no issues.

- [ ] **Step 6: Commit** as `feat(spike): add the base app and alert supervisor`

---

### Task 2: Hyprland

**Files:**
- Modify: `spike/alert/linux/CMakeLists.txt`, `spike/alert/linux/runner/CMakeLists.txt`, `spike/alert/linux/runner/my_application.cc`

**Interfaces:**
- Consumes: the arguments from `AlertArgs.toArgs()` and the `elpatron/platform` channel
- Produces: `monitorCount` on Linux; an alert window when `--alert` is received

- [ ] **Step 1: Link `gtk-layer-shell-0` with `pkg_check_modules`**

- [ ] **Step 2: Configure the alert window in `my_application.cc`**

Before showing or realizing the window, with `--alert` and `gtk_layer_is_supported()`: layer `GTK_LAYER_SHELL_LAYER_OVERLAY`, anchored to all four edges, exclusive zone `-1`, namespace `el-patron`, on the given monitor. Keyboard `EXCLUSIVE` on monitor 0 and `ON_DEMAND` on the others, so they do not compete. Without support, `gtk_window_fullscreen_on_monitor`. If the monitor does not exist, exit with code `1`. `monitorCount` returns `gdk_display_get_n_monitors`.

- [ ] **Step 3: Build**

Run: `flutter build linux --debug`
Expected: `✓ Built build/linux/x64/debug/bundle/alert`

- [ ] **Step 4: Check the layers**

Launch the alert from the panel. Run: `hyprctl layers | grep el-patron`
Expected: two layers, one on DP-1 and one on HDMI-A-1.

- [ ] **Step 5 [Person]: Test and record the result**

| Case | Passes if |
|---|---|
| Normal use | Covers both monitors, including the bar |
| Full-screen video | Covers it |
| Switching workspace | Stays on top |
| `kill` on an alert process | Reappears within 10 s |
| Unplugging a monitor | Stays on the other; relaunches stop |
| Locking and unlocking | The alert does not cover the lock screen; it is there on return |
| YES, PATRÓN on one monitor | Removed from both |

- [ ] **Step 6: Commit** as `feat(linux): cover the screen on Hyprland with layer-shell`

---

### Task 3: Android (Xiaomi 15T Pro)

**Files:**
- Create: `AlertScheduler.kt`, `AlarmReceiver.kt`, `BootReceiver.kt`, `AlertActivity.kt` in package `dev.elpatron.spike`
- Modify: `MainActivity.kt`, `AndroidManifest.xml`, `spike/alert/lib/main.dart`

**Interfaces:**
- Consumes: `PlatformApi`, `AlertScreen`
- Produces: `object AlertScheduler { fun schedule(context: Context, atMillis: Long, message: String); fun restore(context: Context); fun clear(context: Context) }`. Stores a single alarm in `SharedPreferences`.

- [ ] **Step 1: Declare permissions and components**

Permissions: `USE_EXACT_ALARM`, `USE_FULL_SCREEN_INTENT`, `POST_NOTIFICATIONS`, `SYSTEM_ALERT_WINDOW`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`. `AlertActivity` extends `FlutterActivity` and uses the `/alert` route, `showWhenLocked`, `turnScreenOn`, `excludeFromRecents` and `launchMode="singleInstance"`.

- [ ] **Step 2: Implement the alarm**

- `schedule` uses `AlarmManager.setAlarmClock`.
- `AlarmReceiver` posts a `CATEGORY_ALARM` notification with a full-screen intent. If `Settings.canDrawOverlays` is true it also opens `AlertActivity` directly, to cover a phone in use.
- `BootReceiver` calls `restore`. If the time has passed, it schedules the alert 5 seconds later.
- `AlertActivity` plays the system alarm tone with `USAGE_ALARM` and vibrates until an action arrives. It then calls `clear`, removes the notification and finishes. Back does not close it.
- `launchMessage` delivers the message to Flutter.

- [ ] **Step 3: Show missing permissions**

`missingPermissions` returns whichever are missing among `notifications`, `full_screen`, `overlay` and `battery`. The panel lists them with a button that calls `openPermission`. Below is a fixed HyperOS guide, because the app cannot query those settings: autostart, unrestricted battery, show on lock screen, and open windows from the background.

- [ ] **Step 4 [Person]: Enable USB debugging and connect the phone**

Run: `~/Android/Sdk/platform-tools/adb devices`
Expected: one device in state `device`.

- [ ] **Step 5: Install and record versions**

```bash
flutter build apk --release
~/Android/Sdk/platform-tools/adb install -r build/app/outputs/flutter-apk/app-release.apk
~/Android/Sdk/platform-tools/adb shell getprop ro.build.version.release
```

Expected: `Success` and the Android version. Flutter's debug signing is enough for this test.

- [ ] **Step 6 [Person]: Test and record the result**

| Case | Passes if |
|---|---|
| Locked, 1 min | Turns the screen on, sounds and covers the lock screen |
| Locked, 8 hours | Same, at most 1 min late |
| In use, with full-screen video | Appears on top |
| App removed from recents | The alert fires |
| Reboot before the time, then unlock | The alert fires |
| Do Not Disturb | Record whether it sounds |
| Overlay permission denied | The panel says so; at least the notification arrives |

If it does not appear while in use even with overlay granted, try a `TYPE_APPLICATION_OVERLAY` view and repeat only that case.

- [ ] **Step 7: Commit** as `feat(android): show the alert over the lock screen`

---

### Task 4: Rust on PC

**Files:**
- Create: `spike/alert/rust/src/api/usage.rs`, `spike/alert/rust/src/hyprland.rs`, `spike/alert/rust/src/windows.rs`
- Modify: `spike/alert/lib/main.dart`, `spike/alert/rust_builder/pubspec.yaml`

**Interfaces:**
- Produces: `pub struct ForegroundApp { pub id: String, pub name: String }`, `pub fn foreground_app() -> Option<ForegroundApp>`; internal: `fn parse_active_window(json: &str) -> Option<ForegroundApp>`

- [ ] **Step 1 [Person]: Install Rust**

Run: `sudo pacman -S --needed rustup && rustup default stable`
Expected: `cargo --version` answers.

- [ ] **Step 2: Integrate the bridge**

```bash
cargo install flutter_rust_bridge_codegen
cd spike/alert && flutter_rust_bridge_codegen integrate
```

Use the same version in Dart and Rust, and record it. Remove `android` from the platforms in `rust_builder/pubspec.yaml`, and call `RustLib.init()` only on Windows and Linux.

- [ ] **Step 3: Write the failing test in `hyprland.rs`**

```rust
#[test]
fn reads_the_app_without_the_title() {
    let a = parse_active_window(r#"{"class":"firefox","title":"My bank"}"#).unwrap();
    assert_eq!((a.id.as_str(), a.name.as_str()), ("firefox", "firefox"));
}
#[test]
fn empty_desktop_or_invalid_reply() {
    assert!(parse_active_window("{}").is_none());
    assert!(parse_active_window("error").is_none());
}
```

- [ ] **Step 4: Check that it fails**

Run: `cd rust && cargo test`
Expected: FAIL, `parse_active_window` not defined.

- [ ] **Step 5 [Person, optional]: Implement**

The user may write `parse_active_window` as Rust practice; offer it first. Hyprland: send `j/activewindow` to the socket `$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock`, with `serde_json`, reading only `class`. Windows, with the `windows` crate: `GetForegroundWindow`, `GetWindowThreadProcessId` and `QueryFullProcessImageNameW`; `id` is the executable name and `name` the same without `.exe`. In any other environment or on error, `None`.

- [ ] **Step 6: Show the foreground app in the panel, every 2 seconds**

- [ ] **Step 7: Check**

Run: `cargo test && cd .. && flutter test && flutter build linux --debug && flutter build apk --release`
Expected: everything passes, and Android builds without Rust. The panel shows the right app when switching windows.

- [ ] **Step 8: Commit** as `feat(rust): report the foreground app on PC`

---

### Task 5: Windows and automatic builds

**Files:**
- Create: `.github/workflows/spike.yml`
- Modify: `spike/alert/windows/runner/main.cpp`, `win32_window.cpp`, `win32_window.h`, `flutter_window.cpp`

**Interfaces:**
- Consumes: `AlertArgs.toArgs()`, `elpatron/platform`, `foreground_app()`
- Produces: `alert-windows` and `alert-ubuntu` artifacts

- [ ] **Step 1: Configure the alert window on Windows**

With `--alert`: style `WS_POPUP`, extended `WS_EX_TOPMOST | WS_EX_TOOLWINDOW`, using the monitor's full rectangle from `EnumDisplayMonitors`. If the monitor does not exist, exit with `1`. Ignore `WM_CLOSE`. Reapply `HWND_TOPMOST` every second. `monitorCount` returns `GetSystemMetrics(SM_CMONITORS)`.

- [ ] **Step 2: Create the build workflow**

Runs on `push` and `workflow_dispatch`, with `contents: read`. Jobs on `windows-latest` and `ubuntu-24.04`, with the Flutter version recorded in Task 1. On Ubuntu install `libgtk-3-dev libgtk-layer-shell-dev ninja-build clang cmake pkg-config`. Each job runs `flutter test`, `cargo test` and `flutter build <os> --release`, and uploads the whole bundle. The Ubuntu job also runs `sh .githooks/commit-msg.test.sh`.

- [ ] **Step 3 [Person]: Confirm the push**

With explicit confirmation: `git push -u origin main stage-0`. The remote is `https://github.com/En8oy/el-patron.git`.

- [ ] **Step 4: Check the build**

Run: `gh run watch --exit-status`
Expected: both jobs succeed.

- [ ] **Step 5 [Person]: Test `alert-windows` and record the result**

| Case | Passes if |
|---|---|
| Normal use | Covers every monitor and the taskbar |
| Full-screen browser video | Covers it |
| Exclusive full-screen game | Record it; not required |
| Alt+F4 | Does not close it |
| Ending an alert process | Reappears within 10 s |
| Foreground app | The panel shows the right one |

- [ ] **Step 6: Commit** as `feat(windows): cover every monitor with a topmost window`, and push any fixes

---

### Task 6: Ubuntu with GNOME

**Files:**
- Create: `spike/gnome/el-patron@elpatron.dev/metadata.json`, `spike/gnome/el-patron@elpatron.dev/extension.js`

**Interfaces:**
- Produces: D-Bus service `dev.elpatron.Shell`, path `/dev/elpatron/Shell`, interface `dev.elpatron.Shell`: `ShowAlert(s message)`, `HideAlert()`, `ForegroundApp() → (s id, s name)`, signal `AlertAction(i code)` with the codes of `AlertAction`

- [ ] **Step 1 [Person]: Record the versions**

Run: `lsb_release -ds; gnome-shell --version; echo $XDG_SESSION_TYPE`

- [ ] **Step 2: Write the extension with ES modules**

`shell-version` contains the recorded version. `ShowAlert` creates an opaque background per monitor in `Main.layoutManager.addTopChrome`, with message and buttons on the primary one, and takes the keyboard with `Main.pushModal`. `ForegroundApp` uses `Shell.WindowTracker`, without titles. `HideAlert`, an action, the 60 seconds and `disable()` all remove everything and call `popModal`.

- [ ] **Step 3 [Person]: Install and launch**

```bash
gnome-extensions pack spike/gnome/el-patron@elpatron.dev
gnome-extensions install --force el-patron@elpatron.dev.shell-extension.zip
# log out and back in
gnome-extensions enable el-patron@elpatron.dev
gdbus call --session --dest dev.elpatron.Shell --object-path /dev/elpatron/Shell \
  --method dev.elpatron.Shell.ShowAlert "El Patrón doesn't ask twice."
```

- [ ] **Step 4 [Person]: Test and record the result**

| Case | Passes if |
|---|---|
| Extension, normal use | Covers every monitor and the top bar |
| Extension, full-screen video | Covers it |
| Super key and Alt+Tab | Do not allow leaving |
| After 60 seconds | The desktop is usable |
| `alert-ubuntu` without the extension | Record how easy it is to avoid |

- [ ] **Step 5: Commit** as `feat(gnome): draw the alert from a shell extension`

---

### Task 7: Decision

**Files:**
- Modify: `docs/superpowers/spikes/stage-0-results.md`, and the design if anything failed

- [ ] **Step 1: Complete the results**

Per system: versions, each case as `pass`, `fail` or `not tested`, and what was learned. An untested case is never recorded as a pass.

- [ ] **Step 2: Decide with the user**

A system is approved if every case passes, except those that say "record". If any fails, propose design changes before planning stage 1.

- [ ] **Step 3: Commit** as `docs: record the stage 0 results`
