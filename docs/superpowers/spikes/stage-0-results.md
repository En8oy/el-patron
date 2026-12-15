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

## Results

### Hyprland (two 1920x1080 monitors)

| Case | Result |
|---|---|
| Normal use | pass: a screenshot shows both monitors fully covered, including the bar |
| Full-screen video | not tested |
| Switching workspace | not tested |
| `kill` on an alert process | not tested |
| Unplugging a monitor | not tested |
| Locking and unlocking | not tested |
| YES, PATRÓN on one monitor | not tested |

### Android (Xiaomi 15T Pro)

The release `.apk` builds. No case has been tested on the phone yet.
