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

printf '\n== 未知命令 ==\n'
check_fail "未知子命令报错" "$Z" nosuchcmd

printf '\n结果: %d 过, %d 败\n' "$pass" "$fail"
[ "$fail" -eq 0 ]