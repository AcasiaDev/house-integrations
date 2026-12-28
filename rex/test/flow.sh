#!/bin/bash
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp" 2>/dev/null || { sleep 1; rm -rf "$tmp"; }' EXIT
export HOME=$tmp/home FAKE=$tmp/fake REX_HOUSE_HOME=$tmp/state REX_HOUSE_HOUSE=$here/test/stand-in/house REX_HOUSE_REX=$here/test/stand-in/rex
mkdir -p "$HOME"
cli=$here/bin/rex-house

fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { echo "ok $*"; }
fresh() { rm -rf "$FAKE" "$REX_HOUSE_HOME"; mkdir -p "$FAKE"; }
called() { grep -q -- "$2" "$FAKE/$1.calls" 2>/dev/null; }
settle() { for _ in $(seq 1 60); do [ -z "$(ls "$REX_HOUSE_HOME/sessions" 2>/dev/null)" ] && return 0; sleep 0.1; done; return 1; }

fresh
out=$("$cli" new api-fix --environment team --size large --json 2>"$tmp/err") || fail "new: $(cat "$tmp/err")"
[ "$(jq -r '"\(.name) \(.house) \(.session_id) \(.host)"' <<<"$out")" = "api-fix 247-maple-st s1 api-fix.rex-house" ] || fail "new answered $out"
called house 'start --json --idle 15m --environment team --size large' || fail "start flags: $(cat "$FAKE/house.calls")"
grep -q '^api-fix.rex-house ssh-ed25519 ' "$REX_HOUSE_HOME/known_hosts" || fail "host key"
called rex '"shell","api-fix"' || fail "the tab does not run the shell over ssh"
ok "new, with a tab over ssh on an older Rex"
"$cli" new api-fix >/dev/null 2>&1 && fail "a name was used twice"
ok "a name is used once"

"$cli" stop api-fix >/dev/null || fail stop
"$cli" connect api-fix.rex-house 2>&1 | grep -q 'is asleep' || fail "a sleeping house was connected to"
[ "$("$cli" list --json | jq -r '.sessions[0].state')" = stopped ] || fail "list state"
"$cli" open api-fix >/dev/null 2>&1 || fail open
called house 'resume 247-maple-st --idle 15m' || fail "resume"
ok "stop, list, open"

touch "$FAKE/idle"
"$cli" connect api-fix.rex-house </dev/null >/dev/null 2>&1
[ $? = 75 ] || fail "idle status"
called house 'extend 247-maple-st --idle 5m' || fail "the idle house was not left to House to stop"
"$cli" connect api-fix.rex-house 2>&1 | grep -q 'is asleep' || fail "connected again by itself"
rm "$FAKE/idle"
"$cli" open api-fix >/dev/null 2>&1
called house 'extend 247-maple-st --idle 15m' || fail "the idle time was not set back"
ok "a quiet house is left to stop, and opening it sets its time back"

"$cli" delete api-fix >/dev/null 2>&1 && fail "deleted without --yes"
"$cli" delete api-fix --yes >/dev/null || fail delete
called house 'delete 247-maple-st --yes' && [ ! -f "$FAKE/session" ] && [ -z "$(ls "$REX_HOUSE_HOME/sessions")" ] || fail "delete left something"
grep -q api-fix "$REX_HOUSE_HOME/known_hosts" && fail "host key left"
ok "delete, only with --yes"

fresh
touch "$FAKE/remote-tabs"
"$cli" new web >/dev/null 2>&1 || fail "new with remote tabs"
called rex '"host":"h1"' || fail "the tab is not on the house: $(cat "$FAKE/rex.calls")"
called rex 'ssh://web.rex-house/run/user/1000/rex/server.sock' || fail "host address"
ok "new, with a tab on the house's Rex server"

fresh
touch "$FAKE/no-start"
"$cli" new nope 2>&1 | grep -q 'you have no hours left' || fail "the reason House gave is lost"
settle || fail "a refused start left $(ls "$REX_HOUSE_HOME/sessions")"
ok "a refused start says why and leaves nothing"

fresh
touch "$FAKE/no-setup"
"$cli" new nope 2>&1 | grep -q 'Rex did not start in the house' || fail "the reason the house gave is lost"
settle || fail "a failed setup left $(ls "$REX_HOUSE_HOME/sessions")"
called house 'delete 247-maple-st --yes' || fail "a failed setup left its house"
ok "a failed setup deletes the house"

for signal in TERM KILL; do
  fresh
  touch "$FAKE/slow"
  "$cli" new nope >/dev/null 2>&1 &
  sleep 0.7
  kill -$signal $!
  wait $! 2>/dev/null
  settle || fail "a start that got $signal left $(ls "$REX_HOUSE_HOME/sessions")"
  called house 'delete 247-maple-st --yes' || fail "a start that got $signal left its house"
done
ok "a start that is stopped halfway deletes the house"

fresh
echo ready >"$FAKE/state"
"$cli" open 18-cedar-ln >/dev/null 2>&1 || fail "open a house of yours"
[ "$(jq -r '"\(.house) \(.idle)"' "$REX_HOUSE_HOME/sessions/18-cedar-ln.json")" = "18-cedar-ln 30" ] || fail "its idle time is not kept"
ok "open a house made elsewhere"
