# ADR 0002: Profiles and sports schema

## Status
Accepted

## Context
Every other feature (swipe matching, open play, chat) needs to know who a
user is, which sports they play, and at what level. This model is designed to
avoid five common pitfalls:

- Two skill scales in two tables, so a user's level depends on which table is
  read.
- Case-sensitive usernames, so `Tris` and `tris` can be two accounts.
- Sport icons mapped from the display name, so renaming or translating a sport
  breaks its icon.
- An `onboarding_completed` flag stored apart from the data it describes, so
  the two can disagree.
- Access rules written in each application endpoint instead of enforced by the
  database, so one missed check exposes or changes other users' data.

## Decision

### Tables
- `sports`: the catalog, keyed by a stable `slug` (`badminton`,
  `table_tennis`). The app maps slugs to icons and translations; `name` is
  only an English fallback. Sports are retired with `is_active = false`,
  never deleted, so existing references stay valid. The catalog is
  reference data, so it is inserted by the migration (not `seed.sql`) and
  reaches production the same way as the schema.
- `profiles`: one row per `auth.users` row, sharing its `id`, deleted with
  it by cascade. **A profile row existing means onboarding is finished**;
  there is no separate flag.
- `profile_sports`: one row per (user, sport) with a `skill_level`.

### One skill scale
`skill_level` is a Postgres enum `beginner < intermediate < advanced < pro`.
It is ordered, so matching can query "same level or one above" with plain
comparisons. Intent (casual vs. competitive play) is a different question
and will get its own column when matching needs it, not a second scale.

### Validation lives in the database
Check constraints enforce what the client must also check for UX, so a
buggy or modified client still cannot store bad data:
- `username`: `^[a-z0-9_]{3,30}$`, unique. Lowercase only, so uniqueness is
  case-insensitive without `citext` or a functional index. The app
  lowercases input before sending.
- `display_name`: 1 to 30 characters, no surrounding spaces.
- `bio`: null or 1 to 150 characters, no surrounding spaces. An empty bio
  is `null`, never `''`.
- `updated_at` is set by a trigger, never by the client, because the offline
  cache (Drift) reconciles on it.

### Access: privileges first, then RLS
1. Supabase grants all privileges on new `public` tables to `anon` and
   `authenticated`. The migration revokes them and grants back only what
   the app needs, **per column**: clients may update `username`,
   `display_name` and `bio`, and write `sport_slug` and `skill_level`. They
   cannot write `id`, `profile_id`, `created_at` or `updated_at`. Clients
   cannot insert into `profiles` at all; see "Not in this migration".
2. `id` and `profile_id` default to `auth.uid()`, so the client never sends
   them and cannot spoof them.
3. Row Level Security then limits rows: any signed-in user can read profiles
   and their sports (needed for swipe cards); only the owner can change their
   own. Signed-out users can read nothing.
4. Policies call `(select auth.uid())`, not `auth.uid()`, so Postgres
   evaluates it once per query instead of once per row.
5. Profiles cannot be deleted by clients. Account deletion goes through the
   Edge Function from ADR 0001, which deletes the auth user and lets the
   cascade remove everything else.

### Tests
`supabase/tests/database/profiles.test.sql` (pgTAP) covers each constraint,
privilege and policy, acting as two real users and as a signed-out user.
The suite was checked to fail when a policy is loosened.

## Not in this migration (and why)
- **Avatar photos**: need a Storage bucket with its own policies; added with
  the profile-photo feature.
- **Birth date and location**: these are private. Other users must only see
  an age or a distance, never the raw value, so they will live in an
  owner-only table and be exposed through functions that return derived
  values. Added with discovery/matching.
- **Atomic onboarding** (done in `20261109075735_onboarding.sql`): inserting
  the profile and then its sports in two requests could leave a user onboarded
  with no sports. Profile creation now goes only through the
  `complete_onboarding` function, which creates the profile, its sports and
  its goals together or not at all. The insert privilege on `profiles` was
  revoked in that migration, so no client can skip it.
- **Blocking, private accounts, play style**: added with the features that use
  them.

## Consequences
- Changing the sports catalog needs a migration, not an admin panel. That is
  acceptable for about a dozen sports.
- Username rules are strict (lowercase, digits, underscore). Changing them
  later means a migration plus a data check.
- Every new table must repeat the revoke, grant, and RLS pattern, and get a
  pgTAP test that fails if a policy is loosened. A table that forgets the
  pattern altogether is caught by `security_guard.test.sql`, which checks every
  table and function in `public`.
