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
