# Onboarding

Approved on 2026-12-23.

## Why

The first thing the app shows is a sign-in form that looks flat and says nothing
about what the app does. The permissions that alerts need are only in Settings,
where a new person does not look.

## What it does

The first time on a device, without a session, the app opens a presentation in
steps, with the progress, Back and Next, and El Patrón large, with another face
in each step:

1. **Welcome:** who El Patrón is.
2. **What it does:** you build routines, it alerts you on time, and it
   supervises that you do them.
3. **This device:**
   - Android: only the permissions that are missing, each with its reason and a
     button. They are read again when the person comes back from the system
     settings, and those given are marked. Also the steps for Xiaomi phones.
   - Linux: there is nothing to allow. It offers to start with the session.
   - Windows: there is no such step, as it has no alerts yet.
4. **Account:** the sign-in of today, redesigned with El Patrón in the same look.

- Nothing blocks. "Skip" goes to the account, and Next works without the
  permissions: Settings goes on listing them.
- It is shown once per device. After signing out, the app opens the new sign-in
  directly. Whoever already has a session does not see it.
- It works in both languages, the four styles, light and dark, with large text,
  and with animations turned off.

## Not in it

Alerts on Windows, new permissions, changes to how accounts work, choosing a
style, and a way to see the presentation again.

## Approaches

- **Chosen: the presentation before the account, with the permissions in it.**
  All the setup is in one go, and it reuses `AlertPermissions`, `Autostart` and
  `Boss`. It asks for permissions before there is an account.
- **Permissions after signing in.** They come closer to their use, but split the
  setup in two.
- **Only a new sign-in.** The least work, but it does not explain the app.

## Left to the builder

- That it was seen is one more key of `SettingsRepository`, which is not synced
  and needs no migration.
- It counts as seen on reaching the account, by Next or Skip. Closing the app
  before that shows it again.
- If that key cannot be read, the app shows the sign-in.
- The exact words and faces, in the voice that El Patrón already has.
