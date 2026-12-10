#!/usr/bin/env bash
# zjt self-test: runs entirely in a temporary directory; never touches real config or sessions.
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
Z="$root/bin/zjt"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/zjt-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

export ZJT_CONFIG_DIR="$tmp/config"
export ZJT_STATE_DIR="$tmp/state"
export ZJT_DATA_DIR="$tmp/data"
export ZJT_SESSION="zjt-test-$$"
export NO_COLOR=1

pass=0; fail=0
check() { # <description> <command...>
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then pass=$((pass+1)); printf 'ok   %s\n' "$d"
  else fail=$((fail+1)); printf 'FAIL %s\n' "$d"; fi
}
check_fail() { # expects a non-zero exit
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then fail=$((fail+1)); printf 'FAIL %s (should have failed)\n' "$d"
  else pass=$((pass+1)); printf 'ok   %s\n' "$d"; fi
}

printf '\n== init ==\n'
check "init" env ZJT_CONFIG_DIR="$ZJT_CONFIG_DIR" "$Z" init --name testnode
check "doctor" "$Z" doctor

printf '\n== registry ==\n'
check "agent start" "$Z" agent start "self-test run" --id a1
out=$("$Z" agent status); case "$out" in *a1*) pass=$((pass+1)); printf 'ok   agent shows up in status\n';; *) fail=$((fail+1)); printf 'FAIL agent missing from status\n';; esac
grep -q "start" "$ZJT_DATA_DIR/sync/events/"*/*.tsv 2>/dev/null && { pass=$((pass+1)); printf 'ok   event written\n'; } || { fail=$((fail+1)); printf 'FAIL event not written\n'; }

printf '\n== leases ==\n'
check "take" "$Z" lease take repo:demo --holder a1 --ttl 60
check_fail "second holder is denied" "$Z" lease take repo:demo --holder a2 --ttl 60
check "free" "$Z" lease free repo:demo --holder a1
check "take again after free" "$Z" lease take repo:demo --holder a2 --ttl 60

printf '\n== dispatch ==\n'
tid=$("$Z" task new --to echo@testnode --goal "hello world" 2>/dev/null | head -1)
[ -n "$tid" ] && { pass=$((pass+1)); printf 'ok   task created %s\n' "$tid"; } || { fail=$((fail+1)); printf 'FAIL task creation\n'; }
check "send（generic=echo）" "$Z" task send "$tid"
grep -q "state = done" "$ZJT_DATA_DIR/sync/tasks/$tid.task" && { pass=$((pass+1)); printf 'ok   receipt is done\n'; } || { fail=$((fail+1)); printf 'FAIL state is not done\n'; }
grep -q "hello world" "$ZJT_DATA_DIR/sync/tasks/$tid.log" && { pass=$((pass+1)); printf 'ok   output captured\n'; } || { fail=$((fail+1)); printf 'FAIL output not captured\n'; }

printf '\n== task wait ==\n'
tw=$("$Z" task new --to echo@testnode --goal "wait me" | head -1)
"$Z" task send "$tw" >/dev/null 2>&1
"$Z" task wait "$tw" --timeout 10 --interval 1 >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && { pass=$((pass+1)); printf 'ok   wait returns 0 on done\n'; } || { fail=$((fail+1)); printf 'FAIL wait done rc=%s\n' "$rc"; }
mkdir -p "$ZJT_CONFIG_DIR/adapters"
printf 'name = fail\nbinary = false\noneshot.args = {prompt}\ntrust = untrusted\n' >"$ZJT_CONFIG_DIR/adapters/fail.conf"
tf=$("$Z" task new --to fail@testnode --goal "fail please" | head -1)
"$Z" task send "$tf" >/dev/null 2>&1
"$Z" task wait "$tf" --timeout 10 --interval 1 >/dev/null 2>&1; rc=$?
[ "$rc" -eq 1 ] && { pass=$((pass+1)); printf 'ok   wait returns 1 on failure\n'; } || { fail=$((fail+1)); printf 'FAIL wait failed rc=%s\n' "$rc"; }
tq=$("$Z" task new --to echo@testnode --goal "never sent" | head -1)
"$Z" task wait "$tq" --timeout 1 --interval 1 >/dev/null 2>&1; rc=$?
[ "$rc" -eq 124 ] && { pass=$((pass+1)); printf 'ok   wait returns 124 on timeout\n'; } || { fail=$((fail+1)); printf 'FAIL wait timeout rc=%s\n' "$rc"; }

printf '\n== sync repo ==\n'
check "sync init --local" "$Z" sync init --local
[ -d "$ZJT_DATA_DIR/sync/.git" ] && { pass=$((pass+1)); printf 'ok   event repository is git\n'; } || { fail=$((fail+1)); printf 'FAIL event repository not created\n'; }
check "sync status" "$Z" sync status

printf '\n== layout ==\n'
check "layout list" "$Z" layout list
out=$("$Z" layout list); case "$out" in *openclaw*) pass=$((pass+1)); printf 'ok   windows listed\n';; *) fail=$((fail+1)); printf 'FAIL no windows listed\n';; esac

printf '\n== gate and heavy ==\n'
"$Z" gate >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 0 ] || [ "$rc" -eq 3 ]; then pass=$((pass+1)); printf 'ok   gate runs (rc=%s)\n' "$rc"
else fail=$((fail+1)); printf 'FAIL gate rc=%s\n' "$rc"; fi
out=$(ZJT_NO_SYSTEMD=1 "$Z" heavy --force -- echo heavy-ok 2>&1)
case "$out" in *heavy-ok*) pass=$((pass+1)); printf 'ok   heavy ran the command\n';; *) fail=$((fail+1)); printf 'FAIL heavy did not run\n';; esac

printf '\n== checkpoints ==\n'
cid=$("$Z" ckpt new "self-test checkpoint" | head -1)
case "$cid" in C-*) pass=$((pass+1)); printf 'ok   checkpoint created %s\n' "$cid";; *) fail=$((fail+1)); printf 'FAIL bad id: %s\n' "$cid";; esac
"$Z" ckpt show "$cid" | grep -q "Next steps" && { pass=$((pass+1)); printf 'ok   has a Next steps section\n'; } || { fail=$((fail+1)); printf 'FAIL content mismatch\n'; }
check "ckpt lint" "$Z" ckpt lint
"$Z" ckpt list | grep -q "$cid" && { pass=$((pass+1)); printf 'ok   listed\n'; } || { fail=$((fail+1)); printf 'FAIL not listed\n'; }
check "ckpt done" "$Z" ckpt "done" "$cid"
"$Z" ckpt show "$cid" | grep -q "Status: done" && { pass=$((pass+1)); printf 'ok   status updated\n'; } || { fail=$((fail+1)); printf 'FAIL status not updated\n'; }

printf '\n== outbox ==\n'
printf 'peer.bad = no-such-host.invalid\n' >>"$ZJT_CONFIG_DIR/node.conf"
tid2=$("$Z" task new --to echo@bad --goal "queued case" 2>/dev/null | head -1)
"$Z" task send "$tid2" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 4 ] && { pass=$((pass+1)); printf 'ok   unreachable peer returns 4\n'; } || { fail=$((fail+1)); printf 'FAIL returned %s\n' "$rc"; }
"$Z" outbox list | grep -q "$tid2" && { pass=$((pass+1)); printf 'ok   queued\n'; } || { fail=$((fail+1)); printf 'FAIL not queued\n'; }
check "outbox flush (still unreachable, backs off)" "$Z" outbox flush
"$Z" outbox flush >/dev/null 2>&1
grep -q "attempts = 1" "$ZJT_STATE_DIR/run/outbox/$tid2" && { pass=$((pass+1)); printf 'ok   backoff count incremented\n'; } || { fail=$((fail+1)); printf 'FAIL count not incremented\n'; }
check "outbox drop" "$Z" outbox drop "$tid2"

printf '\n== peers ==\n'
check "peer add" "$Z" peer add server user@example.invalid
grep -q "peer.server = user@example.invalid" "$ZJT_CONFIG_DIR/node.conf" && { pass=$((pass+1)); printf 'ok   peer written to node.conf\n'; } || { fail=$((fail+1)); printf 'FAIL peer not written\n'; }
out=$("$Z" peer list --no-probe)
case "$out" in *server*) pass=$((pass+1)); printf 'ok   peer listed\n';; *) fail=$((fail+1)); printf 'FAIL peer missing from list\n';; esac
out=$("$Z" peer list --no-probe --json)
case "$out" in *'"name":"server"'*) pass=$((pass+1)); printf 'ok   peer json\n';; *) fail=$((fail+1)); printf 'FAIL peer json\n';; esac
check_fail "invalid peer name rejected" "$Z" peer add "bad name" x
printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITESTKEY test@demo\n' >"$tmp/testkey.pub"
check "peer add for allow" "$Z" peer add srv user@example.invalid
out=$("$Z" peer allow srv --key "$tmp/testkey.pub")
case "$out" in *'command="zjt rpc serve"'*) pass=$((pass+1)); printf 'ok   allow prints a restricted key line\n';; *) fail=$((fail+1)); printf 'FAIL allow output\n';; esac
printf 'not-a-key\n' >"$tmp/badkey.pub"
check_fail "allow rejects a non-key file" "$Z" peer allow srv --key "$tmp/badkey.pub"
out=$(ZJT_NAME=zs "$Z" peer allow srv --key "$tmp/testkey.pub")
case "$out" in *'command="zs rpc serve"'*) pass=$((pass+1)); printf 'ok   allow follows ZJT_NAME\n';; *) fail=$((fail+1)); printf 'FAIL allow name\n';; esac
out=$(ZJT_NAME=zs ZJT_REMOTE_CMD='custom rpc serve' "$Z" peer allow srv --key "$tmp/testkey.pub")
case "$out" in *'command="custom rpc serve"'*) pass=$((pass+1)); printf 'ok   allow follows ZJT_REMOTE_CMD\n';; *) fail=$((fail+1)); printf 'FAIL allow remote cmd\n';; esac
check "peer remove srv" "$Z" peer remove srv
check "peer remove" "$Z" peer remove server
out=$("$Z" peer list --no-probe)
case "$out" in *server*) fail=$((fail+1)); printf 'FAIL peer not removed\n';; *) pass=$((pass+1)); printf 'ok   peer removed\n';; esac

printf '\n== JSON output ==\n'
json_ok() { # read JSON from stdin; pass when no validator exists
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import sys,json; json.load(sys.stdin)'
  elif command -v jq >/dev/null 2>&1; then
    jq -e . >/dev/null
  else
    return 0
  fi
}
check_json() { # <description> <command...>
  local d="$1"; shift
  local out
  # A red gate exits 3 on purpose; parse stdout regardless of the exit code.
  out=$("$@" 2>/dev/null) || true
  if printf '%s' "$out" | json_ok >/dev/null 2>&1; then
    pass=$((pass+1)); printf 'ok   %s\n' "$d"
  else
    fail=$((fail+1)); printf 'FAIL %s\n' "$d"
  fi
}
check_json "agent status --json" "$Z" agent status --json
check_json "task list --json" "$Z" task list --json
check_json "outbox list --json" "$Z" outbox list --json
check_json "sync status --json" "$Z" sync status --json
check_json "gate --json" "$Z" gate --json
  check_json "doctor --json" "$Z" doctor --json
  "$Z" doctor >/dev/null 2>&1; h=$?
  "$Z" doctor --json >/dev/null 2>&1; j=$?
  [ "$h" -eq "$j" ] && { pass=$((pass+1)); printf 'ok   doctor exit code matches in both modes\n'; } || { fail=$((fail+1)); printf 'FAIL doctor exit mismatch %s vs %s\n' "$h" "$j"; }

printf '\n== layout (mux) ==\n'
if command -v tmux >/dev/null 2>&1; then
  ZJT_MUX=tmux ZJT_SESSION="zjt-test-tmux-$$" "$Z" layout repair >/dev/null 2>&1
  tmux list-windows -t "zjt-test-tmux-$$" -F '#{window_name}' 2>/dev/null | grep -q openclaw \
    && { pass=$((pass+1)); printf 'ok   tmux layout created windows\n'; } || { fail=$((fail+1)); printf 'FAIL tmux layout\n'; }
  ZJT_MUX=tmux ZJT_SESSION="zjt-test-tmux-$$" "$Z" layout kill --yes >/dev/null 2>&1
fi
if command -v screen >/dev/null 2>&1; then
  ZJT_MUX=screen ZJT_SESSION="zjt-test-screen-$$" "$Z" layout repair >/dev/null 2>&1
  sleep 0.5
  screen -S "zjt-test-screen-$$" -Q windows 2>/dev/null | grep -q openclaw \
    && { pass=$((pass+1)); printf 'ok   screen layout created windows\n'; } || { fail=$((fail+1)); printf 'FAIL screen layout\n'; }
  ZJT_MUX=screen ZJT_SESSION="zjt-test-screen-$$" "$Z" layout kill --yes >/dev/null 2>&1
fi

printf '\n== help and banner ==\n'
out=$("$Z" --help)
case "$out" in *"Usage"*) pass=$((pass+1)); printf 'ok   --help shows Usage\n';; *) fail=$((fail+1)); printf 'FAIL --help lacks Usage\n';; esac
case "$out" in *"████"*) fail=$((fail+1)); printf 'FAIL non-tty must not print the banner\n';; *) pass=$((pass+1)); printf 'ok   no banner on non-tty\n';; esac

printf '\n== digest ==\n'
if command -v python3 >/dev/null 2>&1; then
  fh="$tmp/fakehome"
  mkdir -p "$fh/.claude/projects/p1"
  printf '%s\n' '{"type":"user","message":{"role":"user","content":[{"type":"text","text":"hello digest needle"}]},"timestamp":"2026-12-09T00:00:00Z"}' >"$fh/.claude/projects/p1/s1.jsonl"
  printf '%s\n' '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"reply"}]},"timestamp":"2026-12-09T00:00:01Z"}' >>"$fh/.claude/projects/p1/s1.jsonl"
  out=$(ZJT_DIGEST_HOME="$fh" "$Z" digest list)
  case "$out" in *claude*) pass=$((pass+1)); printf 'ok   digest lists claude\n';; *) fail=$((fail+1)); printf 'FAIL digest did not list claude\n';; esac
  out=$(ZJT_DIGEST_HOME="$fh" "$Z" digest search needle)
  case "$out" in *needle*) pass=$((pass+1)); printf 'ok   digest search finds text\n';; *) fail=$((fail+1)); printf 'FAIL digest search missed\n';; esac
  ZJT_DIGEST_HOME="$fh" "$Z" digest report --out "$tmp/digest.md" >/dev/null 2>&1
  grep -q "Session digest" "$tmp/digest.md" 2>/dev/null && { pass=$((pass+1)); printf 'ok   digest report written\n'; } || { fail=$((fail+1)); printf 'FAIL digest report\n'; }
  if python3 -c 'import sqlite3' >/dev/null 2>&1; then
    db="$fh/.local/share/opencode/opencode.db"
    mkdir -p "$(dirname "$db")"
    python3 - "$db" <<'PYDB'
import json, sqlite3, sys, time
con = sqlite3.connect(sys.argv[1])
con.execute("create table session_v2(id text,title text,directory text,time_created integer,time_updated integer)")
con.execute("create table session_message(id text,session_id text,type text,seq integer,time_created integer,data text)")
con.execute("create table session_part(message_id text,session_id text,ordinal integer,type text,time_created integer,data text)")
now = int(time.time() * 1000)
con.execute("insert into session_v2 values('ses_t','opencode test','/tmp',?,?)", (now, now))
con.execute("insert into session_message values('m1','ses_t','user',0,?,?)", (now, json.dumps({"text": "opencode needle here"})))
con.execute("insert into session_part values('m1','ses_t',0,'text',?,'{\"text\":\"assistant text\"}')", (now,))
con.commit()
PYDB
    out=$(ZJT_DIGEST_HOME="$fh" "$Z" digest list)
    case "$out" in *opencode*) pass=$((pass+1)); printf 'ok   digest lists opencode\n';; *) fail=$((fail+1)); printf 'FAIL digest missed opencode\n';; esac
    out=$(ZJT_DIGEST_HOME="$fh" "$Z" digest search needle)
    case "$out" in *needle*) pass=$((pass+1)); printf 'ok   digest searches opencode\n';; *) fail=$((fail+1)); printf 'FAIL digest search opencode\n';; esac
  fi
else
  printf 'skip python3 missing, digest tests skipped\n'
fi

printf '\n== demo ==\n'
out=$(bash "$root/scripts/demo.sh" 2>&1)
rc=$?
[ "$rc" -eq 0 ] && { pass=$((pass+1)); printf 'ok   demo exits 0\n'; } || { fail=$((fail+1)); printf 'FAIL demo rc=%s\n' "$rc"; }
case "$out" in *"hello from zjt"*) pass=$((pass+1)); printf 'ok   demo ran a task\n';; *) fail=$((fail+1)); printf 'FAIL demo did not run the task\n';; esac

printf '\n== dashboard extension ==\n'
ZJT_EXTRA_PATH="$root/extensions/dashboard" "$Z" dashboard --out "$tmp/dash.html" >/dev/null 2>&1
[ -s "$tmp/dash.html" ] && { pass=$((pass+1)); printf 'ok   dashboard wrote html\n'; } || { fail=$((fail+1)); printf 'FAIL dashboard output\n'; }
grep -q "a1" "$tmp/dash.html" 2>/dev/null && { pass=$((pass+1)); printf 'ok   dashboard shows agents\n'; } || { fail=$((fail+1)); printf 'FAIL dashboard missing agents\n'; }

printf '\n== installer guard ==\n'
mkdir -p "$tmp/fakebin"
ln -sf /bin/true "$tmp/fakebin/zjt"
ZJT_BIN_DIR="$tmp/fakebin" "$root/scripts/install.sh" >/dev/null 2>&1; rc=$?
[ "$rc" -ne 0 ] && { pass=$((pass+1)); printf 'ok   installer refuses a foreign zjt link\n'; } || { fail=$((fail+1)); printf 'FAIL installer overwrote foreign link\n'; }
ZJT_BIN_DIR="$tmp/fakebin" "$root/scripts/install.sh" --force >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && { pass=$((pass+1)); printf 'ok   --force replaces it\n'; } || { fail=$((fail+1)); printf 'FAIL --force failed\n'; }

XDG_CONFIG_HOME="$tmp/xc" XDG_STATE_HOME="$tmp/xs" XDG_DATA_HOME="$tmp/xd" \
  ZJT_BIN_DIR="$tmp/altbin" "$root/scripts/install.sh" --name zs --profile zs >/dev/null 2>&1
[ -x "$tmp/altbin/zs" ] && { pass=$((pass+1)); printf 'ok   alias installed\n'; } || { fail=$((fail+1)); printf 'FAIL alias not installed\n'; }
out=$("$tmp/altbin/zs" --version)
case "$out" in "zs "*) pass=$((pass+1)); printf 'ok   alias reports its own name\n';; *) fail=$((fail+1)); printf 'FAIL alias version: %s\n' "$out";; esac
"$tmp/altbin/zs" init --name alias >/dev/null 2>&1
[ -f "$tmp/xc/zs/node.conf" ] && { pass=$((pass+1)); printf 'ok   profile dirs isolated\n'; } || { fail=$((fail+1)); printf 'FAIL profile dirs\n'; }

printf '\n== orchestration demo ==\n'
out=$(bash "$root/scripts/orchestrate-demo.sh" 2>&1); rc=$?
[ "$rc" -eq 0 ] && { pass=$((pass+1)); printf 'ok   orchestration demo exits 0\n'; } || { fail=$((fail+1)); printf 'FAIL orchestration demo rc=%s\n' "$rc"; }
case "$out" in *"wait: done"*) pass=$((pass+1)); printf 'ok   demo waited on a task\n';; *) fail=$((fail+1)); printf 'FAIL demo wait\n';; esac
case "$out" in *"exit 3"*) pass=$((pass+1)); printf 'ok   demo showed lease denial\n';; *) fail=$((fail+1)); printf 'FAIL demo lease denial\n';; esac
case "$out" in *"wait: exit 1"*) pass=$((pass+1)); printf 'ok   demo handled a failure\n';; *) fail=$((fail+1)); printf 'FAIL demo failure\n';; esac

printf '\n== unknown command ==\n'
check_fail "unknown subcommand fails" "$Z" nosuchcmd

printf '\nResult: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]