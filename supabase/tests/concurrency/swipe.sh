#!/usr/bin/env bash
# Many pairs of users swipe on each other at the same time, with retries.
# Checks that no match is lost, none appears by mistake, and no pair has two rows.
# Needs a running local stack (supabase start), psql and pgbench.
#
#   supabase/tests/concurrency/swipe.sh [function_name]
#
# Per pair, four swipes run in this order from a shared queue, each popped by
# whichever of the CLIENTS connections is free, so both sides of a pair usually
# run at the same moment:
#   A likes B, B answers, A repeats (a retry), B repeats (a retry).
# Every 10th pair is one-sided: B passes (and retries the pass), so that pair
# must never become a match. Changing one's mind is covered by the pgTAP suite;
# it cannot be raced here because one user's swipes arrive in order.
set -euo pipefail

DB_URL=${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}

# These scripts create and delete thousands of test users. Run them against a local
# database only; a DB_URL left over in your shell from another project must not be used.
case "$DB_URL" in
  *@127.0.0.1:* | *@localhost:* | *@\[::1\]:*) ;;
  *) echo "Refusing to run: DB_URL points at ${DB_URL##*@}, not a local database." >&2; exit 2 ;;
esac
FN=${1:-swipe}
PAIRS=${PAIRS:-1000}
CLIENTS=${CLIENTS:-40}

q() { psql "$DB_URL" -X -q -At -v ON_ERROR_STOP=1 "$@"; }

work=$(mktemp -d)
clean_db() {
  q -c "drop schema if exists race cascade;
        delete from auth.users where email like 'raceswipe-%@sportify.test';" >/dev/null 2>&1 || true
}
trap 'clean_db; rm -rf "$work"' EXIT
clean_db

q >/dev/null <<SQL
insert into auth.users (id, email)
select gen_random_uuid(), 'raceswipe-' || n || '@sportify.test' from generate_series(0, $((2 * PAIRS - 1))) n;

insert into public.profiles (id, username, display_name)
select id, 'rs_' || substr(email, 11, strpos(email, '@') - 11), 'Race'
from auth.users where email like 'raceswipe-%@sportify.test';

create schema race;

create table race.pairs as
with u as (
  select id, substr(email, 11, strpos(email, '@') - 11)::int as n
  from auth.users where email like 'raceswipe-%@sportify.test'
)
select a.n / 2 as pair, a.id as a, b.id as b, (a.n / 2) % 10 = 0 as one_sided
from u a join u b on b.n = a.n + 1
where a.n % 2 = 0;

create table race.tasks (
  id      bigserial primary key,
  swiper  uuid not null,
  target  uuid not null,
  choice  public.swipe_choice not null
);

insert into race.tasks (swiper, target, choice)
select s.swiper, s.target, s.choice
from race.pairs p,
lateral (values
  (1, p.a, p.b, 'like'::public.swipe_choice),
  (2, p.b, p.a, case when p.one_sided then 'pass' else 'like' end::public.swipe_choice),
  (3, p.a, p.b, 'like'::public.swipe_choice),
  (4, p.b, p.a, case when p.one_sided then 'pass' else 'like' end::public.swipe_choice)
) as s(step, swiper, target, choice)
order by p.pair, s.step;

-- Pops one task and runs it as that user. The pop and the swipe share one
-- transaction, so a failed swipe puts its task back (and is reported below).
create function race.run_one(fn text) returns int language plpgsql as \$\$
declare t race.tasks;
begin
  delete from race.tasks
   where id = (select id from race.tasks order by id for update skip locked limit 1)
  returning * into t;
  if t.id is null then return 0; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', t.swiper, 'role', 'authenticated')::text, true);
  execute format('select public.%I(\$1, \$2)', fn) using t.target, t.choice;
  return 1;
end \$\$;
SQL

echo "select race.run_one('$FN');" > "$work/run.sql"
tasks=$((4 * PAIRS))

echo "function=$FN pairs=$PAIRS clients=$CLIENTS swipes=$tasks"
pgbench "$DB_URL" -n -c "$CLIENTS" -j 4 -t $((tasks / CLIENTS)) -f "$work/run.sql" >"$work/bench.out" 2>&1 || true
grep -E 'tps =|failed|aborted' "$work/bench.out" | head -5 || true

read -r left lost false_matches missing rows < <(q -F ' ' -c "
  select (select count(*) from race.tasks),
         count(*) filter (where not p.one_sided and s.matched_at is null),
         count(*) filter (where p.one_sided and s.matched_at is not null),
         count(*) filter (where s.user_low is null),
         (select count(*) from public.swipes
           where user_low in (select a from race.pairs union select b from race.pairs))
  from race.pairs p
  left join public.swipes s on s.user_low = least(p.a, p.b) and s.user_high = greatest(p.a, p.b);")

echo "unprocessed_swipes=$left lost_matches=$lost false_matches=$false_matches pairs_without_row=$missing rows=$rows (expected $PAIRS)"

if [ "$left" -eq 0 ] && [ "$lost" -eq 0 ] && [ "$false_matches" -eq 0 ] && [ "$missing" -eq 0 ] && [ "$rows" -eq "$PAIRS" ]; then
  echo "PASS: 0 lost matches, 0 false matches, 0 duplicate pairs"
else
  echo "FAIL"
  exit 1
fi
