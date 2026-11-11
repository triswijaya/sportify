# Load report

What the database does when many people use it at once, measured with synthetic users. This shows how the
system behaves. It says nothing about how many people will want the app.

## What was measured

`supabase/tests/load/load.sh` seeds 2,000 synthetic users with 2 to 3 sports each, 300 open plays and 500
matches. Then, for each scenario and each number of clients, `pgbench` runs for 15 seconds. Every
transaction acts as a different random user: it sets the same claims PostgREST sets and switches to the
`authenticated` role, so row level security applies as it does in the app.

| scenario | what it calls |
|---|---|
| browse games | `open_plays_upcoming()` |
| find people | `swipe_candidates(20)`, the next page of the swipe deck |
| swipe | `swipe()` on a random person, 70% likes |
| join a game | `join_open_play()` on a random game |
| send message | `send_message()` between people who matched |
| send game message | `send_game_message()` as a game's host |
| mix of all | the six together: 50% browse, 15% find, 15% swipe, 5% join, 10% message, 5% game message |

After all runs the script checks that the rules still hold.

## Setup

- A MacBook with an Apple M5 and 16 GB of memory. Postgres 17.11 in Docker Desktop (10 CPUs, 8 GB) with the
  default settings (`shared_buffers` 128 MB, 100 connections in all).
- `pgbench` runs on the same laptop, so the clients and the database compete for the same CPUs.
- The calls go straight to the database. The HTTP API (Kong and PostgREST) and the network are not in the
  numbers, so a real request is slower than what is shown here.

## Results

Latency in milliseconds. `failed` counts calls the database answered with an error. For "join a game" those
are almost all `OP001`: the game is full. That is the rule working, not a fault.

| scenario | clients | tps | done | failed | p50 | p95 | p99 |
|---|---:|---:|---:|---:|---:|---:|---:|
| browse games | 10 | 3,427 | 51,295 | 0 | 2.6 | 4.9 | 7.0 |
| find people | 10 | 109 | 1,644 | 0 | 90.7 | 119.7 | 158.8 |
| swipe | 10 | 3,074 | 46,015 | 0 | 3.0 | 4.8 | 6.2 |
| join a game | 10 | 3,167 | 47,395 | 45,087 | 3.0 | 4.4 | 5.8 |
| send message | 10 | 2,223 | 33,342 | 0 | 3.5 | 8.9 | 18.3 |
| send game message | 10 | 2,426 | 36,318 | 0 | 3.2 | 7.5 | 13.9 |
| mix of all | 10 | 694 | 10,418 | 530 | 2.9 | 76.3 | 111.9 |
| browse games | 50 | 3,952 | 58,626 | 0 | 11.1 | 23.3 | 35.7 |
| find people | 50 | 110 | 1,658 | 0 | 459.8 | 720.0 | 901.4 |
| swipe | 50 | 4,551 | 67,640 | 0 | 10.4 | 16.3 | 22.4 |
| join a game | 50 | 4,637 | 68,794 | 68,512 | 10.2 | 16.0 | 22.6 |
| send message | 50 | 5,320 | 79,019 | 0 | 8.9 | 13.7 | 18.3 |
| send game message | 50 | 5,273 | 78,330 | 0 | 9.0 | 14.0 | 19.2 |
| mix of all | 50 | 683 | 10,306 | 526 | 14.5 | 459.1 | 610.7 |
| browse games | 80 | 3,973 | 58,772 | 0 | 17.8 | 37.3 | 61.1 |
| find people | 80 | 113 | 1,708 | 0 | 716.2 | 1,119.9 | 1,323.9 |
| swipe | 80 | 4,165 | 61,535 | 0 | 17.6 | 29.8 | 51.1 |
| join a game | 80 | 3,931 | 58,000 | 57,772 | 18.6 | 34.7 | 47.1 |
| send message | 80 | 5,775 | 85,443 | 0 | 13.4 | 20.0 | 26.9 |
| send game message | 80 | 5,715 | 84,584 | 0 | 13.6 | 19.8 | 28.1 |
| mix of all | 80 | 745 | 11,262 | 572 | 17.2 | 668.6 | 815.8 |

The rules held in every run: no game over capacity, no match that is not two likes, no message stored twice.
The same rules are proven separately, with exact counts, by the scripts in `supabase/tests/concurrency/`.

100 clients could not be run: the local database allows 100 connections in all, and `pgbench` needs its own.
The script reports a run like that as "did not run" instead of printing zeros.

## What it found

**Finding the next people to swipe on is the one slow call.** Everything else takes a few milliseconds and
scales with the number of clients. `swipe_candidates` costs about 17 ms of work per call at 2,000 people,
because it scores everyone and keeps the best 20, and it tops out near 110 calls a second however many
clients ask. Under load its latency is the queue in front of it, which is why the mix shows a p95 of
several hundred milliseconds while its median stays at a few.

The first measurement, before any change, had it at 160 ms (p50, 10 clients) and 63 calls a second.

**A first fix, kept.** The function built each person's list of sports as JSON for everyone in the table and
then kept 20, and it looked up each person's sports one by one. It now scores everyone in one pass over the
sports and builds the JSON only for the 20 it returns (`20261111080000_swipe_candidates_faster.sql`). The
result is identical: the 12 existing tests pass unchanged, and a comparison on 80 random users with random
sports, some with none and some already swiped, gave the same score list for every one. Measured one client
at a time, alternating the two versions on the same data:

| version | p50 | p95 | calls per second |
|---|---:|---:|---:|
| before | 25.2 to 25.9 ms | 31.8 to 34.5 ms | 37 |
| after | 17.2 to 17.6 ms | 21.1 to 23.2 ms | 55 |

About a third faster. That is not a different order of magnitude, and it should not be presented as one.

**What it means for real use.** The app asks for a page of 20 people and the person swipes through it, so a
call is made about once a minute per active person. At 110 calls a second that is roughly 6,000 people each
asking once a minute, on this laptop, with 2,000 people in the table. The cost grows with the number of
people, so 20,000 people would be about ten times slower per call.

**The next step if it ever matters.** Do not score everyone. Start from the people who share a sport (the
`profile_sports_sport_level_idx` index serves that), or keep a score per pair that is refreshed when a
profile changes. Either changes what the function does, so it needs its own decision.

## Limits

- Synthetic users, one machine, the database only. The numbers show relative cost and where the system bends,
  not what a production server would do.
- The users behave randomly. Real people swipe in streaks, join popular games together and read their
  matches' chats, so real contention is lumpier than this.
- Realtime delivery, Edge Functions and Storage are not part of this run.
- Run it again after any change to the functions in the table:

  ```bash
  supabase/tests/load/load.sh
  USERS=5000 GAMES=500 CLIENTS="10 50" DURATION=20 supabase/tests/load/load.sh
  ONLY='find|mix' supabase/tests/load/load.sh
  ```
