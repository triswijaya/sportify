# Security notes

What the project protects, how, and what is not covered. Everything here can be checked: where a test proves it, the
test is named.

## What is protected

| Asset | Who may see or change it |
|---|---|
| A profile (name, username, bio, sports, goals) | Any signed-in user may read it. Only its owner may change it, and only name, username, bio and the sports list. |
| Swipes | Nobody reads another person's choice. A person can only see that a match exists with them (the pair and when it matched). |
| Chat messages (one to one and in a game) | Only the people in that match or that game can read them. They cannot be written directly: only through the sending functions. |
| Open play games | Any signed-in user may read them. Creating, joining, leaving, editing and cancelling go through functions that check who is asking. |
| Device tokens for push | Each person can read only their own. Registering and removing go through functions. |
| The account itself | Only its owner can delete it, by proving who they are to the delete function. |

## How it is enforced

**Deny by default.** A signed-out user has no privilege on any table, column or function. A signed-in user gets
privileges back one at a time, and for writes by column: for example a profile can be inserted or updated only in
`username`, `display_name` and `bio`, never in its id or its timestamps. Every table has row level security.

**Writes go through functions.** Matching, joining a game, sending a message, registering a device and the rest are
`SECURITY DEFINER` functions that check `auth.uid()` themselves. Each one pins an empty `search_path`, so a function
or table of the same name cannot be slipped in front of the real one. Clients may call them but may not write to the
tables behind them.

**A test fails the build if a migration forgets.** `supabase/tests/database/security_guard.test.sql` covers every
table and function in `public`, including ones added later:

- every table has row level security enabled;
- signed-out users have no privilege on any table or column, and cannot run any function;
- every `SECURITY DEFINER` function pins an empty `search_path`.

**Rules are tested from both sides.** Each feature's pgTAP file checks what is allowed and what is refused: user A
cannot read or change user B's chat, swipes, devices or profile, and a game cannot go over its limit. Run them with
`supabase test db`. The races (two people swiping at once, many people joining the last slot) have their own scripts in
`supabase/tests/concurrency/`.

**Keys.** The app holds only the publishable key. The service key lives only in the two Edge Functions
(`delete-account`, `send-push`), as an environment value of the function. `send-push` also holds the Firebase service
account as a secret there. Neither is in the repository or in a build. `.gitignore` keeps keystores, Firebase configuration
files and the environment file out of the repository.

**Edge Functions.** `delete-account` reads the caller's token from the `Authorization` header, asks Supabase who it
belongs to, and deletes only that user. `send-push` is called by the sender's app after a message is stored; it checks that the caller wrote the message, so one person
cannot trigger notifications for another's message, and it pushes a given message once. An error in it returns a short
status, never the text of a secret or of a database error. Both are tested with fakes in Deno
(`deno test supabase/functions/`).

**What leaves the phone.** The camera picture of the squat coach never leaves the device: the pose model runs locally.
Crash reports go to Sentry only when a DSN is configured, and the build for a laptop sends nothing (see
[monitoring](monitoring.md)).

## Not covered yet

- **Any signed-in user can read any profile**, all its fields. That is what the swipe deck needs, but it means a
  username and bio are not private.
- **No rate limits.** A signed-in user can call the functions as fast as the server answers. The load script shows what
  one machine takes (see [the load report](load-report.md)); nothing stops a person from trying.
- **No reporting or blocking.** There is no way to report a person or a message, and no moderation beyond editing the
  database by hand.
- **No location.** People are ranked by sports and levels, so there is no distance to leak. If distance is added, it has
  to be coarse enough that repeated queries cannot be used to find where someone is, and that needs its own decision.
- **Email is not verified in local development** (confirmation is off). A production setup has to turn it on.
- **The session is stored by the Supabase client** in the platform's normal app storage. It is not in a hardware-backed
  keystore.
- **No penetration test** has been done, only the tests above.
