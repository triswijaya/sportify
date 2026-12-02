# Architecture

How the pieces fit, and how the three hardest flows work. Decisions and their reasons are in the
[ADRs](adr/0001-stack.md); this page is the map. The diagrams are Mermaid, which GitHub draws.

## The pieces

```mermaid
flowchart LR
  subgraph Phone["Phone (Flutter)"]
    UI["ui/<br/>widgets only"] --> State["state/<br/>Riverpod notifiers"]
    State --> Repo["data/<br/>repositories"]
    Repo --> Local[("Drift (SQLite)<br/>read cache + outbox")]
  end

  subgraph Supabase["Supabase"]
    Auth["Auth<br/>JWT + refresh"]
    API["PostgREST<br/>tables and RPC"]
    RT["Realtime<br/>row inserts"]
    DB[("Postgres<br/>RLS + SQL functions")]
    EF["Edge Functions<br/>delete account, send push"]
    API --> DB
    RT --> DB
    EF --> DB
  end

  FCM["Firebase Cloud<br/>Messaging"]

  Repo -- "HTTPS, user JWT" --> API
  Repo -- "websocket" --> RT
  Repo -- "sign in, refresh" --> Auth
  Repo -- "HTTPS, user JWT" --> EF
  EF --> FCM --> Phone
```

- **One direction only.** A widget calls a notifier, a notifier calls a repository, a repository calls the server or
  the local database. A widget never touches the network, and a repository never touches a widget.
- **The server decides.** Matching, joining a game, sending a message and finding candidates are SQL functions behind
  row level security. The phone shows the result optimistically and then agrees with the server.
- **No privileged key on the phone.** The app holds the publishable key and the person's own JWT. The service key
  exists only inside the Edge Functions' environment.

## Two people swipe right at the same moment

Both requests write the **same row** (one row per pair, smaller id first), in one statement. The second one waits for
the first and then sees its choice, so exactly one of them learns that it is a match. See
[ADR 0004](adr/0004-swipes.md).

```mermaid
sequenceDiagram
  participant A as Person A (phone)
  participant B as Person B (phone)
  participant DB as swipe() in Postgres

  A->>DB: swipe(B, like)
  B->>DB: swipe(A, like)
  Note over DB: one row for the pair (low, high)
  DB-->>A: INSERT ... ON CONFLICT DO UPDATE<br/>stores low_choice = like, matched = false
  Note over DB: B's statement waits for A's row to commit
  DB-->>B: updates the same row, sees A's like<br/>sets matched_at, returns true
  A-->>A: no match yet
  B-->>B: "It's a match"
  Note over A,B: a retry returns the same answer:<br/>the first choice is final
```

## Many people tap Join on the last slot

`join_open_play()` takes a lock on the game row and counts participants while holding it. There is no stored counter
to go stale. See [ADR 0003](adr/0003-open-play.md).

```mermaid
sequenceDiagram
  participant P1 as Person 1
  participant P2 as Person 2
  participant DB as join_open_play()

  P1->>DB: join (1 slot left)
  P2->>DB: join (1 slot left)
  DB->>DB: lock game row (FOR NO KEY UPDATE) for P1
  Note over DB: P2 waits for the lock
  DB->>DB: count = max_players - 1, insert P1
  DB-->>P1: joined
  DB->>DB: lock released, P2 gets it and counts again
  DB-->>P2: game is full
```

## A message written with no connection

The message is saved on the phone **before** the server is asked, carries an id made on the phone, and is sent in
order. If the answer is lost, the retry stores it once, not twice.

```mermaid
sequenceDiagram
  participant UI as Chat screen
  participant OB as Outbox (Drift)
  participant S as send_message() on the server

  UI->>UI: show the message as "sending"
  UI->>OB: save (client id, body, time)
  OB->>S: send with the client id
  S--xOB: no connection
  OB-->>UI: show "waiting"
  Note over OB: retries with a growing delay.<br/>Later messages wait behind this one,<br/>so none overtakes it.
  OB->>S: send again, same client id
  S-->>OB: stored once (a duplicate client id returns the first row)
  OB-->>UI: show "sent"
  OB->>OB: remove from the outbox
  Note over OB,S: a refusal by the rules (not matched, too long)<br/>is shown as failed and is not retried
```

The same outbox serves direct chats and game chats; the entry's `otherId` is a person or, with the `game:` prefix, a
game.

## Where to look

| Question | File |
|---|---|
| How is a feature laid out? | `app/lib/features/<name>/{ui,state,data}` |
| Where do the rules live? | `supabase/migrations/` (one file per change) |
| Where is each rule tested? | `supabase/tests/database/` and `supabase/tests/concurrency/` |
| How are users kept apart? | [security notes](security.md) and `security_guard.test.sql` |
| What happens under load? | [load report](load-report.md) |
