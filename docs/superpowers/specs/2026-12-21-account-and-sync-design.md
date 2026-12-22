# Account and sync: design

Extends [the approved design](2026-12-15-el-patron-design.md), sections 5.2 to 5.4. **[User]** marks what the user decided; **[Proposal]** marks our calls.

## 1. Why

One account, and the same tasks and routines on the phone and the PC. [User] The author uses it first, then other people with their own accounts. [User]

**It would be a failure if:** a change made without internet were lost, other than by the rules of 4.2; the app stopped working offline; or a person could see the data of another.

## 2. Scope

**Now:**

1. Create an account and sign in with Google, or with email and password. [User]
2. Recover the password, sign out and delete the account.
3. Sync everything the app stores today: tasks, schedules, routines, entries and activations.

**Later, not in this design:** other providers, such as Facebook or Discord [User: "for now" Google and email]; occurrences, sessions and history, which do not exist yet and will use this same sync; FCM, which wakes Android when the app is closed, and comes with the alerts that need it; our own email service, needed before opening to the public; sharing between people.

Settings stay on each device, as approved.

## 3. Account

### 3.1 Signing in

The app needs an account. [User] Without one it opens here, in the language of the system:

    EL PATRÓN
    ┌──────────────────────────────┐
    │  Continue with Google        │
    └──────────────────────────────┘
      ── or ──
      Email     [                  ]
      Password  [                  ]
      [ Sign in ]
      Forgot your password?   Create an account

- **Google** opens the browser and comes back to the app, on the three systems. [Proposal: one flow for all] It can be cancelled from the app while it waits.
- **Creating an account** asks for an email and a password of at least 8 characters, then for the code sent to that email.
- **Forgetting the password** asks for the email, then the code and a new password.
- **Codes, not links:** the email can be read on any device. [Proposal] A code can be sent again after a minute.
- The app never says whether an email has an account.
- Google and email with the same verified address are the same account. Someone who began with Google adds a password with **Forgot your password?**. Creating an account with an address that already has one sends no code, so the code screen always adds: "No code? You may already have an account: sign in with Google or recover your password".
- The errors say what to do: wrong email or password, wrong or expired code, no internet, too many attempts.

Coming back from Google: Android uses the link `dev.elpatron.app://sign-in`. On PC the app listens on `localhost` while it waits, because a link of our own would need an installer. The exchange uses PKCE, so what the browser brings back is useless to another program. [Proposal]

### 3.2 Without internet, or without a session

- Only the first sign-in on a device needs internet. After it the app opens with its local data, online or not.
- When a session ends, for example after changing the password, the app keeps working and shows a notice, **Sign in again to sync**. It does not hide data. Changes wait on the device.
- Signing in again only accepts the account the data belongs to. For another one, the app says to sign out first. [Proposal]

### 3.3 Settings

A new part, at the top of Settings:

    Account
    person@example.com
    Synced 2 min ago                    [ Sync now ]
    [ Sign out ]        [ Delete account ]

The state is one of: synced and when, syncing, waiting for internet with the number of changes left, sign in again, update the app, or failed with a button to try again.

- **Sign out** first tries to send what is left. If it cannot, it warns how many changes would be lost. Then it deletes the synced data from the device; language and appearance stay. The other devices stay signed in.
- **Delete account** warns that it cannot be undone, asks to type the email, and needs internet. It deletes the account and its data on the server, and the data on this device. Another device keeps its copy until it signs out, and is asked to sign in again. Google access is removed from the Google account, as the app explains.

## 4. Sync

### 4.1 How it works

The app always reads and writes its local database, as today. [User]

    save ──► local tables + list of pending changes   (one transaction)
                          │ when there is internet
                          ▼
                Supabase: compares and stores ──► tells the other devices
                          │
             each device downloads what is new ◄──┘

- **Sending:** a few seconds after a change, on opening or returning to the app, when internet comes back, and with **Sync now**. After a failure it waits longer each time, up to 5 minutes.
- **Together:** the changes of one save travel in one request that is stored whole or not at all, so a routine never arrives half saved.
- **Repeating is safe:** sending the same change twice leaves the same result.
- **A change made while sending** stays pending: a row leaves the list only if it is still as it was sent.
- **Downloading:** each account has a counter on the server. Every stored change takes the next number, one request at a time, and a device asks for what came after the last number it has. It does not depend on clocks, and no change is skipped when two devices send at once.
- **Realtime** only tells that the counter moved; the device then downloads as usual. Losing a message loses nothing.
- Downloaded rows are written with their own update time and never enter the list of pending changes. Those of one download are applied in one transaction, so the screens never show half of it.

### 4.2 Conflicts

The last change wins, row by row. [Approved] In detail [Proposal]:

- The server compares the update times: the newer one stays; when equal, the one already there. The device that lost receives the row that won.
- Two changes to different rows are both kept. Two changes to the same task, such as its name and its goal, are one conflict: the last one wins whole.
- The place of a task in a routine and its own hours there count as one: changing its block or its hours is a change to both. Changing only the order is not.
- **A deletion is final.** What one device deleted stays deleted, even if another edited it later without internet. Otherwise a routine could come back without its tasks. This is the only case where a change made offline is dropped on purpose.
- If something is deleted elsewhere while its form is open, saving says so and offers to save it as a new one, so what was typed is not lost.
- A time in the future is stored as the time of the server, so a device with a wrong clock cannot win forever. The device corrects those times itself before sending, so that repeating a request does not make an old change look new.
- Known limit: a clock that is behind is not corrected. A device whose clock is slow, and that edits without internet, stamps its edits up to that skew too early (never before the row they change), so they can lose to an earlier edit of another device made within that skew.
- The active routine is the one played last, as today with the local history.
- Two devices can add entries with the same position; the id breaks the tie, as the app already does.

After a download the app repairs what a mix can break. Each mix ends in one way:

| Mix | Result |
|---|---|
| An entry of a deleted task or routine | It is deleted too |
| An entry whose block was deleted, or is no longer a block | It leaves the block |
| A block inside another block | It leaves the outer one |
| An entry that inherits from a task without a usual schedule | It stays without hours |

An entry that leaves a block takes from it the days and hours it borrowed, if the block still has them. An entry left without days or hours never alerts, so the app marks it in its routine, **Choose when**, and says so after the sync. It never invents hours.

Two rules for repairs: they depend only on the stored rows, ids included, so every device reaches the same result; and any edit a person made after the row's last change beats a repair, even if it arrives later. So a repair takes a time just after the row it fixes, not the current time.

### 4.3 The first sign-in on a device

- What is already on the device is sent to the account, and what the account has comes down. Nothing is deleted.
- Tasks created separately on two devices are different tasks even with the same name, so both appear. The app does not guess which to merge. [Proposal]

### 4.4 Versions of the app

Each request carries the version of the data that the app understands. The server can refuse the ones that are too old; the app then keeps working locally and shows **Update the app to sync**. A column that a request does not mention is left as it was.

## 5. Server

Everything is in the repository, under `supabase/`: migrations, configuration and tests. Nothing is created by hand in the dashboard except what section 7 lists.

- One table for each synced local table, with the same columns, plus the owner and the number of the change. The key is owner and id, so an id from another account never collides or reveals anything.
- The fields kept as JSON on the device stay as one JSON field. The server does not interpret them.
- Row Level Security on every table: each person reads only their own rows. Writing goes only through one function, which applies the rules of 4.2 and takes the owner from the session, never from the request.
- Deleting an account is another function, for the person signed in, and removes every row with it.
- References between rows are not enforced by the server: a deleted row keeps its place.

**What is public:** the address of the project and its publishable key go in the code, although the repository is public. They are made for that; RLS is what protects the data. The Google secret and any service key never enter the repository.

**What is on the device:** the session is stored in the private folder of the app, like the local database, without the system keyring. [Proposal: on Hyprland there may be none, and the data beside it is not encrypted either.]

## 6. Approaches

- **A. Our own sync over the current tables (chosen by the user).** It is what the design planned, reuses the update time and deletion mark of each row, and adds no other service. In exchange, the logic is ours and needs careful tests.
- **B. PowerSync.** Brings the queue and the download solved, but it is another service with its own account and configuration, and the local database would have to adapt to it.
- **C. Upload a full copy.** The simplest, but changes made on two devices without internet overwrite each other.

## 7. What only the user can do

1. Create the Google client, of type web, in Google Cloud.
2. In Supabase: turn on Google with that client, add the return addresses, and make the emails show the code.
3. Apply the migrations to the project, or allow writing from the Supabase MCP, which is read-only today.

The plan gives each step in detail. Everything else is built and tested against a Supabase that runs on the PC with Docker, so none of this blocks the start.

Until there is our own email service, Supabase sends very few emails an hour. It is enough to test, not to open to the public.

## 8. Testing

- **Server, with two people:** neither can read, change or delete anything of the other, nor write without the function.
- **Conflicts:** each rule of 4.2, equal times, a clock in the future, a repeated request.
- **Two devices against the local Supabase:** changes on both offline; the same row on both; deleting on one and editing on the other; each mix of 4.2; a repair against an earlier edit that arrives later; a change while sending; a request cut in half. Both end with the same data.
- **App:** the sign-in screens in both languages, expired sessions, another account, signing out with pending changes, and the migration of a database with data.
- **CI** runs the server tests too.
- **By hand:** Google on CachyOS, Windows and the Xiaomi, and the real emails.

## 9. Left to the builder

Names of tables, functions and files, how the pending changes are stored, the size of each request, state management, the port on PC, and the exact texts, in English and Mexican Spanish. The look follows the current components.
