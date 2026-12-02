# Sportify

[![app](https://github.com/triswijaya/sportify/actions/workflows/app.yml/badge.svg)](https://github.com/triswijaya/sportify/actions/workflows/app.yml)
[![database](https://github.com/triswijaya/sportify/actions/workflows/database.yml/badge.svg)](https://github.com/triswijaya/sportify/actions/workflows/database.yml)
[![licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](LICENSE)

A mobile app for finding sports partners at your level, joining pickup games, and training with an on-device AI form
coach. Flutter on the phone, Supabase behind it.

**Status:** work in progress. The core flows work end to end on Android and in the iOS simulator: sign-in, onboarding,
swipe and match, open play games, chat, push notifications, and a squat coach. It has not been released to a store.

## What it does

| Area | What a person can do |
|---|---|
| Sign in | Email and password, with a session that refreshes itself and ends cleanly. |
| Onboarding | Pick up to three sports, say how well you play each, choose goals, write a profile. |
| Swipe | A deck of people ranked by shared sports and close levels. Swipe right on someone who swiped right on you and you match. |
| Open play | Create a game, join it or leave it, edit or cancel it, search and filter the list. |
| Chat | One chat per match and one per game. Messages stay in order and survive being offline. |
| Notifications | Push for new messages (Android through Firebase Cloud Messaging). |
| AI coach | Counts squats through the camera and says what to fix. The model runs on the phone. |
| Account | Edit your profile, sign out, delete your account and everything it owns. |

## How it is built

```
app/        Flutter app (Android and iOS), feature-first: ui/ state/ data/ per feature
supabase/   Postgres schema and functions, row level security, Edge Functions, tests
docs/       Architecture, decisions (ADRs), security notes, a load report, monitoring, release and privacy
.github/    CI: app checks and database checks
```

See [docs/architecture.md](docs/architecture.md) for diagrams of the layers and of the three hardest flows.

- **Client.** Flutter with Riverpod. Drift (SQLite) keeps a read cache and an outbox of messages written offline.
  UI talks to state, state to a repository, a repository to the data source, never the other way round.
- **Server.** Supabase: Postgres, Auth, Realtime and two Edge Functions (delete account, send push).
- **Rules live in the database.** Matching, joining a game, sending a message and finding candidates are SQL functions
  protected by row level security, and they are tested with pgTAP. The app is a client of those rules and cannot skip
  them. The service key is never in the app.

## Problems this project is about

**Two people swipe right on each other at the same moment.** A naive version writes a like, then looks for the
other like, and when both run together neither sees the other, so the match is lost for good. Here one row holds a
pair (smaller id first) and `swipe()` is a single `INSERT ... ON CONFLICT DO UPDATE`, so the second writer waits for the
first and always sees its choice. A retry is harmless. See [ADR 0004](docs/adr/0004-swipes.md).

**Many people tap Join on the last slot.** A stored counter read before the write sells the last slot twice. Here there
is no counter: `join_open_play()` counts participants while holding a lock on the game, so a game never has more
players than its limit. See [ADR 0003](docs/adr/0003-open-play.md).

**Chat while offline.** Messages go through an outbox on the device, keep their order, carry a client id so a retry
is idempotent, and go out when the connection returns. The screen shows the state of each message. The latest
messages of every direct and game chat are kept on the device, so a chat opens at once and can be read offline.
Older ones load a page at a time when asked. Swipes are sent straight away and a failed one is reported, not queued.

**Counting a squat from a camera.** Pose detectors jitter and lose people. The coach smooths the angles and only
counts a rep after a whole stand, descent, bottom, rise and stand, so a wobble is not a rep. The logic is plain Dart,
tested on invented bodies. See [ADR 0006](docs/adr/0006-pose-detection.md).

## Tests

| Where | What | Count |
|---|---|---|
| `app/test` | Unit tests of Riverpod notifiers, repositories and the coach, widget tests, a screen-size and text-size matrix | 698 |
| `supabase/tests/database` | pgTAP: rules, row level security (user A cannot read or change user B's data), triggers | 242 |
| `supabase/tests/concurrency` | Many connections racing: swipes, joins, messages. Counts must come out exact. | scripts |
| `supabase/tests/functions` | The Edge Functions, against a fake push service | scripts |
| `supabase/tests/load` | Synthetic load on the main calls, see [the report](docs/load-report.md) | scripts |

Tests are written first and the rules are checked by what they forbid, not only by what they allow.

## Run it

The short version is below; [docs/development.md](docs/development.md) has the details (environment file, phones and
emulators, the slower scripts, how changes are made).

You need Flutter, Docker, the Supabase CLI and an iOS simulator or an Android device.

```bash
supabase start                 # database, auth, realtime on localhost
psql postgresql://postgres:postgres@127.0.0.1:54322/postgres -f supabase/dev-seed.sql
cd app
flutter run --dart-define-from-file=env/dev.json
```

The seed adds twelve made-up people to swipe on, a few games, and a demo login: `demo@sportify.test` with the
password `sportify123`. It is a local account that works nowhere else.

To see the AI coach without a camera (a simulator has none), run the preview with a scripted body:

```bash
flutter run -t test/dev/preview_main.dart --dart-define=SCRIPTED_POSE=true
```

Checks:

```bash
cd app && flutter analyze && flutter test
supabase test db
```

## What is not done, and what is not proven

- **The coach is not measured.** Accuracy against labelled clips of real squats, and frames per second on a
  mid-range phone, have not been measured. See [ADR 0006](docs/adr/0006-pose-detection.md).
- **Load numbers are from one laptop**, with synthetic users, straight to the database. They show where the system
  bends, not what a production server would do, and nothing here says how many people want the app.
- **Not released.** There is no Play Store or App Store build yet. [docs/release.md](docs/release.md) lists what is
  missing, and [docs/privacy-policy.md](docs/privacy-policy.md) is the draft policy for the store listing. Push on iOS
  needs a paid Apple account and is not set up.
- **No location yet.** People are ranked by shared sports and close levels, not by distance, so there is no distance to leak. When distance is added it has to be coarse enough that repeated queries cannot be used to find where someone is.
- **Venues are a read-only list** on the dashboard. There is no social feed, no communities and no notification inbox.

## Licence

[MIT](LICENSE).

## Credits

Originally conceived as Sportify, a PKM-KC project by the Sportify team. This mobile app is designed and built by
Tristanto Wijaya.
