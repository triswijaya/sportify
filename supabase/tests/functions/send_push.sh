#!/usr/bin/env bash
# Calls the real send-push function on the local stack, with a fake Google behind it, and checks who
# gets a notification. Needs `supabase start` (with the edge runtime), deno, openssl, curl, psql and
# python3. It starts and stops its own function server and fake FCM.
#
#   supabase/tests/functions/send_push.sh
set -euo pipefail

DB_URL=${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}
API_URL=${API_URL:-http://127.0.0.1:54321}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
KEY_FILE=${KEY_FILE:-$ROOT/app/env/dev.json}
PORT=${PORT:-8099}

# This script creates and deletes users. Run it against a local stack only.
case "$DB_URL$API_URL" in
  *@127.0.0.1:*http://127.0.0.1:* | *@localhost:*http://localhost:*) ;;
  *) echo "Refusing to run: point DB_URL and API_URL at a local stack." >&2; exit 2 ;;
esac

q() { psql "$DB_URL" -X -q -At -v ON_ERROR_STOP=1 "$@"; }
KEY=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["SUPABASE_PUBLISHABLE_KEY"])' "$KEY_FILE")
FN="$API_URL/functions/v1/send-push"

work=$(mktemp -d)
pids=()
cleanup() {
  for p in "${pids[@]:-}"; do [ -n "$p" ] && kill "$p" 2>/dev/null || true; done
  # The function server runs inside a subshell: stop it by its own command line.
  pkill -f "supabase functions serve --env-file $work/env" 2>/dev/null || true
  q -c "delete from auth.users where email like 'push-%@sportify.test'" >/dev/null 2>&1 || true
  q -c "delete from public.push_log" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

# A throwaway Google key, and the settings that point the function at the fake.
openssl genrsa 2048 2>/dev/null | openssl pkcs8 -topk8 -nocrypt -out "$work/key.pem"
python3 - "$work" "$PORT" <<'PY'
import json, sys
work, port = sys.argv[1], sys.argv[2]
account = {
    "project_id": "demo-project",
    "client_email": "push@demo-project.iam.gserviceaccount.com",
    "private_key": open(f"{work}/key.pem").read(),
    "token_uri": f"http://host.docker.internal:{port}/token",
}
open(f"{work}/env", "w").write(
    "FCM_SERVICE_ACCOUNT=" + json.dumps(account) + "\n" + f"FCM_API_URL=http://host.docker.internal:{port}\n"
)
PY

deno run --allow-net=0.0.0.0 "$HERE/fake_fcm.ts" "$PORT" >"$work/fcm.log" 2>&1 &
pids+=($!)
(cd "$ROOT" && supabase functions serve --env-file "$work/env" >"$work/serve.log" 2>&1) &
pids+=($!)

for _ in $(seq 1 60); do
  [ "$(curl -s -o /dev/null -w '%{http_code}' -X OPTIONS "$FN")" = 204 ] && break
  sleep 1
done

q -c "delete from auth.users where email like 'push-%@sportify.test'" >/dev/null
q -c "delete from public.push_log" >/dev/null

fail=0
check() { # check <description> <expected> <actual>
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (expected $2, got $3)"; fail=1; fi
}

signup() { # signup <name>  -> prints "<id> <token>"
  curl -sS "$API_URL/auth/v1/signup" -H "apikey: $KEY" -H 'Content-Type: application/json' \
    -d "{\"email\":\"push-$1@sportify.test\",\"password\":\"Push-test-123\"}" |
    python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["user"]["id"], d["access_token"])'
}
rpc() { # rpc <jwt> <function> <json body>
  curl -sS "$API_URL/rest/v1/rpc/$2" -H "apikey: $KEY" -H "Authorization: Bearer $1" -H 'Content-Type: application/json' -d "$3"
}
push() { # push <jwt> <kind> <message id>  -> prints "<status> <body>"
  curl -sS -w ' %{http_code}' "$FN" -H "apikey: $KEY" ${1:+-H "Authorization: Bearer $1"} -H 'Content-Type: application/json' \
    -d "$(printf '{"kind":"%s","message_id":"%s"}' "$2" "$3")" | python3 -c 'import sys; t=sys.stdin.read(); b,_,c=t.rpartition(" "); print(c, b)'
}
# Request bodies are built with printf: a literal {a,b} in a command line would be brace-expanded.
game_msg() { rpc "$1" send_game_message "$(printf '{"p_open_play_id":"%s","p_body":"%s","p_client_id":"%s"}' "$GAME" "$2" "$(uuidgen)")"; }
direct_msg() { rpc "$1" send_message "$(printf '{"p_to":"%s","p_body":"%s","p_client_id":"%s"}' "$2" "$3" "$(uuidgen)")"; }
field() { python3 -c "import json,sys; print(json.loads(sys.argv[1])$2)" "$1"; }
fcm_calls() { curl -sS "http://127.0.0.1:$PORT/calls"; }
fcm_count() { python3 -c 'import json,sys; print(len(json.load(sys.stdin)))' < <(fcm_calls); }
fcm_tokens() { python3 -c 'import json,sys; print(" ".join(sorted(c["token"] for c in json.load(sys.stdin))))' < <(fcm_calls); }
fcm_clear() { curl -sS -X DELETE "http://127.0.0.1:$PORT/calls" >/dev/null; }

read -r A_ID A_JWT < <(signup a)
read -r B_ID B_JWT < <(signup b)
read -r C_ID C_JWT < <(signup c)
q <<SQL
insert into public.profiles (id, username, display_name) values
  ('$A_ID', 'push_a', 'Host A'), ('$B_ID', 'push_b', 'Player B'), ('$C_ID', 'push_c', 'Stranger C');
SQL
GAME=$(q -c "insert into public.open_plays (host_id, sport_slug, title, starts_at, venue_name, max_players)
             values ('$A_ID', (select slug from public.sports where is_active limit 1), 'Evening doubles', now() + interval '1 day', 'Court', 4)
             returning id" | head -1)
q -c "insert into public.open_play_participants (open_play_id, profile_id) values ('$GAME', '$B_ID')" >/dev/null

# Devices: the host has one, B has two, C (not in the game) has one.
rpc "$A_JWT" register_device_token '{"p_token":"device-token-of-a-0000000000","p_platform":"android"}' >/dev/null
rpc "$B_JWT" register_device_token '{"p_token":"device-token-of-b1-000000000","p_platform":"android"}' >/dev/null
rpc "$B_JWT" register_device_token '{"p_token":"device-token-of-b2-000000000","p_platform":"android"}' >/dev/null
rpc "$C_JWT" register_device_token '{"p_token":"device-token-of-c-0000000000","p_platform":"android"}' >/dev/null

M1=$(field "$(game_msg "$A_JWT" 'See you at 8')" "['id']")

check "no token is refused" 401 "$(push '' game_message "$M1" | cut -d' ' -f1)"
check "nothing was sent for that" 0 "$(fcm_count)"

# B did not write the message, and C is not in the game: neither can trigger a push for it.
check "another player cannot push someone else's message" 403 "$(push "$B_JWT" game_message "$M1" | cut -d' ' -f1)"
check "a stranger cannot either" 403 "$(push "$C_JWT" game_message "$M1" | cut -d' ' -f1)"
check "still nothing sent" 0 "$(fcm_count)"

out=$(push "$A_JWT" game_message "$M1")
check "the sender triggers the push" 200 "$(echo "$out" | cut -d' ' -f1)"
check "two devices were told" 2 "$(field "${out#* }" "['sent']")"
check "only B's devices got it (not the host's, not the stranger's)" \
  "device-token-of-b1-000000000 device-token-of-b2-000000000" "$(fcm_tokens)"
call=$(fcm_calls)
check "the title is the game" "Evening doubles" "$(field "$call" "[0]['notification']['title']")"
check "the body says who and what" "Host A: See you at 8" "$(field "$call" "[0]['notification']['body']")"
check "the app is told which game" "$GAME" "$(field "$call" "[0]['data']['game_id']")"
check "the call used the access token Google gave" "Bearer fake-access-token" "$(field "$call" "[0]['auth']")"

out=$(push "$A_JWT" game_message "$M1")
check "asking again says it was already done" True "$(field "${out#* }" "['duplicate']")"
check "and nothing more was sent" 2 "$(fcm_count)"

# A device FCM no longer knows is forgotten.
fcm_clear
rpc "$B_JWT" register_device_token '{"p_token":"gone-device-of-b-0000000000","p_platform":"android"}' >/dev/null
M2=$(field "$(game_msg "$A_JWT" 'Bring shuttles')" "['id']")
out=$(push "$A_JWT" game_message "$M2")
check "the live devices were told, the dead one was not" 2 "$(field "${out#* }" "['sent']")"
check "one device was reported gone" 1 "$(field "${out#* }" "['removed']")"
check "and is no longer stored" 0 "$(q -c "select count(*) from public.device_tokens where token = 'gone-device-of-b-0000000000'")"

# A one-to-one message goes to the other person only.
fcm_clear
q -c "insert into public.swipes (user_low, user_high, low_choice, high_choice, matched_at)
      values (least('$A_ID'::uuid, '$B_ID'::uuid), greatest('$A_ID'::uuid, '$B_ID'::uuid), 'like', 'like', now())" >/dev/null
D1=$(field "$(direct_msg "$A_JWT" "$B_ID" 'Hi B')" "['id']")
out=$(push "$A_JWT" direct_message "$D1")
check "a direct message reaches B's devices" 2 "$(field "${out#* }" "['sent']")"
call=$(fcm_calls)
check "its title is the sender's name" "Host A" "$(field "$call" "[0]['notification']['title']")"
check "the app is told who wrote" "$A_ID" "$(field "$call" "[0]['data']['sender_id']")"

[ "$fail" = 0 ] && echo "all checks passed" || { echo "some checks failed"; tail -5 "$work/serve.log"; exit 1; }
