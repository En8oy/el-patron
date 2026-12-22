# Contributing

Everything in this repository is written in English: code, comments,
documentation and commit messages. The app itself speaks English and Spanish:
every text it shows exists in both languages.

## Setup

Run once after cloning:

```sh
git config core.hooksPath .githooks
git config commit.template .gitmessage
```

The first line checks every commit message. The second opens a reminder of the
format whenever you run `git commit`.

## Generated code

Some files are written by a command. Run it from `app` and commit what it
writes: GitHub Actions rejects a change whose generated code is old.

After changing a text, run `flutter gen-l10n`. [Languages](README.md#languages)
explains how to add a text or a language.

After changing a table in `lib/data/database.dart`:

1. Raise `schemaVersion` by one.
2. Add to `onUpgrade` what takes a database from the version before to the new
   one, and test it in `test/data/migration_test.dart`.
3. Write the code, the new schema and the schemas of the tests:

   ```sh
   dart run build_runner build
   dart run drift_dev schema dump lib/data/database.dart drift_schemas/
   dart run drift_dev schema generate drift_schemas/ test/data/schemas/
   ```

4. If the table is one that syncs (`tasks`, `schedules`, `routines`,
   `routine_entries` or `activations`), change the server too, as below.

### A change to a synced table

A new column needs two migrations: the local one above and one of the server.
The server drops the keys that are no column of its table, so without the second
one the value never reaches the other devices, and nothing fails.

1. From the root of the repository, create the file and write the change in it:

   ```sh
   npx supabase@3.7.0 migration new <name>
   ```

   Let the column accept null. An older app does not send it, and the server
   would not give it a default. The local migration also has to forget the sync
   revision, as the one to version 5 does: a device drops the columns it does not
   know from what it downloads, and would neither get those values later nor
   keep them when it sends the row.
2. Apply it to the local database with `npx supabase@3.7.0 migration up`.
3. Set `dataVersion`, in `app/lib/sync/sync_api.dart`, to the new
   `schemaVersion`. A test fails while they differ.
4. Run the [server tests](#server-tests).

The hosted project has to get the migration before anyone gets the app that
sends the column. [Create the tables](docs/supabase-setup.md#7-create-the-tables)
has the commands.

## Server tests

`flutter test` needs no server. The tests of the database, in `supabase/tests`,
and those of the app tagged `server`, in `app/test/server`, need the local
Supabase, which needs Docker running and Node.js. From the root of the
repository:

```sh
npx supabase@3.7.0 start
npx supabase@3.7.0 test db
npx supabase@3.7.0 db lint --schema public,private --fail-on warning
```

Then, from `app`:

```sh
flutter test --run-skipped --tags server
```

The tests ask the running server for its keys: none is written in the
repository. `npx supabase@3.7.0 db reset` empties the local database and applies
the migrations again. After changing `supabase/config.jsonc` or a template, stop
the server and start it again. GitHub Actions runs these tests in
`.github/workflows/server.yml`.

## The alarms of Android

`AlarmState.kt` decides when each alert appears on Android, and `flutter test`
does not reach it. After changing it, run its checks from `app`, with the app
built for Android once before, because they use the Kotlin compiler that Gradle
downloads:

```sh
tool/alarm_rules/check.sh
```

## Commit messages

We follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```
type(scope): summary

What changed and why.
```

| Type | Use it for |
|---|---|
| `feat` | Something new the user can do |
| `fix` | A bug that no longer happens |
| `docs` | Documentation only |
| `test` | Adding or correcting tests |
| `refactor` | Reorganizing code without changing behavior |
| `perf` | Making something faster or lighter |
| `style` | Formatting only |
| `build` | Dependencies, packaging and installers |
| `ci` | GitHub Actions |
| `chore` | Maintenance that fits nowhere else |
| `revert` | Undoing an earlier commit |

The scope is optional and names the area: `alert`, `session`, `routines`,
`notes`, `usage`, `sync`, `calendar`, `android`, `windows`, `linux`, `gnome`,
`rust` or `spike`.

Rules:

- Write the summary as an order: "add", not "added" or "adds".
- Keep it within 72 characters, with no final period.
- `feat` and `fix` need a body that explains what changed and why.
- One commit, one purpose.
- Mark breaking changes with `!` and a `BREAKING CHANGE:` footer.

Example:

```
fix(android): restore the alarm after a reboot

Android drops scheduled alarms when the phone restarts, so a routine set
before a reboot never fired. Schedule it again once the phone boots.
```

Test the hook with `sh .githooks/commit-msg.test.sh`.
