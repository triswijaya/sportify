#!/usr/bin/env bash
# Calls the real delete-account function on the local stack and checks what it deletes.
# Needs `supabase start` and `supabase functions serve delete-account` to be running, plus
# curl, psql and python3.
#
#   supabase/tests/functions/delete_account.sh
set -euo pipefail

DB_URL=${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}
API_URL=${API_URL:-http://127.0.0.1:54321}
KEY_FILE=${KEY_FILE:-$(dirname "$0")/../../../app/env/dev.json}

# This script creates and deletes users. Run it against a local stack only.
case "$DB_URL$API_URL" in
  *@127.0.0.1:*http://127.0.0.1:* | *@localhost:*http://localhost:*) ;;
  *) echo "Refusing to run: point DB_URL and API_URL at a local stack." >&2; exit 2 ;;
esac

q() { psql "$DB_URL" -X -q -At -v ON_ERROR_STOP=1 "$@"; }
KEY=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["SUPABASE_PUBLISHABLE_KEY"])' "$KEY_FILE")
FN="$API_URL/functions/v1/delete-account"

cleanup() { q -c "delete from auth.users where email like 'del-%@sportify.test'" >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

fail=0
check() { # check <description> <expected> <actual>
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (expected $2, got $3)"; fail=1; fi
}

signup() { # signup <name>  -> prints "<id> <token>"
  curl -sS "$API_URL/auth/v1/signup" -H "apikey: $KEY" -H 'Content-Type: application/json' \
    -d "{\"email\":\"del-$1@sportify.test\",\"password\":\"Delete-test-123\"}" |
    python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["user"]["id"], d["access_token"])'
}
status() { curl -sS -o /dev/null -w '%{http_code}' "$@"; }
count() { q -c "select count(*) from $1"; }

read -r A_ID A_TOKEN < <(signup a)
read -r B_ID B_TOKEN < <(signup b)

q <<SQL
insert into public.profiles (id, username, display_name) values
  ('$A_ID', 'del_a', 'A'), ('$B_ID', 'del_b', 'B');
insert into public.open_plays (host_id, sport_slug, title, starts_at, venue_name, max_players)
  values ('$A_ID', (select slug from public.sports where is_active limit 1), 'A hosts', now() + interval '1 day', 'Court', 4),
         ('$B_ID', (select slug from public.sports where is_active limit 1), 'B hosts', now() + interval '1 day', 'Court', 4);
SQL

check "no token is refused"          401 "$(status -X POST "$FN" -H "apikey: $KEY")"
check "a made-up token is refused"   401 "$(status -X POST "$FN" -H "apikey: $KEY" -H 'Authorization: Bearer not.a.token')"
check "GET is not allowed"           405 "$(status -X GET "$FN" -H "apikey: $KEY" -H "Authorization: Bearer $A_TOKEN")"
check "nothing was deleted by those" 2 "$(count "public.profiles where username in ('del_a','del_b')")"

# A asks to delete B by putting B's id in the body: only A may go.
check "A deletes their account (a body naming B changes nothing)" 200 \
  "$(status -X POST "$FN" -H "apikey: $KEY" -H "Authorization: Bearer $A_TOKEN" -H 'Content-Type: application/json' \
      -d "{\"user_id\":\"$B_ID\",\"id\":\"$B_ID\"}")"

check "A's login is gone"                 0 "$(count "auth.users where id = '$A_ID'")"
check "A's profile is gone"               0 "$(count "public.profiles where id = '$A_ID'")"
check "A's hosted game is gone"           0 "$(count "public.open_plays where host_id = '$A_ID'")"
check "B's login is still there"          1 "$(count "auth.users where id = '$B_ID'")"
check "B's profile is still there"        1 "$(count "public.profiles where id = '$B_ID'")"
check "B's hosted game is still there"    1 "$(count "public.open_plays where host_id = '$B_ID'")"
check "A's token no longer works"       401 "$(status -X POST "$FN" -H "apikey: $KEY" -H "Authorization: Bearer $A_TOKEN")"

[ "$fail" = 0 ] && echo "all checks passed" || { echo "some checks failed"; exit 1; }
