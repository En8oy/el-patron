# Account and Sync Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A person signs in with Google or email and has the same tasks and routines on the phone and the PC, also after changes made offline.

**Architecture:** The app keeps reading and writing its local Drift database. Each save also lists the rows it changed; an engine pushes them to one Postgres function and pulls what is new by a per-account counter. Realtime only says that the counter moved. The account and the server are behind Dart interfaces, so screens and tests do not need Supabase.

**Tech Stack:** Flutter 3.50.3 (`~/.local/share/flutter/bin`), Drift, shadcn_ui, supabase_flutter 2.18.x, Supabase CLI 3.7.0 through `npx supabase@3.7.0`, Docker, pgTAP.

**Spec:** [2026-12-21-account-and-sync-design.md](../specs/2026-12-21-account-and-sync-design.md)

## Global Constraints

- Flutter is not in the PATH. Run Flutter commands from `app`, and Supabase ones from the root of the repository.
- Only the local Supabase is used. Never link, push or query the hosted project. Never `git push`.
- Code, comments, documentation and commits are in English. Commits follow `CONTRIBUTING.md`: at most 72 characters, no final period, and a body for `feat` and `fix`. End each with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Do not add `.mcp.json`.
- No text is written in `lib/components`, `lib/screens` or `lib/app.dart`: each is in `app_en.arb` and `app_es.arb`, then `flutter gen-l10n`. Spanish is Mexican and informal (`tú`).
- Every screen works in both languages at 320 px with 200% text, with controls of at least 44 by 44 that have names. Use the helpers of `test/components/harness.dart`.
- No secret enters the repository. The project address and the publishable key are public by design. Test keys are read from the local stack, not written in files.
- Rows with `deleted_at` are never removed locally, except when signing out.
- `flutter test` passes without Docker. Tests that need the local Supabase carry the tag `server` and are left out by default.
- Before each commit: `dart format lib test`, `flutter analyze` without issues, `flutter test` passing, and generated code committed (see "Changing the database" in `CONTRIBUTING.md`).

## Review Focus

1. The app closes, or the answer is lost, after the server stored a push: the next sync repeats it without losing or duplicating anything (Task 4).
2. The person signs out while a sync is running: no row of the account is written after the data was deleted (Task 6).
3. The browser is closed or Google is cancelled: the app is back at the sign-in screen and can try again (Task 6).
4. A first upload of 2,000 tasks and a routine of 200 entries: it is sent in parts, and no save is split (Task 4).
5. A download changes or deletes the task whose form is open: what was typed stays (Task 8).

## File Structure

| File | Responsibility |
|---|---|
| `supabase/config.toml`, `supabase/migrations/*`, `supabase/templates/*` | The server: settings, tables, functions, emails |
| `supabase/tests/*.test.sql` | pgTAP tests of the server |
| `app/lib/data/database.dart` | Also the pending changes and the sync state |
| `app/lib/data/sync_store.dart` | Reads pending rows and applies downloaded ones |
| `app/lib/data/repair.dart` | Fixes what a mix of two devices breaks |
| `app/lib/sync/sync_api.dart`, `supabase_sync_api.dart` | What sync asks of the server, and the real one |
| `app/lib/sync/sync_engine.dart` | One sync: push, pull, repair |
| `app/lib/sync/sync_runner.dart` | When to sync, waits, and the state shown |
| `app/lib/account/account.dart`, `auth_api.dart`, `supabase_auth_api.dart` | The account, what it asks of the server, and the real one |
| `app/lib/account/google_return.dart` | The way back from the browser on PC and Android |
| `app/lib/config.dart` | Address and publishable key |
| `app/lib/screens/sign_in_screen.dart`, `app/lib/components/account_section.dart` | The screens |

---

### Task 1: Server tables

**Files:** Create `supabase/config.toml`, `supabase/.gitignore`, `supabase/migrations/20261221000001_synced_tables.sql`, `supabase/tests/access.test.sql`. Do not touch `app`.

**Produces:** schema `public` with `accounts(user_id uuid primary key references auth.users on delete cascade, revision bigint not null default 0)` and five tables, `tasks`, `schedules`, `routines`, `routine_entries`, `activations`. Each has `user_id uuid not null references auth.users on delete cascade`, `id text not null`, `updated_at timestamptz not null`, `deleted_at timestamptz`, `revision bigint not null`, primary key `(user_id, id)`, an index on `(user_id, revision)`, and the columns of its table in `app/lib/data/database.dart` with their SQL names (see `app/drift_schemas/drift_schema_v3.json`) and nullability. Text columns, JSON ones included, are `text`, so that they come back byte for byte; the JSON ones (`goal`, `messages`, `steps`, `supervision`, `frequency`) check that they are valid JSON. `activations.started_at` is `timestamptz`, `until` is `text`. References between rows are not enforced.

- [ ] **Step 1:** `npx supabase@3.7.0 init` at the root. Set `project_id = "el-patron"`. Turn off the parts not used (Studio may stay; storage, edge runtime and analytics off) and keep Mailpit. If a default port is taken, choose others in `config.toml`.
- [ ] **Step 2:** Write `access.test.sql` (pgTAP). As person A and person B, set through `set local role authenticated` and `request.jwt.claims`, assert for each of the six tables: A reads only A's rows; A cannot insert, update or delete, not even their own rows (error 42501); `anon` cannot read. Also: the same id can exist for A and B; deleting A from `auth.users` removes all of A's rows and none of B's.
- [ ] **Step 3:** `npx supabase@3.7.0 start`, then `npx supabase@3.7.0 test db`. Expected: FAIL, the tables do not exist.
- [ ] **Step 4:** Write the migration. RLS on in all six; one `select` policy `to authenticated using (user_id = (select auth.uid()))`; revoke everything from `anon` and `authenticated` and grant only `select` to `authenticated`.
- [ ] **Step 5:** `npx supabase@3.7.0 db reset && npx supabase@3.7.0 test db`. Expected: PASS. Also `npx supabase@3.7.0 db lint`: no errors.
- [ ] **Step 6:** Commit `feat(sync): add the server tables for each account`.

### Task 2: Server functions

**Files:** Create `supabase/migrations/20261221000002_sync_functions.sql`, `supabase/tests/push.test.sql`, `supabase/tests/pull.test.sql`, `supabase/tests/delete_account.test.sql`.

**Consumes:** the tables of Task 1.

**Produces:**

```sql
-- p_changes: {"tasks": [{"id": "...", "updated_at": "...", "deleted_at": null, ...}], "routines": [...]}
-- Returns the same shape with the rows whose stored version is not the one sent.
public.push_changes(p_version int, p_changes jsonb) returns jsonb
-- Returns {"revision": 12, "more": false, "now": "<time of the server>", "rows": {"tasks": [...], ...}}
public.pull_changes(p_version int, p_since bigint) returns jsonb
public.delete_account() returns void
```

Rules of `push_changes`, `security definer set search_path = ''`, owner always `auth.uid()`:

1. No session, or the person no longer exists in `auth.users`: errcode `PT401`. `p_version` below 4: errcode `PT426`, message `app_too_old`. A table name that is not one of the five: errcode `22023`.
2. Lock the row of `accounts` (create it if missing) before reading any row. The whole request takes one new revision, only if it stores something.
3. For each row, `stored` is the server's: no `stored`, insert. `stored` deleted, keep it. Incoming deleted, it wins whatever its time, with `updated_at = greatest(both)`. Otherwise the larger `updated_at` wins and a tie keeps `stored`.
4. `updated_at` and `deleted_at` later than now become now, before comparing.
5. A key that a row does not mention keeps its stored value (`jsonb_populate_record(stored, change)`); a key that is no column is ignored; `user_id` and `revision` in a request are ignored.

`pull_changes` is `stable` and `security invoker`, with the same rule 1. It returns whole revisions in order, after `p_since`, until it has at least 500 rows; `more` says whether some are left; `revision` is the last one included, or `p_since` when there is none. Rows go without `user_id` and `revision`. Execution is only for `authenticated`.

- [ ] **Step 1:** Write the tests, one assertion or more for each rule and each of these: the same push twice returns `{}` rows and does not move the revision; one bad row (a null `name`) stores nothing of the request; A sending an id that B has does not touch B's; a `user_id` of B in A's request stores the row for A; a year 2100 time is stored as about now and is returned; edit newer than a deletion stays deleted; deletion older than an edit deletes; a request without `supervision` keeps it; 600 rows in one push come in one pull, and in 3 pushes of 300 `more` is true after the first pull and a loop gets all 900; `anon` cannot execute any of the three; `delete_account` removes A and leaves B.
- [ ] **Step 2:** `npx supabase@3.7.0 test db`. Expected: FAIL, the functions do not exist.
- [ ] **Step 3:** Write the migration.
- [ ] **Step 4:** Test two requests of the same account at once from two `psql` sessions (in the report, not a committed test): the second waits, and gets a larger revision.
- [ ] **Step 5:** `npx supabase@3.7.0 db reset && npx supabase@3.7.0 test db`. Expected: PASS.
- [ ] **Step 6:** Commit `feat(sync): add the server functions that store changes`.

### Task 3: Pending changes on the device

**Files:** Modify `app/lib/data/database.dart`, `refusals.dart`, `task_repository.dart`, `routine_repository.dart`; create `app/lib/data/sync_store.dart`; tests `test/data/sync_store_test.dart`, and the present ones of `test/data`, `migration_test.dart` included; schema version 4 as `CONTRIBUTING.md` explains.

**Produces:**

```dart
class PendingChanges extends Table { // 'pending_changes', key {tableName, rowId}
  TextColumn get tableName; TextColumn get rowId; IntColumn get batch; }
class SyncState extends Table { // 'sync_state', like DeviceSettings
  TextColumn get key; TextColumn get value; }

// AppDatabase
/// Runs [action] in a transaction whose changes travel together.
Future<T> saving<T>(Future<T> Function() action);

class TaskGone implements Exception {}   // refusals.dart

typedef SyncRow = Map<String, Object?>;            // SQL column names and raw values
typedef SyncRows = Map<String, List<SyncRow>>;     // by SQL table name
class SyncStore {
  SyncStore(AppDatabase db);
  static const syncedTables = ['tasks', 'schedules', 'routines', 'routine_entries', 'activations'];
  Stream<int> watchPending();                      // how many rows wait
  Future<SyncRows> nextToSend({int atLeast = 500}); // whole batches, oldest first
  Future<void> markSent(SyncRows sent);            // forgets those still as sent
  Future<void> applyDownloaded(SyncRows rows, {int? revision});
  Future<int> revision();                          // 0 at first
  /// Moves back by [ahead] the waiting rows whose time is after [now], the time of the server, and to [now] at most.
  Future<void> correctClock({required Duration ahead, required DateTime now});
  Future<String?> owner(); Future<String?> ownerEmail();
  Future<void> setOwner(String userId, String email);
  Future<DateTime?> lastSync(); Future<void> setLastSync(DateTime at);
  Future<void> clearAccount();                     // synced tables, pending, state; keeps device_settings
}
```

Decisions:
- `put` and `softDelete` list the row in `pending_changes` in the same transaction. One `saving` is one batch, also when nested; a `put` outside of one is a batch of its own. When a row that already waits in another batch changes, that whole batch joins the new one, so a save is never split. The repositories use `saving` where they use `transaction` to write.
- `put` and `softDelete` set `updatedAt` to now, or to 1 microsecond after the stored one if that is later: a slow clock never makes a visible edit lose.
- A deletion is final: `put` on a deleted row throws. `TaskRepository.save` of a deleted task throws `TaskGone`, `RoutineRepository.save` of a deleted routine throws `RoutineGone`, entries already deleted are left out when saving a routine, and `putSchedule` gives a new id when the current row is deleted. Update the tests that brought rows back.
- `applyDownloaded`, in one transaction with `revision`: a row that does not wait takes the server's. If it waits: a downloaded deletion wins and it stops waiting; a local deletion stays; otherwise the newer `updated_at` wins, a tie goes to the server, and if the server wins it stops waiting. Never lists rows as pending. Times are stored in the format that `drift` writes for UTC (`...Z`). Unknown columns are ignored.
- `correctClock` changes `updated_at`, and `deleted_at` when set, and keeps the rows waiting in their batch. It is stored before anything is sent, so that repeating a push sends the same times: the server's own correction depends on when the request arrives, and a repeated one could beat a later edit of another device.
- Migration to 4: creates both tables and lists every stored row: one batch per task with its usual schedule, one per routine with its entries and their schedules, one per activation, one for each row left.

- [ ] **Step 1:** Write the tests: each decision above has its own, by its behavior. Names must include `'a save is one batch, also when a row was already waiting'`, `'a change made while sending keeps waiting'`, `'a slow clock does not go back in time'`, `'a downloaded deletion beats a waiting edit'`, `'a waiting deletion beats a downloaded edit'`, `'clearing the account keeps the language'`, `'migrating from 3 lists what was stored'`.
- [ ] **Step 2:** `flutter test test/data`. Expected: FAIL to compile.
- [ ] **Step 3:** Implement. Raw rows come from `customSelect` with `SELECT *`; writes through `customInsert`/`customUpdate` name the updated tables, so the streams of the screens react.
- [ ] **Step 4:** Generate the code and the schemas. `flutter test`. Expected: PASS.
- [ ] **Step 5:** Commit `feat(sync): list the changes that wait to be sent`.

### Task 4: The sync engine

**Files:** Create `app/lib/sync/sync_api.dart`, `supabase_sync_api.dart`, `sync_engine.dart`, `sync_runner.dart`, `app/lib/config.dart`, `app/dart_test.yaml`; tests `test/sync/fake_sync_api.dart`, `sync_engine_test.dart`, `sync_runner_test.dart`, `test/server/two_devices_test.dart`, `test/server/local_server.dart`; modify `pubspec.yaml` (`supabase_flutter: ^2.18.5`).

**Consumes:** `SyncStore` and `AppDatabase` (Task 3), `push_changes` and `pull_changes` (Task 2).

**Produces:**

```dart
const dataVersion = 4; // equals AppDatabase.schemaVersion; a test says so
class Pulled { const Pulled({required this.rows, required this.revision, required this.more, required this.now}); }
abstract interface class SyncApi {
  Future<SyncRows> push(SyncRows changes);  // the rows that the server kept instead
  Future<Pulled> pull(int since);
  Stream<void> get changes;                 // something moved on the server; may be silent
}
sealed class SyncFailure implements Exception {} // Offline, SessionEnded, AppTooOld, ServerFailure(Object cause)

class SyncEngine {
  SyncEngine(SyncStore store, SyncApi api, {Future<void> Function()? repair});
  Future<void> sync(); // throws SyncFailure
  void stop();         // nothing is written after it returns from the current step
}

sealed class SyncStatus {} // Synced(DateTime? at), Syncing, WaitingForInternet(int pending),
                           // SignInAgain, UpdateApp, SyncFailed
class SyncRunner {
  SyncRunner(SyncStore store, SyncApi api, {Duration settle = const Duration(seconds: 3), ...});
  ValueListenable<SyncStatus> get status;
  void start(); Future<void> syncNow(); Future<void> stop(); // completes when nothing runs
}
```

Decisions:
- One sync: pull until `more` is false, which also gives how far ahead the clock of the device is; then, while something waits, `correctClock` before every send (with `ahead` 0 when the clock is right or behind, and `now` as the time of the server at that moment) and send `nextToSend`, apply the answer, then `markSent`; then pull again; then `repair`; if that left something waiting, once more, at most 5 rounds. Two calls at once share one run.
- The answer of a push and its `markSent` are one transaction. The pages of a download are gathered and applied in one transaction, so the person never edits half of it.
- The runner syncs on `start`, `settle` after the last change, on `api.changes`, when the app returns to the foreground, and on `syncNow`. After a failure it waits 5 s, doubling up to 5 minutes; `Offline` and `ServerFailure` retry, `SessionEnded` and `AppTooOld` wait for `start` or `syncNow`.
- `SupabaseSyncApi` maps: no connection or timeout (30 s), `Offline`; HTTP 401, `SessionEnded`; 426, `AppTooOld`; the rest, `ServerFailure`. `changes` listens to the row of `accounts` with Realtime, and also emits when the channel connects again.
- `config.dart`: `supabaseUrl` and `supabaseKey` from `String.fromEnvironment`, with the local address and an empty key as defaults until Task 10.
- `dart_test.yaml`: tag `server`, skipped with a reason unless `--run-skipped --tags server`. `local_server.dart` reads the address and keys from `npx supabase@3.7.0 status -o json`, creates people through the admin API, and gives each test a new one.

- [ ] **Step 1:** Write `sync_engine_test.dart` with two in-memory databases and a fake API that follows the rules of Task 2 in Dart. Include: `'a push whose answer was lost is repeated without harm'`, `'a change made while sending is sent next'`, `'2,000 tasks and a routine of 200 entries go in parts, no save split'`, `'after stop nothing is written'`, `'a device an hour ahead that repeats a push does not beat a later edit'`, `'each device ends with the same rows'` for: changes to different rows, the same row on both, delete against edit.
- [ ] **Step 2:** Write `sync_runner_test.dart` with `fakeAsync` for the times, the triggers and each status.
- [ ] **Step 3:** `flutter test test/sync`. Expected: FAIL. Implement. Expected: PASS.
- [ ] **Step 4:** Write `test/server/two_devices_test.dart` with the real API: the cases of "each device ends with the same rows", a lost answer, and `changes` emitting on device B after A pushes. Run `flutter test --run-skipped --tags server`. Expected: PASS.
- [ ] **Step 5:** `flutter test` and `flutter build linux --release`. Commit `feat(sync): send and download the changes`.

### Task 5: Repairs

**Files:** Create `app/lib/data/repair.dart`; modify `routine_repository.dart` (share `_release`), `sync_engine.dart` only if needed; tests `test/data/repair_test.dart`, more cases in `test/server/two_devices_test.dart`.

**Produces:** `class Repair { Repair(AppDatabase db); Future<bool> run(); }` — true when it changed something. It is the `repair` of `SyncEngine`.

Only live entries of live routines are looked at, from one reading of the stored rows:

| Mix | Result |
|---|---|
| Entry whose task or routine is marked deleted | Deleted, with its own schedule |
| Entry whose block is marked deleted, or is no longer a block | `blockEntryId` null; takes the days and hours it borrowed, if the block's schedule still has them |
| Block inside a block | Leaves the outer one, the same way |
| Entry that inherits and whose task has no usual schedule | Nothing changes |

A row that is **missing**, not marked deleted, is never a reason to repair: it may still be on its way.

Decisions: a repaired row gets the stored `updatedAt` plus 1 microsecond, never now. A schedule created by a repair has the id `Uuid().v5(Namespace.url.value, 'el-patron:own-schedule:<entry id>')`; if that row exists and is deleted, append `:2`, and so on. One run is one batch. Running it again changes nothing. Also, `RoutineRepository.save` keeps the stored entries whose task row is missing: they may be on their way, and the person never saw them.

- [ ] **Step 1:** Write the tests: one for each row of the table; `'a missing row is not repaired'`; `'two databases with the same rows end with the same rows, times included'`; `'an earlier edit that arrives later beats the repair'` (edit at 9:00 offline, repair at 10:00 on the other); `'two blocks inside each other both come out'`; `'a second run changes nothing'`.
- [ ] **Step 2:** `flutter test test/data/repair_test.dart`. Expected: FAIL. Implement. Expected: PASS.
- [ ] **Step 3:** Add the mixes to the server tests: both devices finish with the same rows and nothing waiting, within 5 rounds.
- [ ] **Step 4:** `flutter test`. Commit `feat(sync): repair what two devices can break together`.

### Task 6: The account

**Files:** Create `app/lib/account/account.dart`, `auth_api.dart`, `supabase_auth_api.dart`, `google_return.dart`; modify `android/app/src/main/AndroidManifest.xml`, `supabase/config.toml`, `supabase/templates/confirmation.html`, `recovery.html`; tests `test/account/account_test.dart`, `google_return_test.dart`, `fake_auth_api.dart`, `test/server/account_test.dart`.

**Consumes:** `SyncStore.owner`, `setOwner`, `clearAccount` (Task 3), `SyncRunner` (Task 4), `delete_account()` (Task 2).

**Produces:**

```dart
class Person { const Person({required this.id, required this.email}); }
enum AuthProblem { wrongPassword, wrongCode, weakPassword, invalidEmail, offline, tooMany, cancelled, otherAccount, unknown }
class AuthRefused implements Exception { const AuthRefused(this.problem); }
abstract interface class AuthApi {
  Person? get person; Stream<Person?> get people;
  Future<void> signIn(String email, String password);
  Future<void> signUp(String email, String password);
  Future<void> confirmSignUp(String email, String code);
  Future<void> sendRecovery(String email);
  Future<void> recover(String email, String code, String newPassword);
  Future<void> resendSignUp(String email);
  Future<void> signInWithGoogle(); void cancelGoogle();
  Future<void> signOut(); Future<void> deleteAccount();
}
sealed class AccountState {} // SignedOut, SignedIn(Person person), SessionExpired(String email)
class Account {
  Account(AuthApi auth, SyncStore store, SyncRunner sync);
  Future<void> open(); ValueListenable<AccountState> get state;
  AuthApi get auth;
  Future<int> tryToEmpty();   // syncs, returns how many changes are left
  Future<void> signOut();     // stops sync, deletes local data, signs out
  Future<void> deleteAccount();
}
```

Decisions:
- `open` needs no internet. A stored owner without a session is `SessionExpired`; without an owner, `SignedOut`. The first person becomes the owner and sync starts.
- If a session arrives for a person who is not the owner, it is signed out at once, the state stays `SessionExpired` and the action throws `otherAccount`.
- `signOut` awaits `SyncRunner.stop()` before `clearAccount()`, deletes the data even if the server cannot be told, and signs out only this device (`SignOutScope.local`).
- `deleteAccount` calls the server first; if it fails, nothing local changes.
- Passwords have at least 8 characters, here and in `config.toml`. `signUp` with an address that exists behaves as if a code had been sent.
- Google: PKCE, in the external browser. On PC, an `HttpServer` on the loopback, first free port of 47821 to 47823, path `/sign-in`, which answers a small page in the person's language and closes. On Android, `dev.elpatron.app://sign-in`. A return without a pending request, or with another path, is ignored. `cancelGoogle`, `error` in the return, or 5 minutes without one: `cancelled`, and the port is free again.
- Both templates show `{{ .Token }}`, in English and Spanish, with no link. `config.toml` confirms emails, sends again after 60 s, and allows the return addresses.

- [ ] **Step 1:** Write `account_test.dart` with the fakes: each decision, and `'signing out during a sync leaves no row of the account'`.
- [ ] **Step 2:** Write `google_return_test.dart` with a real loopback server: success, `error`, cancel, no answer, another path, a port in use, and starting again after a cancel.
- [ ] **Step 3:** `flutter test test/account`. Expected: FAIL. Implement. Expected: PASS.
- [ ] **Step 4:** Write `test/server/account_test.dart` against the local stack, reading codes from Mailpit: sign up and confirm, wrong code, recover and sign in with the new password, sign up with an address that exists, delete the account. Expected: PASS.
- [ ] **Step 5:** `flutter test`, `flutter build linux --release`, `flutter build apk --release`. Commit `feat(sync): add the account, with email and Google`.

### Task 7: The sign-in screens

**Files:** Create `app/lib/screens/sign_in_screen.dart` and what it needs in `app/lib/components`; modify `app/lib/app.dart`, `main.dart`, both `.arb`; tests `test/screens/sign_in_test.dart` and the present ones, which open the app as someone signed in.

**Consumes:** `Account`, `AuthApi`, `AuthRefused` (Task 6). `ElPatronApp` gains the required parameter `account`.

The steps are Sign in, Create an account, Code, Forgot password, and New password with its code, as section 3.1 of the spec draws and words them. `SignedOut` shows them; `SignedIn` and `SessionExpired` show `HomeScreen`; before `Account.open` ends, only the background. `main` starts Supabase without waiting for the network.

Decisions: each `AuthProblem` has a text that says what to do. A button works once until its answer comes. The code can be sent again after 60 s, with the seconds shown. Going back keeps the email. With Google open, the screen says to continue in the browser and offers Cancel. The code screen always shows the hint about already having an account. Never say whether an email has an account.

- [ ] **Step 1:** Write the tests: the whole path of creating, signing in and recovering, in Spanish; each problem shows its text; two quick touches send one request; cancel Google and try again; the form and its keyboard at 320 px with 200% text in every language (`inEveryLanguage`, `expectFits`, `expectReachableControls`); `SessionExpired` opens the home screen.
- [ ] **Step 2:** `flutter test test/screens/sign_in_test.dart`. Expected: FAIL. Implement. `flutter test`. Expected: PASS.
- [ ] **Step 3:** Commit `feat(sync): add the screens to sign in`.

### Task 8: Settings and notices

**Files:** Create `app/lib/components/account_section.dart`; modify `settings_screen.dart`, `home_screen.dart`, `task_screen.dart`, `entry_screen.dart`, `routine_screen.dart`, both `.arb`; tests `test/screens/account_test.dart` and the ones of the changed screens.

**Consumes:** `Account` (Task 6), `SyncRunner.status` (Task 4), `TaskGone`, `RoutineGone` (Task 3).

Decisions:
- The account part is the first of Settings, as section 3.3 of the spec draws it, with one text for each `SyncStatus`. Signing out first calls `tryToEmpty`; with changes left, the dialog says how many would be lost. Deleting asks to type the email and warns, with how to remove access from the Google account.
- `SessionExpired`: a notice on every section, **Sign in again to sync**, that opens the sign-in screen with the email filled in and a way back. `otherAccount` says to sign out first.
- An entry without days or hours shows **Choose when** in its routine and opens its schedule. After a sync that left new ones, one notice says how many.
- An open form never changes what was typed because of a download. Saving a task or an entry that was deleted elsewhere says so and offers **Save as new**, with a new id; Cancel keeps the form open.

- [ ] **Step 1:** Write the tests: each status; signing out with and without changes left; deleting with the wrong and the right email; a form open while its task is changed, and while it is deleted; `Choose when`; the sizes in every language.
- [ ] **Step 2:** Run them. Expected: FAIL. Implement. `flutter test`. Expected: PASS.
- [ ] **Step 3:** Commit `feat(sync): show the account and its state in Settings`.

### Task 9: CI and documentation

**Files:** Modify `.github/workflows/app.yml`, `README.md`, `CONTRIBUTING.md`; create `.github/workflows/server.yml`, `docs/supabase-setup.md`.

- [ ] **Step 1:** `server.yml` runs on changes in `supabase/**`, `app/lib/**`, `app/test/**` or itself: starts the local Supabase, runs `supabase test db`, `supabase db lint` and `flutter test --run-skipped --tags server`. Same Flutter version and install as `app.yml`; only `contents: read`.
- [ ] **Step 2:** `docs/supabase-setup.md`: the steps of section 7 of the spec, one by one, for someone who has not used Google Cloud: the web client and its return address (`https://<project>.supabase.co/auth/v1/callback`), turning on Google, the return addresses of Task 6, both email templates, passwords of 8, confirming emails, and `npx supabase@3.7.0 link` and `db push` with a look at `db push --dry-run` first.
- [ ] **Step 3:** README: the state of the app, the account, how to run it against the local Supabase with `--dart-define`. CONTRIBUTING: how to run the server tests, that a new synced column needs both a local and a server migration, and `server`, `account` in the scopes if used.
- [ ] **Step 4:** Run every command that the documents give, except the ones for the hosted project. Commit `ci: test the server` and `docs(sync): explain the account and its setup`.

### Task 10: The hosted project

Needs the user: the steps of `docs/supabase-setup.md`, and permission to apply the migrations.

- [ ] **Step 1:** With the user's permission, apply the migrations. `get_advisors` security and performance: nothing unexplained.
- [ ] **Step 2:** Put the address and the publishable key of the project in `config.dart`.
- [ ] **Step 3:** By hand: email and Google on CachyOS, Windows and the Xiaomi; the same routine on two devices; a change offline on each.
