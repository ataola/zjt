#!/usr/bin/env bash
# zjt demo — run the core workflow in a throwaway sandbox.
#
# Creates a temporary config/state/data directory, runs init → agent → lease →
# task → checkpoint → status, then removes everything. No network, no tmux,
# never touches your real configuration.
#
# Usage: bash scripts/demo.sh [--keep]
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
Z="$root/bin/zjt"
keep=0
[ "${1:-}" = "--keep" ] && keep=1

tmp=$(mktemp -d "${TMPDIR:-/tmp}/zjt-demo.XXXXXX") || exit 1
export ZJT_CONFIG_DIR="$tmp/config"
export ZJT_STATE_DIR="$tmp/state"
export ZJT_DATA_DIR="$tmp/data"
export ZJT_SESSION="zjt-demo-$$"

cleanup() { [ "$keep" -eq 1 ] || rm -rf "$tmp"; }
trap cleanup EXIT

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  b=$'\033[1m'; c=$'\033[38;5;45m'; d=$'\033[2m'; o=$'\033[0m'
else
  b=''; c=''; d=''; o=''
fi

step() { printf '\n%s%s▶ %s%s\n' "$b" "$c" "$*" "$o"; }
run() { printf '%s$ zjt %s%s\n' "$d" "$*" "$o"; "$Z" "$@"; }

step "init a node (temporary sandbox)"
run init --name demo | sed -n '1,3p'

step "register what we are doing"
run agent start "try zjt for the first time" --id demo-agent

step "claim a write scope"
run lease take repo:demo#src --holder demo-agent

step "create and dispatch a task"
tid=$("$Z" task new --to echo@demo --goal "hello from zjt" | head -1)
printf '%s$ zjt task new --to echo@demo --goal "hello from zjt"%s\n%s\n' "$d" "$o" "$tid"
printf '%s$ zjt task send %s%s\n' "$d" "$tid" "$o"
"$Z" task send "$tid" >/dev/null 2>&1 && printf 'ok: %s done\n' "$tid"

step "leave a checkpoint for the next session"
cid=$("$Z" ckpt new "demo checkpoint" | head -1); printf '%s$ zjt ckpt new "demo checkpoint"%s\n%s\n' "$d" "$o" "$cid"

step "where things stand"
"$Z" agent status
"$Z" task list
"$Z" lease status

printf '\n%sSandbox: %s%s\n' "$d" "$tmp" "$o"
if [ "$keep" -eq 1 ]; then
  printf '%sKept. Explore with: ZJT_CONFIG_DIR=%s/config ZJT_STATE_DIR=%s/state ZJT_DATA_DIR=%s/data zjt agent status%s\n' \
    "$d" "$tmp" "$tmp" "$tmp" "$o"
else
  printf '%sRemoved on exit. Re-run with --keep to inspect it.%s\n' "$d" "$o"
fi