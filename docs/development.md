# Development guide

How to run, test and change the project on a laptop.

## What you need

- Flutter (the version in `.github/workflows/app.yml`), and Xcode or the Android SDK for the platform you run on.
- Docker and the Supabase CLI (the version in `.github/workflows/database.yml`).
- `psql`, and `pgbench` for the concurrency and load scripts (both come with PostgreSQL).
- Deno, for the Edge Function tests.

## First run

```bash
supabase start                  # Postgres, auth, realtime and the API on localhost
supabase status                 # prints the API URL and the publishable key
```

Copy `app/env/example.json` to `app/env/dev.json` and put the publishable key in it. The file is ignored by git: the
build reads it with `--dart-define-from-file`, and it is the only place the app learns where its server is.

| Key | Meaning |
|---|---|
| `SUPABASE_URL` | The API, `http://127.0.0.1:54321` locally. A phone needs a reachable address (see below). |
| `SUPABASE_PUBLISHABLE_KEY` | The public key. Never the service key: that one must not be in the app or the repository. |
| `SENTRY_DSN` | Empty means nothing is reported anywhere. |
| `SENTRY_ENVIRONMENT` | `development` or `production`. |

Fill the database with made-up people, games and a demo login, then run the app:

```bash
psql postgresql://postgres:postgres@127.0.0.1:54322/postgres -f supabase/dev-seed.sql
cd app
flutter run --dart-define-from-file=env/dev.json
```

The seed's login is `demo@sportify.test` with the password `sportify123`. It is safe to run the seed again: it replaces
its own rows and leaves any account you made yourself alone.

### Running on a phone or an emulator

- **iOS simulator:** reaches the laptop at `127.0.0.1`, so the default file works.
- **Android emulator or device over USB:** run `adb reverse tcp:54321 tcp:54321` so `127.0.0.1` on the phone is the
  laptop.
- **Camera:** neither simulator has a real one. To see the squat coach without a camera, run the preview with a scripted
  body: `flutter run -t test/dev/preview_main.dart --dart-define=SCRIPTED_POSE=true`. The preview wires the real app to
  fake repositories, so it needs no Docker at all.

## Checks

```bash
cd app && flutter analyze && flutter test     # the app
supabase test db                              # pgTAP: rules and row level security
deno test supabase/functions/                 # Edge Function request handling
```

Slower scripts, for after a change to the functions they exercise:

```bash
supabase/tests/concurrency/swipe.sh           # many pairs swiping at once: no lost match, no duplicate
supabase/tests/concurrency/join_open_play.sh  # many people joining the last slot: never over capacity
supabase/tests/load/load.sh                   # synthetic load, see docs/load-report.md
```

The concurrency and load scripts create and delete thousands of test users. They refuse to run against a database that
is not local.

## How changes are made

- **Rules go in the database.** Matching, joining, messaging and anything about who may see what are SQL functions and
  row level security policies, not client code. The app calls them.
- **Test first.** Write the failing test (a pgTAP file for a rule, a Dart test for the app), watch it fail, then make it
  pass. A rule about access is tested from both sides: what is allowed and what is refused.
- **One migration per change**, named with a timestamp, never edited after it has been applied anywhere.
- **Decisions get a record.** A choice with trade-offs gets an ADR in `docs/adr/`: the context, the decision, what was
  rejected, the consequences. Say what was not measured, too.
- **Feature-first structure.** Each feature has `ui/`, `state/` and `data/`. Widgets talk to state, state to
  repositories, repositories to the data source. A widget never calls the network directly.
- **Format only what you touch.** The code uses a 120 column width (`dart format -l 120 <files>`). Formatting the whole
  project in one go makes a diff nobody can review.
- **Text in the repository is English**, and it has no dashes used as punctuation and no names of tools that wrote it.

## Where things are

| Path | What is there |
|---|---|
| `app/lib/features/<name>/` | One folder per feature (`ui/`, `state/`, `data/`). |
| `app/lib/core/` | What features share: theme, responsive helpers, chat pieces, dialogs, environment. |
| `app/test/support/` | Fake repositories and detectors the tests and the preview use. |
| `app/test/dev/` | The preview entry point (`preview_main.dart`) and its scripted body. |
| `supabase/migrations/` | The schema and functions, in order. |
| `supabase/tests/` | pgTAP, concurrency scripts, function tests and the load script. |
| `docs/adr/` | Decision records. |
