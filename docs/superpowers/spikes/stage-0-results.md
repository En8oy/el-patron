# Stage 0 results

Every case is `pass`, `fail` or `not tested`. Cases are listed in the
[plan](../plans/2026-12-15-stage-0-invasive-alert.md).

## Versions

| Tool | Version |
|---|---|
| Flutter | 3.50.3 (stable) |
| Dart | 3.14.3 |
| Android SDK | 36.0.0 |
| Hyprland | 0.57.2 |
| gtk-layer-shell | 0.10.1 |
| Rust | 1.100.1 |
| flutter_rust_bridge | 2.13.0 |

## Results

### Hyprland (two 1920x1080 monitors)

| Case | Result |
|---|---|
| Normal use | pass: a screenshot shows both monitors fully covered, including the bar |
| Full-screen video | pass (user) |
| Switching workspace | pass (user) |
| `kill` on an alert process | pass: back after 2.1 s |
| Unplugging a monitor | not tested |
| Locking and unlocking | the alert does not cover the Caelestia lock screen, as expected; its return after unlocking is not confirmed |
| Notification on the lock screen | not tested: sent and removed correctly, but not yet seen while locked |
| YES, PATRÓN on one monitor | pass (user) |

### Android (Xiaomi 15T, Android 16, HyperOS 3)

| Case | Result |
|---|---|
| Locked, screen already on | pass: the phone log shows the alert over the lock screen |
| Locked, screen off, 1 min | pass with the screen off for 8 s: the alert turned it on; a full minute is not tested |
| Locked, 8 hours | not tested |
| In use, over our own app | pass |
| In use, with full-screen video | pass over YouTube; the log does not show whether the video was full screen |
| App removed from recents | not tested: removed once, but with no alert pending |
| Reboot before the time, then unlock | not tested |
| Do Not Disturb | not tested |
| Overlay permission denied | not tested |

The alert rings and vibrates (user). HyperOS kills the app's process when it is swiped away
from recents (`SwipeUpClean`), and autostart was still off during these tests.

### Rust on PC

| Case | Result |
|---|---|
| Foreground app on Hyprland | pass: the panel and `hyprctl` both report `google-chrome` |
| Foreground app on Windows | not tested on a PC: it compiles and its unit test passes on GitHub Actions |
| Android builds without Rust | pass |

### Windows

GitHub Actions builds it. No case has been tested on a PC yet.
