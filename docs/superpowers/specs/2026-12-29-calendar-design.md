# Google calendars in real time: design

Extends section 4.9 of [the approved design](2026-12-15-el-patron-design.md), [the sync](2026-12-21-account-and-sync-design.md) and [the alerts](2026-12-22-alerts-design.md). **[User]** marks what the user decided or accepted when it was proposed; **[Proposal]** marks our calls.

## 1. Why

The events of the person's calendar alert them the way El Patrón does, and a change in the calendar reaches the phone and the PC by itself, in real time. The person decides how each event appears: covering the screen or not. [User]

**It would be a failure if:** a meeting that moved alerted at its old hour because the app was not opened; the connection with Google ended and nobody noticed; what covers the screen were not what the person chose; or someone could read the calendar of another.

## 2. Scope

**Now:**

1. Connect one or several Google accounts, and turn each of their calendars on or off. [User]
2. See their events in Today, and be alerted of them on Linux and Android. [User]
3. A mode for each calendar, with exceptions for an event. [User]
4. Changes arrive by themselves: on the PC while the app runs, also hidden, and on the phone also with the app closed. [User]

**Later:** Outlook, on this same base [User]; publishing routines in a calendar [User]; alerts on Windows, where events are only seen, because the app has no alerts there yet; taking an alert away from one device when it is answered on the other.

**Not at all:** creating, changing or answering events. The access asked for only reads.

## 3. What the person sees

### 3.1 Connecting

Settings gains **Calendars**, which opens a page of its own:

    Calendars
    person@gmail.com                          [ Disconnect ]
      Personal     Normal notification               [on ]  >
      Work         Covers the screen, 10 min before  [on ]  >
      Birthdays    Only seen                         [off]  >
    [ Connect a Google account ]

- **Connect** opens the browser, like signing in, and comes back to the app. It needs internet, and can be cancelled while it waits. The account of the calendar can be another than the one of El Patrón, and people who sign in with email can connect one too.
- Until Google verifies the app, Google shows a warning. The page says so before opening the browser.
- If the person does not give the access to the calendar on Google's page, nothing is connected and the app says why.
- **Each calendar has its switch, and several can be on at once.** [User: turning on the active ones; Proposal: more than one] One that is off is not seen in Today and does not alert, on any device, and keeps its mode and exceptions for when it is turned on again. So on holidays the person turns off only Work.
- Turning one off works at once, also without internet. Turning it on needs internet to bring its events, and says so while it waits.
- After connecting, the main calendar is on and the others are off. [Proposal]
- It is connected once, and appears on every device of the person. [User]
- **Disconnect** asks first. It removes the calendars and events from every device and from the server. What was chosen for each calendar stays, for when the same account is connected again. [Proposal]

### 3.2 The mode of a calendar

Touching a calendar opens it:

- Its switch, and its mode: **Only seen**, **Normal notification** or **Covers the screen**. A new calendar begins with **Normal notification**. [User]
- **Also before:** no, 5, 10, 15, 30 or 60 minutes. No at first. Only for the two modes that alert.
- Below, while it is on, its events of the next 30 days, by day. Touching one opens the event, so that an exception can be made before its day.

### 3.3 An event

It shows the name, the time, the place, the calendar, and **How it alerts**: as its calendar, only seen, normal notification, or covers the screen. In an event that repeats, the change is for **this date** or for **the whole series**. [User]

What counts is, in order: the choice for the date, the one for the series, the one of the calendar. An event only takes the mode; **Also before** is always that of its calendar. [Proposal]

When the series changes in Google [Proposal]:

- Moving one date, or changing the name or place, keeps every choice.
- Moving the whole series to another hour keeps the choice for the series. Those for single dates are lost, because Google gives the dates new ids. [Known limit]
- "This and following events" makes another series in Google. The choice for the series has to pass to the new one. The ids of Google seem to allow recognizing where it comes from; the builder checks it with a real calendar before fixing the ids of the choices. If they do not, it is a known limit, and the page of the calendar shows the mode that is left.

### 3.4 Today

Events are in the plan of the day by their time, with an icon of a calendar and their hours, and also when no routine plays:

    TODAY
    9:00   Gym                 1 h
    10:30  ▦ Weekly meeting    10:30–11:00, Room 2
    16:00  English             30 min
    ─────
    All day: ▦ Ana's birthday

- They are never inside a block, even if they fall in its hours.
- One that began yesterday and goes on is seen today. Those of all day are in a list of their own.
- The next event counts for the title of Today, like the next task.

### 3.5 The alerts

- At the start of the event and, if chosen, minutes before. [User] The one before is always a normal notification, as in tasks.
- They look and sound like those of the tasks, with the place under the name and a line of El Patrón. The buttons are the same three; **YES, PATRÓN** only closes it.
- Everything else is as in tasks: 5 more minutes at most twice, 10 minutes without an answer, one after another, only a notification during a supervision, and the switch of Settings.
- After the end of the event it no longer alerts, neither late nor from a snooze. One without duration follows only the limit of 30 minutes.
- **Routines and calendars are separate things.** [User] Events alert with or without a routine, and pausing, ending or deleting a routine does not touch them. What silences them is the switch of their calendar, or that of the alerts of the device.
- **Those of all day never alert:** they have no hour. They are only seen in Today. [Proposal]
- An event cancelled, or that the person declined, disappears with its alerts. [User] One that moves alerts at its new time, even if the old one was answered. A new name does not alert again. An alert already on the screen stays until it is answered.
- An invitation not answered yet alerts like the others. The marks of place of work of Google are not brought. [Proposal]
- The same meeting in two calendars that are on alerts twice. [Known limit]

### 3.6 When something fails

- **Google no longer gives access**, because the person removed it or it expired: the events stay as they were, Today and Calendars say **Connect person@gmail.com again**, and each device that alerts shows one normal notification.
- **A calendar could not be read for 2 hours:** Calendars says since when it has no news.
- **The phone did not get a change:** it has it when the next one arrives or when the app is opened. Settings, in Alerts, already lists what Xiaomi needs; it adds that without autostart changes do not arrive with the app closed.

## 4. How it works

    Google Calendar ──"something changed"──► webhook (Edge Function)
                                                │ reads the calendar again
                                                ▼
                    tables of the person, and the counter of the account moves
                         │ Realtime                        │ FCM
                         ▼                                 ▼
                    PC: syncs and plans         phone: wakes up, syncs and plans

### 4.1 Connecting without giving the access to the device

1. The app, with its session, asks the server for a page of Google. The server keeps a state of a single use for that person, with the PKCE verifier, the address of return and 10 minutes of life.
2. Google returns to a function of the server, which passes the code to the app through the ways that signing in already uses: the link on Android, `localhost` on PC. It only returns to those addresses.
3. The app checks the state and gives the code back with its session. The server checks that the state is of that person, exchanges the code and keeps the access.

The third step matters: without it, someone could send their own link to another person and receive that person's calendar in their account.

It asks Google only for `calendar.events.readonly`, `calendar.calendarlist.readonly` and the email address, with offline access. It is another client of the same Google Cloud project.

### 4.2 What is stored

| What | Who writes | Synced |
|---|---|---|
| Connected accounts: address and state | Server | Yes |
| Calendars: name, and since when there is no news | Server | Yes |
| Events: name, place, start, end, all day or not, and series | Server | Yes |
| Choice of each calendar: on or off, mode and minutes before | Person | Yes |
| Choice of an event or series | Person | Yes |
| Access to Google, webhook channels, states of connecting | Server | **Never** |
| Address of each phone for FCM | Server, from the phone | **Never** |

- What only the server writes is refused in `push_changes`. The rest follows the rules of the sync that exist.
- Descriptions, guests and links are not stored. [User] An event whose details Google does not show is called **Busy**.
- Ids of server rows and choices are made from the person's Google account, the calendar and the event, so two devices that choose at once touch the same row, and connecting again finds the old choices. As a deletion is final in the sync, going back to "as its calendar" stores an empty choice; choices are never deleted.
- An event that repeats is one row for each date. Its time is an instant, unlike that of tasks, which follow the clock: with the phone in another zone, a meeting still alerts at the real moment. Those of all day are dates. The alarms of Android, which today keep the local time, need both kinds.
- The access to Google is encrypted by the functions with a key that is only in their secrets, in a schema that the API does not expose. A copy of the database is not enough to use it.
- Row Level Security on every new table: each person reads only their own rows.
- An app that updates downloads everything again, as in the last change of the data, because an older one skips tables it does not know.

### 4.3 Reading a calendar

- The server keeps the events from 2 days ago to 30 days ahead of the calendars that are on.
- **For each change it reads that whole window again and compares it with what it has.** [Proposal] It writes only what is different, in one transaction, and what is missing is deleted. Google's incremental reading would ask for less, but it needs a mark that expires and does not move with the window; this repairs itself.
- Only one reading at a time for each calendar. If a notice arrives meanwhile, it reads once more at the end, so an old answer never replaces a new one. A reading that fails halfway deletes nothing.
- The webhook checks the channel and its secret, answers at once and reads afterwards. A notice that it does not know is ignored.
- Turning a calendar on reads it at once and opens its channel; turning it off closes the channel and removes its events.
- **A task every 5 minutes** renews the channels before they expire, reads again the calendars without a reading in the last 30 minutes, tries again what failed, waiting longer each time, and removes what expired. So a lost notice delays a change at most about 35 minutes. Google says that some are lost.
- Calendars that do not admit notices, such as some that the person only follows, live from that task alone.
- The list of calendars is read on connecting, on opening Calendars, and once a day.
- Events that ended more than 30 days ago are removed on the server and on each device.

### 4.4 The phone with the app closed

- The app gives its FCM address to the server on signing in and when it changes, and takes it back on signing out. An address belongs to a single person, the last one; one that FCM says is dead is removed.
- When the counter of an account moves, the server sends a message without data, joining those of a few seconds. **It works for any change, so tasks and routines changed on the PC also reach the phone with the app closed.** [Proposal: the choice of an event made on the PC needs it anyway]
- The phone that wakes syncs, plans the next 14 days as now, and sleeps. With the app open, the open app does it: two at once would fight for the session and the database.
- The message has high priority when it changes something that the person edited or an event that starts in the next 24 hours; normal otherwise. Android lowers the priority of an app that uses it often without showing anything.
- If it cannot sync, for example without internet, it tries again when there is.
- The notice that asks to open the app when 2 days of plan are left also counts the events, and moves each time the phone syncs.

### 4.5 The PC

The app already listens to the counter with Realtime and syncs. It only needs the new tables and that events enter the plan. With the app closed for good there are no alerts, as today.

### 4.6 Leaving

- Disconnecting closes the channels and takes the access back from Google, unless another El Patrón account uses that same Google account. If Google does not answer, it is tried again for 7 days, and then the access is deleted here.
- Deleting the account of El Patrón does the same for all, also from an older app: what is left to take back goes to a list that the task of 4.3 empties, with nothing else about the person.
- As sign-in uses the same Google project, taking the access back can make Google ask for permission again the next time the person signs in. It does not close their session.
- Signing out removes the events from that device only.

## 5. Approaches

- **A. The server reads the calendars and the devices sync with it (chosen by the user).** Connected once, seen without internet, and Outlook fits later. In exchange, there is more work on the server and the events are stored in Supabase.
- **B. Each device talks to Google, and the server only passes the notice.** The events are not on the server, but each device is connected separately, keeps its own access, and the phone has to ask Google in the background.
- **Rejected: the calendar of Android.** The simplest, but it does not exist on the PC.

## 6. What only the user can do

The plan gives the exact steps.

1. In Google Cloud: enable the Calendar API, create the second client, and pass the project from **Testing** to **In production**, without verifying it yet. In Testing, Google ends the connection every 7 days. Unverified, it shows a warning and admits 100 people in the whole life of the project. `docs/supabase-setup.md` says today to leave it in Testing, and changes.
2. In Firebase: create a project, which can be another than the one of Google Cloud, register the Android app and create the key of the server.
3. Give the secrets to Supabase, and allow applying the migrations and functions to the hosted project. **Nothing is applied there without permission.** The migrations go before the app that uses them, and an older app keeps working.

No secret enters the repository. Everything but the real notices of Google and FCM is built against the local Supabase with a false Google.

## 7. Order of the work

1. **A throwaway trial of FCM on the Xiaomi**, with the app closed, locked for hours, with and without autostart. If it does not wake up, we stop and decide again before building the phone part. It needs step 2 of section 6.
2. The server: connecting, reading, notices and the task.
3. The app: sync, Calendars, the event and Today.
4. The alerts of events, on Linux. It can be used from here.
5. The phone: planning the events, and then waking up.
6. Trying it on the real devices, and the README.

## 8. Testing

- **Server, with two people:** neither sees nor touches what is of the other, nor any secret; the state of one does not serve another, nor twice; a webhook with a wrong secret does nothing.
- **Reading, with a false Google:** new, moved, cancelled, declined, a series and one of its dates, all day, several pages, a notice during a reading, a failure halfway, access removed, a channel that expires, a lost notice.
- **Sync:** the rules of the choices on two devices, connecting again, an older app, and updating a database with data.
- **Alerts:** the order of the three choices, before and at the start, the end of the event, moved after being answered, with the routine paused, without a routine, a calendar turned off and on, midnight, a change of hour, and another time zone.
- **App:** the new screens in both languages, all styles, 200% text and 320 px.
- **By hand:** moving an event in Google and measuring how long it takes on CachyOS and on the Xiaomi, open, closed and locked. What was not tried is said.
- **CI** also runs the tests of the functions.

As a goal, not a promise, because Google and Android do not guarantee it: a change is on the PC in less than 15 seconds and on the phone in less than a minute.

## 9. Left to the builder

Names of tables, functions and files, how events and tasks share the code of the alerts, how the phone runs the sync in the background, how the server learns that the counter moved, the encryption, the limits of size, and the exact texts, in English and Mexican Spanish. The look follows the current components.
