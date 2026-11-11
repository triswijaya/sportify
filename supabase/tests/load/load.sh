#!/usr/bin/env bash
# Synthetic load against the database functions, as the app's users would call them: browse games,
# find people to swipe on, swipe, join a game, send a one-to-one message, send a game message.
# Needs a running local stack (supabase start), psql and pgbench.
#
#   supabase/tests/load/load.sh                 # the default run
#   USERS=5000 GAMES=500 CLIENTS="10 50" DURATION=20 supabase/tests/load/load.sh
#
# Each scenario runs alone, then a mix of all of them runs at each client count. Every transaction
# acts as a different random synthetic user, with the same role and token claims PostgREST sets, so
# row level security applies as it does in the app. It prints a table: throughput, latency
# percentiles and failures. Failures that are expected (a full game answering OP001) are counted
# apart from unexpected ones. At the end it checks that the rules still hold.
#
# What this measures: the database under concurrent use, on this machine. It does not go through the
# HTTP API or the network, and the users are synthetic, so it says nothing about demand.
set -euo pipefail

DB_URL=${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}

# This script creates and deletes thousands of test users. Run it against a local database only.
case "$DB_URL" in
  *@127.0.0.1:* | *@localhost:* | *@\[::1\]:*) ;;
  *) echo "Refusing to run: DB_URL points at ${DB_URL##*@}, not a local database." >&2; exit 2 ;;
esac

USERS=${USERS:-2000}
GAMES=${GAMES:-300}
PAIRS=${PAIRS:-500}
CLIENTS=${CLIENTS:-"10 50 80"}   # the local database allows 100 connections in all
DURATION=${DURATION:-15}
CANDIDATES_FN=${CANDIDATES_FN:-swipe_candidates}   # to compare another version of the function
ONLY=${ONLY:-}   # a pattern on the scenario name, to run just some, for example ONLY='find|mix'

q() { psql "$DB_URL" -X -q -At -v ON_ERROR_STOP=1 "$@"; }

work=$(mktemp -d)
clean_db() {
  q -c "drop schema if exists load cascade;
        delete from auth.users where email like 'load-%@sportify.test';" >/dev/null 2>&1 || true
}
trap 'clean_db; rm -rf "$work"' EXIT
clean_db

echo "Seeding $USERS users, $GAMES games, $PAIRS matches..." >&2
q >/dev/null <<SQL
insert into auth.users (id, email)
select gen_random_uuid(), 'load-' || n || '@sportify.test' from generate_series(0, $USERS - 1) n;

insert into public.profiles (id, username, display_name, bio, goals)
select id, 'load_' || substr(email, 6, strpos(email, '@') - 6), 'Load ' || substr(email, 6, strpos(email, '@') - 6),
       'Synthetic user', array['get_fitter', 'meet_new_people']::public.play_goal[]
from auth.users where email like 'load-%@sportify.test';

-- Two or three sports each, at random levels.
insert into public.profile_sports (profile_id, sport_slug, skill_level)
select p.id, s.slug, (enum_range(null::public.skill_level))[1 + floor(random() * 4)::int]
from public.profiles p
cross join lateral (
  select slug from public.sports where is_active order by random() limit 2 + (random() < 0.5)::int
) s
where p.username like 'load\_%';

create schema load;

-- Runs one statement and records an error instead of raising it: pgbench stops a client that gets an
-- error, and some errors are normal here (a game that filled up answers OP001).
create table load.failures (scenario text, code text);
create function load.attempt(p_sql text, p_scenario text) returns void language plpgsql as \$\$
begin
  execute p_sql;
exception when others then
  insert into load.failures values (p_scenario, sqlstate);
end \$\$;
grant usage on schema load to authenticated;
grant insert on load.failures to authenticated;
grant execute on function load.attempt(text, text) to authenticated;

create table load.users as
  select (row_number() over (order by id) - 1)::int as n, id
  from public.profiles where username like 'load\_%';
create unique index on load.users (n);

-- Games hosted by random synthetic users, a few players in each.
insert into public.open_plays (host_id, sport_slug, title, starts_at, venue_name, max_players)
select u.id, (select slug from public.sports where is_active order by random() limit 1),
       'Load game ' || g, now() + (1 + random() * 13) * interval '1 day', 'Court ' || g,
       4 + floor(random() * 9)::int
from generate_series(1, $GAMES) g
cross join lateral (select id from load.users order by random() limit 1) u;

create table load.games as
  select (row_number() over (order by id) - 1)::int as n, id, host_id from public.open_plays where title like 'Load game %';
create unique index on load.games (n);

-- People who already matched, for messaging.
insert into public.swipes (user_low, user_high, low_choice, high_choice, matched_at)
with r as (select id, row_number() over (order by random()) rn from load.users)
select least(a.id, b.id), greatest(a.id, b.id), 'like', 'like', now()
from r a join r b on b.rn = a.rn + 1
where a.rn % 2 = 1 and a.rn <= $PAIRS * 2;

create table load.pairs as
  select (row_number() over ())::int - 1 as n, low as a, high as b
  from (select user_low as low, user_high as high from public.swipes where matched_at is not null limit $PAIRS) m;
create unique index on load.pairs (n);

analyze public.profiles, public.profile_sports, public.open_plays, public.swipes, load.users, load.games, load.pairs;
SQL
real_games=$(q -c "select count(*) from load.games")
real_pairs=$(q -c "select count(*) from load.pairs")

# ---- the scenarios --------------------------------------------------------------------------
# Every one picks a random user, sets the claims PostgREST would set, switches to the app's role,
# calls one function and switches back.
act() {
  cat <<'ACT'
select set_config('request.jwt.claims', json_build_object('sub', :uid, 'role', 'authenticated')::text, false);
set role authenticated;
ACT
}

cat > "$work/browse.sql" <<SQL
\set n random(0, $USERS - 1)
select quote_literal(id) as uid from load.users where n = :n \gset
$(act)
select count(*) from public.open_plays_upcoming();
reset role;
SQL

cat > "$work/candidates.sql" <<SQL
\set n random(0, $USERS - 1)
select quote_literal(id) as uid from load.users where n = :n \gset
$(act)
select count(*) from public.$CANDIDATES_FN(20);
reset role;
SQL

cat > "$work/swipe.sql" <<SQL
\set n random(0, $USERS - 1)
\set t (:n + 1 + random(0, $USERS - 2)) % $USERS
\set liked random(1, 10)
select quote_literal(id) as uid from load.users where n = :n \gset
select quote_literal(id) as tid from load.users where n = :t \gset
$(act)
select public.swipe(:tid::uuid, (case when :liked <= 7 then 'like' else 'pass' end)::public.swipe_choice);
reset role;
SQL

cat > "$work/join.sql" <<SQL
\set n random(0, $USERS - 1)
\set g random(0, $real_games - 1)
select quote_literal(id) as uid from load.users where n = :n \gset
select quote_literal(id) as gid from load.games where n = :g \gset
$(act)
select load.attempt(format('select public.join_open_play(%L)', :gid), 'join');
reset role;
SQL

cat > "$work/message.sql" <<SQL
\set p random(0, $real_pairs - 1)
select quote_literal(a) as uid, quote_literal(b) as other from load.pairs where n = :p \gset
$(act)
select id from public.send_message(:other::uuid, 'load test message', gen_random_uuid());
reset role;
SQL

cat > "$work/game_message.sql" <<SQL
\set g random(0, $real_games - 1)
select quote_literal(id) as gid, quote_literal(host_id) as uid from load.games where n = :g \gset
$(act)
select id from public.send_game_message(:gid::uuid, 'load test message', gen_random_uuid());
reset role;
SQL

# Names only for the report.
run() { # run <label> <clients> <pgbench -f arguments...>
  local label=$1 clients=$2; shift 2
  if [ -n "$ONLY" ] && ! [[ $label =~ $ONLY ]]; then return; fi
  rm -f "$work"/log.*
  local out
  q -c "truncate load.failures" >/dev/null
  out=$(pgbench "$DB_URL" -n -c "$clients" -j 4 -T "$DURATION" -l --log-prefix="$work/log" "$@" 2>&1 || true)
  local tps ok failed
  if ! echo "$out" | grep -q 'number of transactions actually processed'; then
    printf '| %-22s | %7s | %s |\n' "$label" "$clients" "did not run: $(echo "$out" | grep -m1 -i 'error\|fatal' | cut -c1-90)"
    return
  fi
  [ -n "${LOAD_DEBUG:-}" ] && echo "$out" >&2
  tps=$(echo "$out" | sed -n 's/^tps = \([0-9.]*\) .*/\1/p' | head -1)
  ok=$(echo "$out" | sed -n 's/^number of transactions actually processed: \([0-9]*\).*/\1/p' | head -1)
  failed=$(q -c "select count(*) from load.failures")
  # A client that hit an error nobody expected is stopped by pgbench: say so loudly.
  echo "$out" | grep -q 'aborted' && failed="ABORTED"
  # Percentiles of the latency (the third field, in microseconds) over every logged transaction.
  local pct
  pct=$( (cat "$work"/log.* 2>/dev/null || true) | python3 -c '
import sys
lat = sorted(int(f[2]) for f in (l.split() for l in sys.stdin) if len(f) > 2 and f[2].isdigit())
def p(x): return lat[min(len(lat) - 1, int(len(lat) * x))] / 1000 if lat else 0
print("%.1f %.1f %.1f" % (p(0.5), p(0.95), p(0.99)))')
  printf '| %-22s | %7s | %8.0f | %8s | %6s | %7s | %7s | %7s |\n' "$label" "$clients" "${tps:-0}" "${ok:-0}" "${failed:-0}" ${pct}
}

echo
echo "Latency in milliseconds. Failures are transactions the database answered with an error."
echo "A full game answering OP001 is an expected failure for the join scenario."
echo
printf '| %-22s | %7s | %8s | %8s | %6s | %7s | %7s | %7s |\n' scenario clients tps done failed p50 p95 p99
printf '|%s|%s|%s|%s|%s|%s|%s|%s|\n' "$(printf -- '-%.0s' {1..24})" "$(printf -- '-%.0s' {1..9})" "$(printf -- '-%.0s' {1..10})" "$(printf -- '-%.0s' {1..10})" "$(printf -- '-%.0s' {1..8})" "$(printf -- '-%.0s' {1..9})" "$(printf -- '-%.0s' {1..9})" "$(printf -- '-%.0s' {1..9})"

for c in $CLIENTS; do
  run "browse games"        "$c" -f "$work/browse.sql"
  run "find people"         "$c" -f "$work/candidates.sql"
  run "swipe"               "$c" -f "$work/swipe.sql"
  run "join a game"         "$c" -f "$work/join.sql"
  run "send message"        "$c" -f "$work/message.sql"
  run "send game message"   "$c" -f "$work/game_message.sql"
  run "mix of all"          "$c" -f "$work/browse.sql@50" -f "$work/candidates.sql@15" -f "$work/swipe.sql@15" \
                                 -f "$work/join.sql@5" -f "$work/message.sql@10" -f "$work/game_message.sql@5"
done

# ---- the rules still hold after all that --------------------------------------------------------
echo
over=$(q -c "select count(*) from (select o.id from public.open_plays o
              where (select count(*) from public.open_play_participants p where p.open_play_id = o.id) > o.max_players) x")
bad_matches=$(q -c "select count(*) from public.swipes
                     where (matched_at is not null) <> coalesce(low_choice = 'like' and high_choice = 'like', false)")
dupe_msgs=$(q -c "select count(*) from (select sender_id, client_id from public.messages group by 1, 2 having count(*) > 1) x")
echo "games over capacity:                 $over (must be 0)"
echo "matches that are not both likes:     $bad_matches (must be 0)"
echo "messages stored twice:               $dupe_msgs (must be 0)"
[ "$over" = 0 ] && [ "$bad_matches" = 0 ] && [ "$dupe_msgs" = 0 ] && echo "PASS: every rule held under load" || { echo "FAIL"; exit 1; }
