# Calendar Server Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The server connects Google accounts, keeps the events of the calendars that are on up to date, and hands them to the devices through the sync that exists.

**Architecture:** Five synced tables join `push_changes`/`pull_changes`; only the two of choices can be pushed. One Edge Function, `calendar`, has every route and reaches the database only through SQL functions granted to `service_role`. "Read this calendar" is always the same thing: its `due_at` is moved to now, and whoever runs claims what is due.

**Tech Stack:** Postgres 17 (plpgsql, pgTAP, pg_cron, pg_net, Vault), Supabase Edge Functions (Deno 2, TypeScript), Google Calendar API v3.

**Spec:** `docs/superpowers/specs/2026-12-29-calendar-design.md`, sections 3.1, 3.2, 3.6 and 4.1 to 4.6. This is stage 1 of its section 7; the app, the alerts and FCM have plans of their own.

## Global Constraints

- Nothing is applied to the hosted project. Everything runs on the local Supabase, `npx supabase@3.7.0`.
- No secret in the repository, in a log, or in an answer to the app.
- Google scopes, exactly: `openid email https://www.googleapis.com/auth/calendar.events.readonly https://www.googleapis.com/auth/calendar.calendarlist.readonly`.
- Window of events: from 2 days ago to 30 days ahead. Events that ended more than 30 days ago are removed.
- A state of connecting is used once and lives 10 minutes.
- Task every 5 minutes; a calendar is read again after 30 minutes without a reading; no news is said after 2 hours; revoking is tried for 7 days.
- Descriptions, guests and links are never stored.
- An app of data version 4 or 5 keeps working.
- Existing migrations are never edited. Comments, texts and commits in English, in the plain style of the repository; Conventional Commits, scope `calendar`; commits end with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- Columns that are yes or no are `integer` 0 or 1, because the device compares raw values.

## Review Focus

- The person connects a second El Patrón account to the same Google account and disconnects one: the other keeps working (Task 4).
- The person unticks the calendar access on Google's page: nothing is stored and the answer says why (Task 4).
- A calendar with more than 2500 events in the window, or several pages: none is taken for deleted (Task 5).
- Two notices at once, and one during a reading: the last state of Google is what stays (Tasks 2 and 5).
- The person disconnects, or deletes their account, while a reading runs: nothing is written back (Tasks 2 and 5).

## Files

- `supabase/migrations/20261229000005_calendar_tables.sql`: synced tables, push and pull.
- `supabase/migrations/20261229000006_calendar_server.sql`: private tables, `service_role` functions, triggers, cron.
- `supabase/functions/calendar/index.ts`: routes only. `connect.ts`, `reading.ts`, `store.ts` (calls to SQL), `google.ts` (calls to Google), `secrets.ts` (encryption, ids), each with its `*_test.ts`; `fake_google.ts` for tests.
- `supabase/functions/deno.json`, `supabase/functions/.env.example`; `supabase/config.jsonc`; `.github/workflows/server.yml`; `CONTRIBUTING.md`.
- `supabase/tests/calendar_sync.test.sql`, `supabase/tests/calendar_server.test.sql`.

---

### Task 1: Synced tables

**Files:** Create the first migration and `supabase/tests/calendar_sync.test.sql`. Modify `supabase/tests/access.test.sql`, `pull.test.sql` and `delete_account.test.sql`.

**Interfaces — Produces:** in `public`, each with `user_id, id text, updated_at, deleted_at, revision` and primary key `(user_id, id)` as `tasks` has:

- `calendar_accounts(email text, state text)`; state is `connected` or `reconnect`.
- `calendars(account_id text, name text, is_primary integer, silent_since timestamptz null)`.
- `calendar_events(calendar_id text, series_id text null, name text null, place text null, all_day integer, starts_at timestamptz null, ends_at timestamptz null, first_day text null, last_day text null)`. With hours: the two instants. All day: the two days, `yyyy-mm-dd`, both included. A check enforces one or the other. A null name is Busy; a null `ends_at` with hours is an event without duration.
- `calendar_choices(is_on integer, mode text, warning_minutes integer null)`; id = the calendar's; mode is `onlySeen`, `notification` or `fullScreen`; minutes 5, 10, 15, 30 or 60.
- `event_choices(mode text null)`; id = the event's, or `<calendar id>:series:<series id>`.

- [ ] **Step 1: Failing pgTAP tests.** For persons A and B: A pushes a `calendar_choices` and an `event_choices` row and pulls both back; pushing `calendar_accounts`, `calendars` or `calendar_events` throws `22023`; B sees no row of A in any of the five tables; neither `anon` nor `authenticated` can insert, update or delete in them; `pull_changes(5, 0)` returns the ten tables, also when there is nothing new; more than 500 events come in pages without losing any; a wrong mode, state or minutes is refused; a push from version 4 with only `tasks` still works; deleting the account empties the five.
- [ ] **Step 2:** `npx supabase@3.7.0 start && npx supabase@3.7.0 test db`. Expected: the new tests fail.
- [ ] **Step 3: The migration.** RLS, grants and indexes like `20261221000001`. Replace `private.push_rows`, `push_changes` (keeping the limits of `20261222000003`) and `pull_changes`. The list of tables was written many times: put it in `private.pushed_tables()` and `private.pulled_tables()`, both `immutable returns text[]`, and use them everywhere.
- [ ] **Step 4:** `npx supabase@3.7.0 db reset`, `test db`, and `db lint --schema public,private --fail-on warning`. Expected: all pass, the earlier tests too.
- [ ] **Step 5: Commit** `feat(calendar): sync calendars, events and their choices`.

### Task 2: What only the server touches

**Files:** Create the second migration and `supabase/tests/calendar_server.test.sql`.

**Interfaces — Consumes:** the tables of Task 1. **Produces:** functions in `public`, `security definer`, `search_path = ''`, executable only by `service_role`:

- `calendar_begin(p_user uuid, p_state_hash text, p_verifier text, p_return_to text) returns void`
- `calendar_return_to(p_state_hash text) returns text`: null when unknown or expired; does not spend it.
- `calendar_take_login(p_user uuid, p_state_hash text) returns text`: the verifier, once; null for another person, expired or spent.
- `calendar_connected(p_user uuid, p_account_id text, p_google_id text, p_email text, p_access text) returns void`: `p_access` is already encrypted. State becomes `connected`.
- `calendar_store_list(p_user uuid, p_account_id text, p_calendars jsonb) returns void`: `[{id, google_id, name, is_primary}]`. Missing ones are deleted with their events. The primary gets a choice, on and `notification`, only if it has none.
- `calendar_accounts_to_list(p_limit int) returns table(user_id uuid, account_id text, access text)`: those listed more than a day ago.
- `calendar_access(p_user uuid, p_account_id text) returns text`
- `calendar_claim(p_limit int, p_user uuid default null) returns table(user_id uuid, calendar_id text, account_id text, google_id text, access text, claim uuid, channel_id text, resource_id text, channel_expires_at timestamptz)`: calendars that are on, due and unclaimed, of accounts `connected`, for 3 minutes, `for update skip locked`.
- `calendar_store_events(p_user uuid, p_calendar_id text, p_claim uuid, p_events jsonb) returns boolean`: false, writing nothing, when the claim is not the current one.
- `calendar_failed(p_user uuid, p_calendar_id text, p_claim uuid) returns void`: tries again after 1, 2, 4… up to 30 minutes, and sets `silent_since` to the last good reading once that is 2 hours ago.
- `calendar_access_lost(p_user uuid, p_account_id text) returns void`: state `reconnect`; events stay.
- `calendar_channel(p_user uuid, p_calendar_id text, p_channel_id text, p_token_hash text, p_resource_id text, p_expires_at timestamptz) returns void`
- `calendar_noticed(p_channel_id text, p_token_hash text, p_resource_id text) returns boolean`: makes the calendar due now; false for anything unknown.
- `calendar_disconnect(p_user uuid, p_account_id text) returns void`
- `calendar_to_undo(p_limit int) returns table(id uuid, access text, channels jsonb, revoke boolean)`, `calendar_undone(p_id uuid) returns void`

Private tables: `calendar_logins`, `calendar_access`, `calendar_watches`, `calendar_undos`.

- [ ] **Step 1: Failing pgTAP tests**, one for each rule:
  - `anon` and `authenticated` can execute none of the functions nor read the private tables.
  - A login: not of another person; not twice; not after 10 minutes.
  - A claimed calendar is not claimed again until 3 minutes pass. If `calendar_noticed` comes during the claim, storing leaves it due at once; otherwise due in 30 minutes.
  - `calendar_store_events` twice with the same events does not move the revision; one changed event moves it once and only that row takes the new one; a missing event gets `deleted_at`; one that returns loses it.
  - An old claim, a calendar turned off, a disconnected account: returns false and writes nothing.
  - Pushing a choice that turns a calendar on makes it due; turning it off deletes its events and lists its channel to stop.
  - Disconnecting deletes the account, its calendars and events, keeps both kinds of choices, and lists the access to revoke. `revoke` is false while another person has the same `google_id`.
  - Connecting again brings the calendars back with the same ids and the old choices.
  - `delete_account()` leaves the undo rows, with no `user_id` in them. After 7 days an undo is removed.
- [ ] **Step 2:** `test db`. Expected: they fail.
- [ ] **Step 3: The migration.** Every write to a synced table locks the row of `public.accounts` first, creating it if missing, and moves its revision only when something changed, as `push_changes` does. A trigger after insert on `calendar_choices` marks due or turns off, and one before delete on `calendar_access` writes the undo, so that deleting the account from an old app passes there too. `private.call_calendar()` posts with `net.http_post` to the Vault secret `calendar_url` with the header `x-calendar-key` from the secret `calendar_key`, and does nothing if either is missing. It is called by the first trigger and by `cron.schedule('calendar', '*/5 * * * *', …)`, whose job also removes expired logins, undos of 7 days and events of 30.
- [ ] **Step 4:** `db reset`, `test db`, `db lint` as in Task 1. Expected: pass.
- [ ] **Step 5: Commit** `feat(calendar): keep the access and the readings on the server`.

### Task 3: Google and the secrets, in Deno

**Files:** Create `deno.json`, `.env.example`, `secrets.ts`, `google.ts`, `fake_google.ts` and their tests. Modify `.gitignore` (`supabase/functions/.env`).

**Interfaces — Produces:**

```ts
// secrets.ts
encrypt(text: string, key: string): Promise<string>   // AES-256-GCM, "v1.<iv>.<data>" in base64url; key: 32 bytes in base64
decrypt(sealed: string, key: string): Promise<string> // throws if it was touched
hash(text: string): Promise<string>                   // SHA-256, hex
randomToken(): string                                 // 32 bytes, base64url
accountId(sub: string): Promise<string>               // first 32 of hash("google:" + sub)
calendarId(account: string, googleId: string): Promise<string> // first 32 of hash(account + ":" + googleId)

// google.ts
type StoredEvent = { id: string; series_id: string | null; name: string | null; place: string | null;
  all_day: 0 | 1; starts_at: string | null; ends_at: string | null; first_day: string | null; last_day: string | null }
class AccessLost extends Error {}   // invalid_grant, or 401 after a new access token
class NoPush extends Error {}       // the calendar does not admit notices
class Google {
  constructor(o: { clientId: string; clientSecret: string; fetch?: typeof fetch; hosts?: { accounts: string; token: string; api: string } })
  pageUrl(o: { state: string; challenge: string; redirectUri: string }): string
  exchange(code: string, verifier: string, redirectUri: string): Promise<{ sub: string; email: string; refreshToken: string; scopes: string[] }>
  accessToken(refreshToken: string): Promise<string>
  calendars(token: string): Promise<{ googleId: string; name: string; isPrimary: boolean }[]>
  events(token: string, googleId: string, calendarId: string, from: Date, to: Date): Promise<StoredEvent[]>
  watch(token: string, googleId: string, o: { id: string; token: string; address: string }): Promise<{ resourceId: string; expiresAt: Date }>
  stop(token: string, channelId: string, resourceId: string): Promise<void>
  revoke(refreshToken: string): Promise<void>
}
```

- [ ] **Step 1: Failing tests** with `fake_google.ts` as the `fetch`:
  - The page has the four scopes, `access_type=offline`, `prompt=consent select_account`, `code_challenge_method=S256` and the state.
  - Events are asked with `singleEvents=true` and `maxResults=2500`, following every `nextPageToken`; a page that fails throws and never gives a partial list.
  - Mapping: hours keep their instant from any offset; all day `2026-12-30` to `2026-12-31` gives first and last day `2026-12-30`, as Google's end is excluded; `endTimeUnspecified` gives a null end; without `summary` the name is null; the id is `<calendar id>:<google id>`; `recurringEventId` is the series.
  - Left out: `cancelled`, `workingLocation`, and those whose attendee with `self` has `declined`. Kept: `needsAction` and `tentative`.
  - `invalid_grant` throws `AccessLost`; 403 `rateLimitExceeded`, 429 and 5xx throw an ordinary error; `pushNotSupportedForRequestedResource` throws `NoPush`; stopping or revoking what no longer exists succeeds.
  - Encrypting twice gives different texts, both open; a changed one, or another key, throws.
- [ ] **Step 2:** `npx --yes deno@2 test --allow-env supabase/functions` (pin the exact version that installs, here and in CI). Expected: fail.
- [ ] **Step 3: Implement.** Names and places are cut at 1000 characters. The `id_token` comes straight from Google by TLS, so its payload is read without checking the signature.
- [ ] **Step 4:** the same tests, `deno check`, `deno lint` and `deno fmt --check`. Expected: pass.
- [ ] **Step 5: Commit** `feat(calendar): talk to Google from the server`.

### Task 4: Connect and disconnect

**Files:** Create `store.ts`, `connect.ts`, `index.ts` and tests. Modify `supabase/config.jsonc`: `edge_runtime.enabled` true and `functions.calendar.verify_jwt` false, because each route checks who calls.

**Interfaces — Consumes:** Tasks 2 and 3. **Produces**, under `/functions/v1/calendar`:

| Route | Who | Answer |
|---|---|---|
| `POST /connect` `{returnTo}` | Session | `{url, state}` |
| `GET /return?state&code` or `&error` | Google | 302 to `returnTo` with `state` and `code` or `error`; 400 if unknown |
| `POST /finish` `{state, code}` | Session | `{accountId}`; 409 `no_access` when a calendar scope is missing; 410 `expired` |
| `POST /disconnect` `{accountId}` | Session | 204 |
| `POST /list` | Session | 204; lists the calendars of every account of the person again |

`store.ts` exports `interface Store` with one method for each SQL function of Task 2, in camel case, and `supabaseStore(client): Store`. `handle(request: Request, deps: Deps): Promise<Response>` in `index.ts` takes `Deps = { store, google, person(request): Promise<string | null>, key, tickKey, publicUrl, now }`, so tests need no server.

- [ ] **Step 1: Failing tests:** without a session, 401 on every route that needs it; `returnTo` accepts only `dev.elpatron.app://calendar` and `http://localhost:` 47821, 47822 or 47823 `/calendar`; the state of A finished by B gives 410 and stores nothing; twice gives 410; without the calendar scope gives 409, revokes what Google gave and stores nothing; a good one stores an encrypted access, lists the calendars and leaves the main one on; no answer or log has the access, the verifier or the secret; `/return` with an unknown state does not redirect.
- [ ] **Step 2:** run. Expected: fail.
- [ ] **Step 3: Implement.** `person` asks Auth with the token of the request. A failure answers `{error: <code>}` without details, and logs only the name of the error.
- [ ] **Step 4:** run all the Deno checks. Expected: pass.
- [ ] **Step 5: Commit** `feat(calendar): connect Google accounts`.

### Task 5: Read, listen and repair

**Files:** Create `reading.ts` and its tests. Modify `index.ts`.

**Interfaces — Consumes:** Tasks 2 to 4. **Produces:** `runDue(deps: Deps, o?: { user?: string }): Promise<void>`; routes `POST /notice` (Google) and `POST /tick` (header `x-calendar-key`). Both answer at once and go on with `EdgeRuntime.waitUntil`.

`runDue`, in order: claims up to 20 calendars and reads them 4 at a time, repeating while there is something due and less than 100 seconds went by; then lists the accounts of a day ago; then does the undos. For each calendar: new access token, events, `calendar_store_events`, and then a channel if it has none or it expires in less than a day, stopping the old one after opening the new one.

- [ ] **Step 1: Failing tests:** an unknown channel, a wrong token or a wrong resource answers 200 and reads nothing; the state `sync` reads nothing; `/tick` without its key gives 401, compared in constant time; a moved, a cancelled and a new event end as in Google; a failure on the second page calls `calendarFailed` and stores nothing; one calendar that fails does not stop the others; `AccessLost` calls `calendarAccessLost` once and opens no channel; `NoPush` is not a failure; a notice during a reading makes a second one; a channel that expires is replaced and the old one stopped; an undo that fails stays for the next time.
- [ ] **Step 2:** run. Expected: fail.
- [ ] **Step 3: Implement.**
- [ ] **Step 4:** run all the Deno checks. Expected: pass.
- [ ] **Step 5: Commit** `feat(calendar): follow the changes of Google`.

### Task 6: All together, and CI

**Files:** Create `supabase/functions/calendar/server_test.ts`. Modify `.github/workflows/server.yml` and `CONTRIBUTING.md`.

- [ ] **Step 1: The test** against the local Supabase, with `fake_google.ts` served on `0.0.0.0` and reached at `host.docker.internal`, and the hosts of Google taken from `GOOGLE_HOSTS` only when it is set: a new person connects through the five steps of the flow; `pull_changes(5, 0)` brings the main calendar and its events; an event is moved in the false Google and a notice sent, and within 10 seconds the pull brings the new time; the choice turns it off and its events go; a second person sees nothing; `delete_account` from the session of the first makes the false Google receive the revoke after a `/tick`.
- [ ] **Step 2:** run it with `supabase functions serve --env-file` and random keys made at that moment. Expected: pass. If something fails, fix the code of its task.
- [ ] **Step 3: CI:** stop excluding `edge-runtime`; run the Deno checks and this test.
- [ ] **Step 4: `CONTRIBUTING.md`, Server tests:** the new commands.
- [ ] **Step 5:** everything once more: `test db`, `db lint`, the Deno tests, and from `app` `flutter test --run-skipped --tags server`. Expected: pass.
- [ ] **Step 6: Commit** `test(calendar): try the whole server with a false Google`.
