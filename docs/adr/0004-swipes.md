# ADR 0004: Swipes and matches

## Status
Accepted

## Context
Two people can swipe right on each other at the same moment. Each request must
end with exactly one match, and neither request may miss the other.

The common bug: each request writes its own like, then looks for the other
person's like. When both run at once, neither can see the other's uncommitted
row, so both conclude "no match yet" and the match is lost for good. A second
common bug: the pair is stored in the order the swipes arrive (A,B) or (B,A),
so a unique key does not recognise them as the same pair.

## Decision

### One row per pair
`swipes` has one row per pair of users, stored **smaller user id first**
(`user_low`, `user_high`, enforced by `CHECK (user_low < user_high)`, which also
rules out swiping on yourself). The row holds both choices: `low_choice` and
`high_choice` (`like` or `pass`, null while that user has not swiped).
`matched_at` is set when both liked.

Because both users write the same row:
- **No duplicates**: the primary key allows one row per pair, whatever order
  the swipes arrive in.
- **No lost match**: the second writer is made to wait for the first.

### `swipe(target_id, choice)` is one statement
It is a single `INSERT ... ON CONFLICT DO UPDATE`. If the other user's
transaction is still open on that pair, the statement waits for it to commit,
then updates the row it left, so it always sees their choice. There is no
separate read that could be stale, and no advisory lock to forget.
It returns `true` when the pair is matched.

### The first decision is final
`COALESCE(stored, new)` keeps the stored choice. So:
- **A retry is safe**: the offline queue may send the same swipe twice and
  gets the same answer, with the original `matched_at`.
- **A reordered request is harmless**: a late "pass" cannot undo a match.
- **Undo is not supported.** If it is wanted later, it needs its own function
  and rules (for example, can a match be undone?).

### The database refuses inconsistent rows
`CHECK ((matched_at IS NOT NULL) = coalesce(low_choice = 'like' AND high_choice = 'like', false))`
means a match exists exactly when both liked. A buggy function that writes
both likes but forgets `matched_at` fails loudly instead of silently losing a
match. In the concurrency script this check is what stopped the naive version.

### Choices are private
Knowing "X liked me" before deciding changes behaviour and enables abuse.
Clients cannot read the choice columns at all:
- `SELECT` is granted only on `user_low`, `user_high` and `matched_at`.
- The policy shows a row only when `matched_at` is set and the caller is one of
  the two users. Pending likes and passes are invisible to both sides.
- Clients cannot insert, update or delete. `swipe()` is `SECURITY DEFINER`
  (empty `search_path`) and is the only writer.

Since only some columns are readable, the app must list columns
(`select=user_low,user_high,matched_at`); `select=*` is refused.

### Errors
No custom codes are needed. Self-swipe fails with `23514` (check), swiping on
or as a user without a profile with `23503` (foreign key), signed-out callers
with `42501` (no execute privilege).

### Tests
- `supabase/tests/database/swipes.test.sql` (pgTAP): both swipe orders, retry,
  first-decision-final, pass blocking a match, privacy of choices and pending
  likes, no direct writes, normalized storage, cascade on account deletion.
- `supabase/tests/concurrency/swipe.sh`: 1,000 pairs (4,000 swipes, 40
  connections via `pgbench`), each pair swiping at nearly the same time with
  retries, and every 10th pair one-sided. Passes when 0 matches are lost, 0
  appear by mistake, and there is exactly one row per pair. A naive
  read-then-write version of the function failed it badly (850 matches lost,
  most clients aborted by the check constraint), so the script does catch the
  bug.

## Not in this migration (and why)
- **Distance in the candidate list**: `swipe_candidates` (migration
  `20261109082846_swipe_candidates.sql`) lists people not yet swiped on, scored
  on shared sports and level closeness. Distance needs the private location data
  from ADR 0002 and must not leak exact positions, so it is not scored yet.
  Cost: each call scores everyone, measured at 12 ms for 1,000 people, 52 ms
  for 5,000 and 220 ms for 20,000 (local Postgres 17), so it grows in a straight
  line. That is fine at this project's scale. When it is not, score only people
  who share a sport with the caller.
- **Chat for a match**: the conversation will reference the pair
  (`user_low`, `user_high`) when chat is built.
- **Blocking, undo, daily limits**: added with the features that need them.
- **Swipes per sport**: a pair has one decision, not one per sport. Sports are
  a matching criterion, not part of the decision.

## Consequences
- The app must treat a swipe as final and not offer undo.
- Swipes by the same pair serialize on one row; swipes by different pairs do
  not interact.
- The concurrency script needs a running database and `pgbench`, so it runs as
  its own CI step, not inside `supabase test db`.
