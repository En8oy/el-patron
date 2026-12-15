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

The release `.apk` builds. No case has been tested on the phone yet.
