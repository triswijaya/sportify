# ADR 0002: Profiles and sports schema

## Status
Accepted

## Context
Every other feature (swipe matching, open play, chat) needs to know who a
user is, which sports they play, and at what level. The earlier PHP/MySQL
web version (`sportify-web`) had this data, but its model caused bugs we do
not want to carry over:

- Two conflicting skill scales: `Beginner/Intermediate/Advanced/Pro` in
  `user_sports_skills` and `Beginner/Casual/Competitive` in
  `user_onboarding_sports`. A user's level depended on which table was read.
- Case-sensitive usernames, so `Tris` and `tris` could be two accounts.
- Sport icons mapped from the display name. Renaming or translating a sport
  broke its icon.
- An `onboarding_completed` flag stored apart from the data it described,
  so the two could disagree.
- Access rules written in each PHP endpoint instead of enforced by the
  database, so one missed check exposed or changed other users' data.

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
   the app needs, **per column**: clients may write `username`,
   `display_name`, `bio`, `sport_slug`, `skill_level`. They cannot write
   `id`, `profile_id`, `created_at` or `updated_at`.
2. `id` and `profile_id` default to `auth.uid()`, so the client never sends
   them and cannot spoof them.
3. Row Level Security then limits rows: any signed-in user can read profiles
   and their sports (needed for swipe cards); only the owner can create or
   change their own. Signed-out users can read nothing.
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
- **Atomic onboarding**: today the app inserts the profile, then the sports.
  If the second step fails, the user is onboarded with no sports and the app
  retries. When the onboarding screens are built, move both steps into one
  `complete_onboarding` function so they succeed or fail together.
- **Blocking, private accounts, goals, play style**: added with the features
  that use them.

## Consequences
- Changing the sports catalog needs a migration, not an admin panel. That is
  acceptable for about a dozen sports.
- Username rules are strict (lowercase, digits, underscore). Changing them
  later means a migration plus a data check.
- Every new table must repeat the revoke, grant, and RLS pattern, and get a
  pgTAP test that fails if a policy is loosened.
