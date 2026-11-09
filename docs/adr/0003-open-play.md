# ADR 0003: Open play and joining

## Status
Accepted

## Context
An open play is a game with a limited number of slots that anyone can join.
The one rule that must never break is that a game never has more players than
`max_players`, even when many people tap Join at the same moment.

The usual way to get this wrong is to read the game's status and a stored
`current_players` before opening a transaction, then write `old value + 1`.
Two requests reading the same value both write the same result, so the last
slot is sold twice, and the stored counter can drift from the real
participants.

## Decision

### Tables
- `open_plays`: host, sport, title, `starts_at`, venue name and
  `max_players` (2 to 100, **including the host**).
- `open_play_participants`: one row per (game, user).
- A trigger adds the host as the first participant, so "how many players" is
  always the number of participant rows, with no special case for the host.

### No counter column
There is no `current_players`. `join_open_play()` counts participant rows while
holding a lock on the game. A stored counter can disagree with the rows; a
count cannot. The cost is a count per join over at most 100 rows, which the
primary key index serves.

### `join_open_play(open_play_id)` is the only way in
1. It locks the game row with `SELECT ... FOR NO KEY UPDATE`. Joins to the
   same game run one after another; joins to different games do not wait for
   each other.
2. It then checks, in this order: the game exists, the caller is not already
   in, the game has not started, there is room. Then it inserts.
3. Under READ COMMITTED (the default), a join that waited for the lock reads
   the participants again after the earlier join commits, so its count is
   fresh. This relies on the default isolation level; under REPEATABLE READ the
   same code would fail with a serialization error instead of waiting.
4. `NO KEY UPDATE` is enough to make two joins queue, and unlike `FOR UPDATE`
   it does not block the foreign-key checks other transactions run on that row.
5. The function is `SECURITY DEFINER` with an empty `search_path`, because
   clients have no write access to participants. Without that, a client could
   insert a row itself and skip the capacity check.

### Idempotent
Joining a game you are already in succeeds and changes nothing, even if the
game is full. The offline queue may send the same join twice after a network
drop, and the user must not see "full" for a game they are in.

### Errors the app can rely on
Custom SQLSTATE codes, so the client maps by code and never by message text:

| Code | Meaning |
|---|---|
| `OP001` | The game is full |
| `OP002` | The game has already started |
| `OP003` | The game does not exist |

A user with no profile fails with the standard `23503` (foreign key), and a
signed-out caller with `42501` (no execute privilege).

### Access
Same pattern as ADR 0002: privileges revoked then granted back, then RLS.
Signed-in users can read games and participants. They can create a game with
five columns; the host defaults to the caller and must be the caller. A game
must start in the future and use an active sport. Clients cannot update or
delete a game, so capacity cannot be lowered below the current players.

### Tests
- `supabase/tests/database/open_play.test.sql` (pgTAP): constraints,
  privileges, policies and each rule of `join_open_play()`, acting as several
  users and as a signed-out user.
- `supabase/tests/concurrency/join_open_play.sh`: 60 users, each on its own
  connection, are held at an advisory-lock barrier and released together to
  race for a 10-slot game. It passes only when exactly 9 joins succeed, the
  rest get `OP001`, and the table holds exactly 10 rows. Against a copy of the
  function without the lock, the same script ended with 50 participants in a
  10-slot game, so it does catch the bug.

## Not in this migration (and why)
- **Leaving and cancelling a game**: each is its own function, because
  removing the host or a participant has rules of its own.
- **Editing a game**: changing capacity or time needs rules about the people
  already in; added with the host screens.
- **Level limits** (for example "intermediate and above"): added with
  matching, which defines how levels are compared across sports.
- **Real location**: `venue_name` is free text for now. Coordinates are
  private data and arrive with the safe-distance work from ADR 0002.
- **Waiting list**: out of scope for the first version.

## Consequences
- Every join to one game is serialized. Fine for a game of up to 100 people;
  it would be a bottleneck only for events with thousands of joins per second.
- The concurrency script needs a running database, so it runs as its own CI
  step, not inside `supabase test db`.
- The app must treat `OP001`, `OP002` and `OP003` as normal outcomes: roll
  back the optimistic join and show the reason.
