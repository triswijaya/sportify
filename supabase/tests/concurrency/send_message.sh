#!/usr/bin/env bash
# Checks the two promises of send_message() under many connections at once.
# Needs a running local stack (supabase start), psql and pgbench.
#
#   supabase/tests/concurrency/send_message.sh [function_name]
#
# 1. A retried send is stored once. CLIENTS connections send the same message with
#    the same client_id at the same moment, as a phone does when a request is
#    repeated after a dropped connection. Exactly one row may exist, and no call
#    may fail.
# 2. Different messages are all stored, each with its own seq. The same CLIENTS
#    connections send many messages with different client_ids.
set -euo pipefail

DB_URL=${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}

# These scripts create and delete test users. Run them against a local database
# only; a DB_URL left over in your shell from another project must not be used.
case "$DB_URL" in
  *@127.0.0.1:* | *@localhost:* | *@\[::1\]:*) ;;
  *) echo "Refusing to run: DB_URL points at ${DB_URL##*@}, not a local database." >&2; exit 2 ;;
esac
FN=${1:-send_message}
CLIENTS=${CLIENTS:-40}
EACH=${EACH:-10}   # messages per connection in part 2

q() { psql "$DB_URL" -X -q -At -v ON_ERROR_STOP=1 "$@"; }

work=$(mktemp -d)
clean_db() { q -c "delete from auth.users where email like 'racechat-%@sportify.test'" >/dev/null 2>&1 || true; }
trap 'clean_db; rm -rf "$work"' EXIT
clean_db

# Two people who matched.
ids=$(q -c "insert into auth.users (id, email)
            values (gen_random_uuid(), 'racechat-a@sportify.test'), (gen_random_uuid(), 'racechat-b@sportify.test')
            returning id")
a=$(echo "$ids" | sed -n 1p)
b=$(echo "$ids" | sed -n 2p)
q -c "insert into public.profiles (id, username, display_name)
      select id, 'racechat_' || substr(id::text, 1, 6), 'Race' from auth.users where email like 'racechat-%@sportify.test'" >/dev/null
q -c "insert into public.swipes (user_low, user_high, low_choice, high_choice, matched_at)
      values (least('$a'::uuid, '$b'::uuid), greatest('$a'::uuid, '$b'::uuid), 'like', 'like', now());" >/dev/null

same_id=$(q -c "select gen_random_uuid()")

# Part 1: the same send, again and again, from every connection.
cat > "$work/same.sql" <<SQL
SET request.jwt.claims = '{"sub":"$a","role":"authenticated"}';
SELECT id FROM public.$FN('$b', 'the same message', '$same_id');
SQL
bench1=$(pgbench "$DB_URL" -n -c "$CLIENTS" -j 4 -t 5 -f "$work/same.sql" 2>&1 || true)
failed1=$(echo "$bench1" | sed -n 's/^number of failed transactions: \([0-9]*\).*/\1/p' | head -1)
aborted1=$(echo "$bench1" | grep -c 'aborted' || true)
stored1=$(q -c "select count(*) from public.messages where sender_id = '$a' and client_id = '$same_id'")

# Part 2: many different messages, from the same connections.
cat > "$work/different.sql" <<SQL
SET request.jwt.claims = '{"sub":"$a","role":"authenticated"}';
SELECT id FROM public.$FN('$b', 'a different message', gen_random_uuid());
SQL
bench2=$(pgbench "$DB_URL" -n -c "$CLIENTS" -j 4 -t "$EACH" -f "$work/different.sql" 2>&1 || true)
failed2=$(echo "$bench2" | sed -n 's/^number of failed transactions: \([0-9]*\).*/\1/p' | head -1)
expected2=$((CLIENTS * EACH))
read -r stored2 distinct_seq < <(q -F ' ' -c "select count(*), count(distinct seq) from public.messages where sender_id = '$a' and body = 'a different message'")

echo "function=$FN connections=$CLIENTS"
echo "part 1 (same client_id): stored=$stored1 (expected 1) failed_calls=${failed1:-?} aborted_clients=$aborted1"
echo "part 2 (different ids):  stored=$stored2 (expected $expected2) distinct_seq=$distinct_seq failed_calls=${failed2:-?}"

if [ "$stored1" -eq 1 ] && [ "${failed1:-1}" -eq 0 ] && [ "$aborted1" -eq 0 ] \
   && [ "$stored2" -eq "$expected2" ] && [ "$distinct_seq" -eq "$expected2" ] && [ "${failed2:-1}" -eq 0 ]; then
  echo "PASS: a retried send is stored once, and every different message is stored"
else
  echo "FAIL"
  exit 1
fi
