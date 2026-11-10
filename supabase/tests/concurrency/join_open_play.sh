#!/usr/bin/env bash
# Races many users for the slots of one open play and checks that it is never
# overbooked. Needs a running local stack (supabase start) and psql.
#
#   supabase/tests/concurrency/join_open_play.sh [function_name]
#
# CONTENDERS (default 60) users each call the function once, all released at
# the same moment. MAX_PLAYERS (default 10) includes the host, so exactly
# MAX_PLAYERS - 1 joins may succeed and the rest must fail with OP001.
set -euo pipefail

DB_URL=${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}

# These scripts create and delete thousands of test users. Run them against a local
# database only; a DB_URL left over in your shell from another project must not be used.
case "$DB_URL" in
  *@127.0.0.1:* | *@localhost:* | *@\[::1\]:*) ;;
  *) echo "Refusing to run: DB_URL points at ${DB_URL##*@}, not a local database." >&2; exit 2 ;;
esac
FN=${1:-join_open_play}
CONTENDERS=${CONTENDERS:-60}
MAX_PLAYERS=${MAX_PLAYERS:-10}
BARRIER=7351   # advisory lock key used as a starting gun

q() { psql "$DB_URL" -X -q -At -v ON_ERROR_STOP=1 "$@"; }

work=$(mktemp -d)
# Killing the client is not enough: the server keeps sleeping (and holding the
# lock) until the backend is terminated.
release_barrier() {
  q -c "select pg_terminate_backend(pid) from pg_stat_activity where query like '%pg_sleep(600)%' and pid <> pg_backend_pid()" >/dev/null 2>&1 || true
}
cleanup() {
  release_barrier
  q -c "delete from auth.users where email like 'race-%@sportify.test'" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

cleanup_old() { q -c "delete from auth.users where email like 'race-%@sportify.test'" >/dev/null; }
cleanup_old

# One host and CONTENDERS joiners, each with a profile.
q -c "
  insert into auth.users (id, email)
  select gen_random_uuid(), 'race-' || i || '@sportify.test' from generate_series(0, $CONTENDERS) i;
  insert into public.profiles (id, username, display_name)
  select id, 'race_' || substr(email, 6, strpos(email, '@') - 6), 'Race'
  from auth.users where email like 'race-%@sportify.test';" >/dev/null

game=$(q -c "
  with host as (select id from auth.users where email = 'race-0@sportify.test')
  insert into public.open_plays (host_id, sport_slug, title, starts_at, venue_name, max_players)
  select id, 'badminton', 'Race', now() + interval '1 day', 'GOR', $MAX_PLAYERS from host
  returning id;" | head -1)

# Hold the barrier so every contender connects and then blocks on it.
psql "$DB_URL" -X -q -At -c "select pg_advisory_lock($BARRIER); select pg_sleep(600);" >/dev/null 2>&1 &
until [ "$(q -c "select count(*) from pg_locks where locktype = 'advisory' and granted")" -ge 1 ]; do sleep 0.1; done

q -c "select id from auth.users where email like 'race-%@sportify.test' and email <> 'race-0@sportify.test'" > "$work/ids"

i=0
while read -r uid; do
  i=$((i + 1))
  (
    # VERBOSITY=sqlstate prints only the 5-character error code.
    psql "$DB_URL" -X -q -At -v ON_ERROR_STOP=1 -v VERBOSITY=sqlstate >"$work/$i.out" 2>"$work/$i.err" <<SQL || true
select pg_advisory_lock_shared($BARRIER);
set request.jwt.claims = '{"sub":"$uid","role":"authenticated"}';
set role authenticated;
select public.$FN('$game');
SQL
  ) &
done < "$work/ids"

# Fire only when every contender is waiting on the barrier.
for _ in $(seq 1 200); do
  waiting=$(q -c "select count(*) from pg_locks where locktype = 'advisory' and not granted")
  [ "$waiting" -ge "$CONTENDERS" ] && break
  sleep 0.1
done
release_barrier
wait

players=$(q -c "select count(*) from public.open_play_participants where open_play_id = '$game'")
ok=$(grep -L 'ERROR' "$work"/*.err | wc -l | tr -d ' ')
full=$(grep -l 'OP001' "$work"/*.err | wc -l | tr -d ' ')
other=$((CONTENDERS - ok - full))

echo "function=$FN contenders=$CONTENDERS max_players=$MAX_PLAYERS"
echo "joined=$ok full_refusals=$full other_errors=$other participants_in_db=$players"

if [ "$players" -eq "$MAX_PLAYERS" ] && [ "$ok" -eq $((MAX_PLAYERS - 1)) ] && [ "$other" -eq 0 ]; then
  echo "PASS: never overbooked, every slot filled"
else
  echo "FAIL: expected participants=$MAX_PLAYERS joined=$((MAX_PLAYERS - 1)) other_errors=0"
  exit 1
fi
