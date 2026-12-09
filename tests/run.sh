#!/usr/bin/env bash
# zjt 自测：全部在临时目录里跑，不碰真实配置与会话。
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
check() { # <描述> <命令...>
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then pass=$((pass+1)); printf 'ok   %s\n' "$d"
  else fail=$((fail+1)); printf 'FAIL %s\n' "$d"; fi
}
check_fail() { # 期望非零
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then fail=$((fail+1)); printf 'FAIL %s（本应失败）\n' "$d"
  else pass=$((pass+1)); printf 'ok   %s\n' "$d"; fi
}

printf '\n== 初始化 ==\n'
check "init" env ZJT_CONFIG_DIR="$ZJT_CONFIG_DIR" "$Z" init --name testnode
check "doctor" "$Z" doctor

printf '\n== 登记 ==\n'
check "agent start" "$Z" agent start "跑自测" --id a1
out=$("$Z" agent status); case "$out" in *a1*) pass=$((pass+1)); printf 'ok   status 里有 a1\n';; *) fail=$((fail+1)); printf 'FAIL status 里没有 a1\n';; esac
grep -q "start" "$ZJT_DATA_DIR/sync/events/"*/*.tsv 2>/dev/null && { pass=$((pass+1)); printf 'ok   事件已落盘\n'; } || { fail=$((fail+1)); printf 'FAIL 事件没落盘\n'; }

printf '\n== 租约 ==\n'
check "take" "$Z" lease take repo:demo --holder a1 --ttl 60
check_fail "第二个人抢同一 scope 被拒" "$Z" lease take repo:demo --holder a2 --ttl 60
check "free" "$Z" lease free repo:demo --holder a1
check "free 后能再拿" "$Z" lease take repo:demo --holder a2 --ttl 60

printf '\n== 派单 ==\n'
tid=$("$Z" task new --to echo@testnode --goal "hello world" 2>/dev/null | head -1)
[ -n "$tid" ] && { pass=$((pass+1)); printf 'ok   建单 %s\n' "$tid"; } || { fail=$((fail+1)); printf 'FAIL 建单\n'; }
check "send（generic=echo）" "$Z" task send "$tid"
grep -q "state = done" "$ZJT_DATA_DIR/sync/tasks/$tid.task" && { pass=$((pass+1)); printf 'ok   回执 done\n'; } || { fail=$((fail+1)); printf 'FAIL 状态不是 done\n'; }
grep -q "hello world" "$ZJT_DATA_DIR/sync/tasks/$tid.log" && { pass=$((pass+1)); printf 'ok   输出已捕获\n'; } || { fail=$((fail+1)); printf 'FAIL 没捕获输出\n'; }

printf '\n== 同步仓 ==\n'
check "sync init --local" "$Z" sync init --local
[ -d "$ZJT_DATA_DIR/sync/.git" ] && { pass=$((pass+1)); printf 'ok   事件仓是 git\n'; } || { fail=$((fail+1)); printf 'FAIL 事件仓没建成\n'; }
check "sync status" "$Z" sync status

printf '\n== 布局 ==\n'
check "layout list" "$Z" layout list
out=$("$Z" layout list); case "$out" in *openclaw*) pass=$((pass+1)); printf 'ok   列出窗口\n';; *) fail=$((fail+1)); printf 'FAIL 没列出窗口\n';; esac

printf '\n== 闸门与重活 ==\n'
"$Z" gate >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 0 ] || [ "$rc" -eq 3 ]; then pass=$((pass+1)); printf 'ok   gate 可运行（rc=%s）\n' "$rc"
else fail=$((fail+1)); printf 'FAIL gate rc=%s\n' "$rc"; fi
out=$(ZJT_NO_SYSTEMD=1 "$Z" heavy -- echo heavy-ok 2>&1)
case "$out" in *heavy-ok*) pass=$((pass+1)); printf 'ok   heavy 执行了命令\n';; *) fail=$((fail+1)); printf 'FAIL heavy 没执行\n';; esac

printf '\n== 断点 ==\n'
cid=$("$Z" ckpt new "自测断点" | head -1)
case "$cid" in C-*) pass=$((pass+1)); printf 'ok   建断点 %s\n' "$cid";; *) fail=$((fail+1)); printf 'FAIL 编号不对: %s\n' "$cid";; esac
"$Z" ckpt show "$cid" | grep -q "下一步" && { pass=$((pass+1)); printf 'ok   有下一步小节\n'; } || { fail=$((fail+1)); printf 'FAIL 内容不对\n'; }
check "ckpt lint" "$Z" ckpt lint
"$Z" ckpt list | grep -q "$cid" && { pass=$((pass+1)); printf 'ok   list 里有它\n'; } || { fail=$((fail+1)); printf 'FAIL list 没有\n'; }
check "ckpt done" "$Z" ckpt done "$cid"
"$Z" ckpt show "$cid" | grep -q "状态: 完成" && { pass=$((pass+1)); printf 'ok   状态已改\n'; } || { fail=$((fail+1)); printf 'FAIL 状态没改\n'; }

printf '\n== 待发队列 ==\n'
printf 'peer.bad = no-such-host.invalid\n' >>"$ZJT_CONFIG_DIR/node.conf"
tid2=$("$Z" task new --to echo@bad --goal "queued case" 2>/dev/null | head -1)
"$Z" task send "$tid2" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 4 ] && { pass=$((pass+1)); printf 'ok   远端不可达返回 4\n'; } || { fail=$((fail+1)); printf 'FAIL 返回 %s\n' "$rc"; }
"$Z" outbox list | grep -q "$tid2" && { pass=$((pass+1)); printf 'ok   已入队\n'; } || { fail=$((fail+1)); printf 'FAIL 没入队\n'; }
check "outbox flush（仍不可达，退避）" "$Z" outbox flush
"$Z" outbox flush >/dev/null 2>&1
grep -q "attempts = 1" "$ZJT_STATE_DIR/run/outbox/$tid2" && { pass=$((pass+1)); printf 'ok   退避计数 +1\n'; } || { fail=$((fail+1)); printf 'FAIL 计数没加\n'; }
check "outbox drop" "$Z" outbox drop "$tid2"

printf '\n== JSON 输出 ==\n'
json_ok() { # 从 stdin 读一个 JSON；没有校验器时放行
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import sys,json; json.load(sys.stdin)'
  elif command -v jq >/dev/null 2>&1; then
    jq -e . >/dev/null
  else
    return 0
  fi
}
check_json() { # <描述> <命令...>
  local d="$1"; shift
  if "$@" 2>/dev/null | json_ok >/dev/null 2>&1; then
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

printf '\n== 布局（mux）==\n'
if command -v tmux >/dev/null 2>&1; then
  ZJT_MUX=tmux ZJT_SESSION="zjt-test-tmux-$$" "$Z" layout repair >/dev/null 2>&1
  tmux list-windows -t "zjt-test-tmux-$$" -F '#{window_name}' 2>/dev/null | grep -q openclaw \
    && { pass=$((pass+1)); printf 'ok   tmux 布局起了窗口\n'; } || { fail=$((fail+1)); printf 'FAIL tmux 布局\n'; }
  ZJT_MUX=tmux ZJT_SESSION="zjt-test-tmux-$$" "$Z" layout kill --yes >/dev/null 2>&1
fi
if command -v screen >/dev/null 2>&1; then
  ZJT_MUX=screen ZJT_SESSION="zjt-test-screen-$$" "$Z" layout repair >/dev/null 2>&1
  sleep 0.5
  screen -S "zjt-test-screen-$$" -Q windows 2>/dev/null | grep -q openclaw \
    && { pass=$((pass+1)); printf 'ok   screen 布局起了窗口\n'; } || { fail=$((fail+1)); printf 'FAIL screen 布局\n'; }
  ZJT_MUX=screen ZJT_SESSION="zjt-test-screen-$$" "$Z" layout kill --yes >/dev/null 2>&1
fi

printf '\n== 帮助与 banner ==\n'
out=$("$Z" --help)
case "$out" in *"Usage"*) pass=$((pass+1)); printf 'ok   --help 有 Usage\n';; *) fail=$((fail+1)); printf 'FAIL --help 没 Usage\n';; esac
case "$out" in *"████"*) fail=$((fail+1)); printf 'FAIL 非 tty 不该输出 banner\n';; *) pass=$((pass+1)); printf 'ok   非 tty 不带 banner\n';; esac

printf '\n== 未知命令 ==\n'
check_fail "未知子命令报错" "$Z" nosuchcmd

printf '\n结果: %d 过, %d 败\n' "$pass" "$fail"
[ "$fail" -eq 0 ]