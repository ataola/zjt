#!/usr/bin/env bash
# zjt orchestration demo — a lead agent dispatches work to two fake workers.
#
# No model keys, no network, no tmux. Everything runs in a throwaway sandbox with
# shell-script adapters, so you can see the mechanics: lease, dispatch, wait,
# failure handling, checkpoint, status and the optional dashboard.
#
# Usage: bash scripts/orchestrate-demo.sh [--keep]
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
Z="$root/bin/zjt"
keep=0
pace=0
for a in "$@"; do
  [ "$a" = "--keep" ] && keep=1
  [ "$a" = "--pace" ] && pace=1
done

tmp=$(mktemp -d "${TMPDIR:-/tmp}/zjt-orchestrate.XXXXXX") || exit 1
export ZJT_CONFIG_DIR="$tmp/config"
export ZJT_STATE_DIR="$tmp/state"
export ZJT_DATA_DIR="$tmp/data"
export ZJT_SESSION="zjt-orchestrate-$$"

cleanup() { [ "$keep" -eq 1 ] || rm -rf "$tmp"; }
trap cleanup EXIT

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  b=$'\033[1m'; c=$'\033[38;5;45m'; d=$'\033[2m'; o=$'\033[0m'
else
  b=''; c=''; d=''; o=''
fi
step() {
  printf '\n%s%s▶ %s%s\n' "$b" "$c" "$*" "$o"
  [ "$pace" -eq 1 ] && sleep 0.45
}

# Fake CLIs: plain shell scripts, so the demo needs no model provider.
cat >"$tmp/worker-ok.sh" <<'SH'
#!/bin/sh
printf 'worker ok: %s\n' "$1"
SH
cat >"$tmp/worker-fail.sh" <<'SH'
#!/bin/sh
printf 'worker failed on: %s\n' "$1"
exit 1
SH
chmod +x "$tmp/worker-ok.sh" "$tmp/worker-fail.sh"

mkdir -p "$ZJT_CONFIG_DIR/adapters"
cat >"$ZJT_CONFIG_DIR/adapters/w-review.conf" <<EOF
name = w-review
binary = $tmp/worker-ok.sh
detect = test -x $tmp/worker-ok.sh
oneshot.args = {prompt}
trust = untrusted
EOF
cat >"$ZJT_CONFIG_DIR/adapters/w-tests.conf" <<EOF
name = w-tests
binary = $tmp/worker-ok.sh
detect = test -x $tmp/worker-ok.sh
oneshot.args = {prompt}
trust = untrusted
EOF
cat >"$ZJT_CONFIG_DIR/adapters/w-broken.conf" <<EOF
name = w-broken
binary = $tmp/worker-fail.sh
detect = test -x $tmp/worker-fail.sh
oneshot.args = {prompt}
trust = untrusted
EOF

"$Z" init --name demo-node >/dev/null

step "1/7 the lead registers and claims the write scope"
printf '%s$ zjt agent start "ship the auth change" --id lead%s\n' "$d" "$o"
"$Z" agent start "ship the auth change" --id lead --scope repo:demo#src >/dev/null
printf '%s$ zjt lease take repo:demo#src --holder lead%s\n' "$d" "$o"
"$Z" lease take repo:demo#src --holder lead --ttl 900 | sed 's/^/  /'
printf '%s$ zjt lease take repo:demo#src --holder other   # expected to fail%s\n' "$d" "$o"
"$Z" lease take repo:demo#src --holder other --ttl 60 >/dev/null 2>&1
printf '  exit %s (the second holder is denied)\n' "$?"

step "2/7 dispatch a review to worker w-review"
rid=$("$Z" task new --to w-review@demo-node --goal "review src/auth for races" --scope repo:demo#src | head -1)
printf '%s$ zjt task send %s%s\n' "$d" "$rid" "$o"
"$Z" task send "$rid" >/dev/null && printf '  ok: %s done\n' "$rid"
"$Z" task wait "$rid" --timeout 5 --interval 1 >/dev/null && printf '  wait: done\n'

step "3/7 dispatch tests to worker w-tests"
tid=$("$Z" task new --to w-tests@demo-node --goal "run the test suite" | head -1)
printf '%s$ zjt task send %s%s\n' "$d" "$tid" "$o"
"$Z" task send "$tid" >/dev/null && printf '  ok: %s done\n' "$tid"
"$Z" task wait "$tid" --timeout 5 --interval 1 >/dev/null && printf '  wait: done\n'

step "4/7 a failing worker is reported, not hidden"
bid=$("$Z" task new --to w-broken@demo-node --goal "lint the diff" | head -1)
printf '%s$ zjt task send %s%s\n' "$d" "$bid" "$o"
"$Z" task send "$bid" >/dev/null 2>&1
printf '  send: exit %s\n' "$?"
"$Z" task wait "$bid" --timeout 5 --interval 1 >/dev/null 2>&1
printf '  wait: exit %s (1 = failed)\n' "$?"

step "5/7 leave a checkpoint for the next session"
cid=$("$Z" ckpt new "auth change demo" | head -1)
printf '%s$ zjt ckpt new "auth change demo"%s\n  %s\n' "$d" "$o" "$cid"

printf '%s$ zjt agent done "demo finished" --id lead%s\n' "$d" "$o"
"$Z" agent "done" "demo finished" --id lead >/dev/null

step "6/7 where things stand"
"$Z" task list
"$Z" agent status
"$Z" lease status

step "7/7 optional dashboard"
if command -v python3 >/dev/null 2>&1; then
  ZJT_EXTRA_PATH="$root/extensions/dashboard" "$Z" dashboard --out "$tmp/dashboard.html" >/dev/null 2>&1
  if [ -f "$tmp/dashboard.html" ]; then
    cp "$tmp/dashboard.html" "${TMPDIR:-/tmp}/zjt-orchestration-demo.html"
    printf '  dashboard: %s\n' "${TMPDIR:-/tmp}/zjt-orchestration-demo.html"
  else
    printf '  dashboard skipped (extension failed)\n'
  fi
else
  printf '  dashboard skipped (python3 not installed)\n'
fi

printf '\n%sSandbox: %s%s\n' "$d" "$tmp" "$o"
if [ "$keep" -eq 1 ]; then
  printf '%sKept. Explore with: ZJT_CONFIG_DIR=%s/config ZJT_STATE_DIR=%s/state ZJT_DATA_DIR=%s/data zjt task list%s\n' \
    "$d" "$tmp" "$tmp" "$tmp" "$o"
else
  printf '%sRemoved on exit. Re-run with --keep to inspect the event files.%s\n' "$d" "$o"
fi