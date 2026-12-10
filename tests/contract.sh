#!/usr/bin/env bash
# Contract tests — the formats in docs/COMPATIBILITY.md must not drift.
#
# These assert the public contracts (event columns, file formats, exit codes,
# JSON shapes) on a throwaway node. They are intentionally separate from
# tests/run.sh: run.sh checks behaviour, this checks the contract.
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
Z="$root/bin/zjt"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/zjt-contract.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

export ZJT_CONFIG_DIR="$tmp/config"
export ZJT_STATE_DIR="$tmp/state"
export ZJT_DATA_DIR="$tmp/data"
export ZJT_SESSION="zjt-contract-$$"
export NO_COLOR=1

pass=0; fail=0
ok() { pass=$((pass+1)); printf 'ok   %s\n' "$*"; }
bad() { fail=$((fail+1)); printf 'FAIL %s\n' "$*"; }
assert() { # <desc> <command...>
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi
}
refute() {
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then bad "$d"; else ok "$d"; fi
}

printf '\n== version and layout ==\n'
"$Z" init --name contract >/dev/null
v=$("$Z" --version | awk '{print $2}')
grep -q "ZJT_VERSION=\"$v\"" "$root/bin/zjt" && ok "version matches ZJT_VERSION ($v)" || bad "version mismatch"
for f in config/node.conf config/layout.conf state/leases data/sync/events data/sync/tasks data/sync/checkpoints; do
  case "$f" in config/*|state/*) p="$tmp/$f" ;; *) p="$tmp/$f" ;; esac
  [ -e "$p" ] && ok "layout: $f" || bad "layout missing: $f"
done
nid=$(grep '^id' "$ZJT_CONFIG_DIR/node.conf" | sed 's/^id[[:space:]]*=[[:space:]]*//')
printf 'id length: %s\n' "${#nid}"

printf '\n== event log ==\n'
"$Z" agent start "contract event" --id c1 >/dev/null
ev=$(find "$ZJT_DATA_DIR/sync/events/$nid" -name '*.tsv' -type f | head -1)
[ -n "$ev" ] && ok "event file under events/<node-id>/" || bad "event file path"
awk -F'\t' 'NF != 7 { exit 1 }' "$ev" && ok "7 columns" || bad "7 columns"
cut -f1 "$ev" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' && ok "UTC ISO timestamp" || bad "timestamp"
awk -F'\t' '$2 !~ /^(start|done|block|note|task\.(new|run|done|failed|queued))$/ { exit 1 }' "$ev" \
  && ok "known event kind" || bad "unknown event kind"

printf '\n== tasks ==\n'
tid=$("$Z" task new --to echo@contract --goal "contract task" | head -1)
tf="$ZJT_DATA_DIR/sync/tasks/$tid.task"
[ -f "$tf" ] && ok "task file exists" || bad "task file missing"
for k in id to from scope goal acceptance state created; do
  grep -q "^$k =" "$tf" && ok "task field: $k" || bad "task field: $k"
done
grep -q '^state = queued' "$tf" && ok "new task is queued" || bad "new task state"
"$Z" task send "$tid" >/dev/null 2>&1
grep -q '^state = done' "$tf" && ok "sent task is done" || bad "sent task state"
grep -q '^finished = ' "$tf" && ok "task finished field" || bad "task finished field"

printf '\n== leases ==\n'
"$Z" lease take repo:contract#src --holder c1 --ttl 60 >/dev/null
lf=$(find "$ZJT_STATE_DIR/leases" -name '*.lease' | head -1)
for k in scope holder taken expiry; do
  grep -q "^$k =" "$lf" && ok "lease field: $k" || bad "lease field: $k"
done
exp=$(grep '^expiry' "$lf" | sed 's/^expiry[[:space:]]*=[[:space:]]*//')
case "$exp" in ''|*[!0-9]*) bad "expiry is epoch seconds" ;; *) ok "expiry is epoch seconds" ;; esac
"$Z" lease take repo:contract#src --holder c2 --ttl 60 >/dev/null 2>&1
[ $? -eq 3 ] && ok "lease denial exits 3" || bad "lease denial exit code"
"$Z" lease free repo:contract#src --holder c1 >/dev/null

printf '\n== checkpoints ==\n'
cid=$("$Z" ckpt new "contract checkpoint" | head -1)
case "$cid" in C-*) ok "checkpoint id C-XXXX" ;; *) bad "checkpoint id" ;; esac
cf="$ZJT_DATA_DIR/sync/checkpoints/$cid.md"
grep -q '^Status: in progress' "$cf" && ok "checkpoint status field" || bad "checkpoint status"
grep -q '^## Next steps' "$cf" && ok "checkpoint sections" || bad "checkpoint sections"
assert "checkpoint lint passes" "$Z" ckpt lint "$cid"
"$Z" ckpt "done" "$cid" >/dev/null
grep -q '^Status: done' "$cf" && ok "checkpoint done status" || bad "checkpoint done status"

printf '\n== rpc protocol ==\n'
out=$(printf 'op=ping\n' | "$Z" rpc serve)
printf '%s\n' "$out" | head -1 | grep -qx 'ok=1' && ok "ping starts with ok=1" || bad "ping reply"
printf 'op=capabilities\n' | "$Z" rpc serve | grep -q 'proto=1' && ok "capabilities includes proto=1" || bad "capabilities proto"
printf 'op=nope\n' | "$Z" rpc serve | head -1 | grep -qx 'ok=0' && ok "unknown op is ok=0" || bad "unknown op reply"

printf '\n== exit codes ==\n'
"$Z" agent >/dev/null 2>&1; [ $? -eq 2 ] && ok "usage error exits 2" || bad "usage exit code"
"$Z" peer add bad no-such-host.invalid >/dev/null
bt=$("$Z" task new --to echo@bad --goal "unreachable" | head -1)
"$Z" task send "$bt" >/dev/null 2>&1; [ $? -eq 4 ] && ok "unreachable peer exits 4" || bad "peer exit code"
"$Z" peer remove bad >/dev/null
qt=$("$Z" task new --to echo@contract --goal "never sent" | head -1)
"$Z" task wait "$qt" --timeout 1 --interval 1 >/dev/null 2>&1; [ $? -eq 124 ] && ok "wait timeout exits 124" || bad "timeout exit code"

printf '\n== json shapes ==\n'
if command -v python3 >/dev/null 2>&1; then
  json_assert() { # <desc> <python expression using d> <command...>
    local d="$1" expr="$2"; shift 2
    local out
    out=$("$@" 2>/dev/null) || true
    if printf '%s' "$out" | python3 -c "import sys,json;d=json.load(sys.stdin);assert $expr" 2>/dev/null; then
      ok "$d"
    else
      bad "$d"
    fi
  }
  json_assert "agent status --json is a list" "isinstance(d,list)" "$Z" agent status --json
  json_assert "task list --json is a list" "isinstance(d,list)" "$Z" task list --json
  json_assert "outbox list --json is a list" "isinstance(d,list)" "$Z" outbox list --json
  json_assert "sync status --json shape" "d.get('initialized') is False or d.get('events') is not None" "$Z" sync status --json
  json_assert "gate --json shape" "d['verdict'] in ('green','yellow','red') and 'io' in d" "$Z" gate --json
  json_assert "doctor --json shape" "isinstance(d['checks'],list) and isinstance(d['failures'],int)" "$Z" doctor --json
else
  printf 'skip python3 missing, JSON shape checks skipped\n'
fi

printf '\nResult: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]