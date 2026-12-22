# Alerts: what was proved on the devices

Tried on 2026-12-22 by the person who uses the app, with the builds of the branch `alerts`. The design is in [2026-12-22-alerts-design.md](../specs/2026-12-22-alerts-design.md).

## Linux

CachyOS, Hyprland, two monitors of 1920x1080.

| What | Result |
|---|---|
| A task that is due, with the app in the background | Covers both monitors; answering on one closes both |
| Early warning | Sent at its time, says the record of the app |
| Without an answer | Closes at 10 minutes, on the second |
| Sound | Heard, but too low with the two knocks of a supervision; the alarm of its own is heard well |
| A choice made on the phone | Reached the PC and applied to the next alert |

Without `gst-plugins-good` there is no sound. The trial in Settings says so.

## Android

Xiaomi, Android 16, HyperOS. Permissions given: notifications, showing over other apps, battery without limits, autostart.

| What | Result |
|---|---|
| Trial, with the phone locked | Covers the screen and sounds |
| A task that is due | Covers the screen; the next alarm is set |
| Trial, swiped away from the recent apps, and locked | Covers the screen and sounds |
| Restart, without opening the app | The alarms come back, and a late alert appears |

After a restart, nothing sounds until the first unlock. On this phone the alarms then took about 90 seconds to come back, because the system queues the notice of its start.

## Not proved yet

- Phone: Do Not Disturb, **In 5 minutes**, **YES, PATRÓN** on a supervised task with the phone locked, 10 minutes without an answer, leaving an alert with Home, 8 hours locked.
- PC: starting with the session, **In 5 minutes**, monitors that are unplugged or sleep during an alert, closing the window during a supervision, the notification service stopping and starting.
- Android 12: the permission for exact alarms.
