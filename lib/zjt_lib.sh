#!/usr/bin/env bash
# Shared helpers sourced by libexec/*.
# Constraint: bash 3.2 compatible (macOS built-in); no jq, no python, no associative arrays.

zjt_have() { command -v "$1" >/dev/null 2>&1; }

now_iso() { date -u +%Y-%m-%dT%H:%M:%SZ; }
now_epoch() { date +%s; }

# ---- key = value files -------------------------------------------------------

kv_get() { # <file> <key>
  local f="$1" k="$2"
  [ -f "$f" ] || return 1
  awk -F= -v k="$k" '
    { key=$1; sub(/^[ \t]*/, "", key); sub(/[ \t]*$/, "", key)
      if (key == k) { v=$0; sub(/^[^=]*=/, "", v); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); print v; found=1; exit } }
    END { exit(found ? 0 : 1) }' "$f"
}

kv_set() { # <file> <key> <value>
  local f="$1" k="$2" v="$3" tmp
  mkdir -p "$(dirname "$f")" || return 1
  tmp="$f.tmp.$$"
  if [ -f "$f" ]; then
    awk -F= -v k="$k" -v v="$v" '
      { key=$1; sub(/^[ \t]*/, "", key); sub(/[ \t]*$/, "", key)
        if (key == k) { print k " = " v; done=1; next } print }
      END { if (!done) print k " = " v }' "$f" >"$tmp"
  else
    printf '%s = %s\n' "$k" "$v" >"$tmp"
  fi
  mv "$tmp" "$f"
}

kv_del() { # <file> <key>
  local f="$1" k="$2" tmp
  [ -f "$f" ] || return 1
  tmp="$f.tmp.$$"
  awk -F= -v k="$k" '
    { key=$1; sub(/^[ \t]*/, "", key); sub(/[ \t]*$/, "", key)
      if (key != k) print }' "$f" >"$tmp" && mv "$tmp" "$f"
}

# ---- directories and node ----------------------------------------------------

zjt_node_file() { printf '%s/node.conf' "$ZJT_CONFIG_DIR"; }
zjt_sync_dir() { printf '%s/sync' "$ZJT_DATA_DIR"; }
zjt_events_dir() { printf '%s/events' "$(zjt_sync_dir)"; }
zjt_tasks_dir() { printf '%s/tasks' "$(zjt_sync_dir)"; }
zjt_leases_dir() { printf '%s/leases' "$ZJT_STATE_DIR"; }

zjt_node_id() {
  local v
  v=$(kv_get "$(zjt_node_file)" id) || return 1
  [ -n "$v" ] || return 1
  printf '%s' "$v"
}

zjt_node_name() {
  local v
  v=$(kv_get "$(zjt_node_file)" name) || true
  if [ -n "$v" ]; then printf '%s' "$v"; else printf '%s' "${HOSTNAME:-localhost}"; fi
}

zjt_require_node() {
  zjt_node_id >/dev/null || {
    printf 'zjt: not initialised yet; run `zjt init` first\n' >&2
    exit 1
  }
}

# Generate a random id without uuidgen
zjt_new_id() {
  local r
  r=$(od -An -N8 -tx1 /dev/urandom 2>/dev/null | tr -d ' \n')
  [ -n "$r" ] || r="$(date +%s)$$"
  printf '%s-%s' "$(date +%Y%m%d)" "$r"
}

slug() { # make a filesystem-safe name for lease files
  local s
  s=$(printf '%s' "$1" | tr -c 'A-Za-z0-9._-' '_')
  printf '%s' "${s:0:80}"
}

# ---- event log ---------------------------------------------------------------
# Seven fixed TSV columns (note is last):
#   ts  kind  agent  parent  task  scope  note
# Each node writes only its own events/<node>/<YYYY-MM>.tsv, so two machines never collide.

zjt_event() { # <kind> [agent] [parent] [task] [scope] [note]
  local kind="$1" agent="${2:-}" parent="${3:-}" task="${4:-}" scope="${5:-}" note="${6:-}"
  local nid d
  nid=$(zjt_node_id) || return 1
  d="$(zjt_events_dir)/$nid"
  mkdir -p "$d" || return 1
  note=$(printf '%s' "$note" | tr '\t\n\r' '   ')
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(now_iso)" "$kind" "$agent" "$parent" "$task" "$scope" "$note" \
    >>"$d/$(date -u +%Y-%m).tsv"
}

# Fold the latest state per agent: agent<TAB>state<TAB>ts<TAB>task<TAB>note
zjt_registry() {
  local d
  d=$(zjt_events_dir)
  [ -d "$d" ] || return 0
  find "$d" -type f -name '*.tsv' | sort | while read -r f; do cat "$f"; done | awk -F'\t' '
    $2 ~ /^(start|done|block|note)$/ { a[$3]=$2; ts[$3]=$1; task[$3]=$5; note[$3]=$7 }
    END { for (k in a) printf "%s\t%s\t%s\t%s\t%s\n", k, a[k], ts[k], task[k], note[k] }' | sort
}

# ---- adapter lookup ---------------------------------------------------------

zjt_adapter_file() { # <name>
  local n="$1" f
  for f in "$ZJT_CONFIG_DIR/adapters/$n.conf" "$ZJT_ROOT/adapters/$n.conf"; do
    [ -f "$f" ] && { printf '%s' "$f"; return 0; }
  done
  return 1
}

zjt_adapter_get() { # <name> <key>
  local f
  f=$(zjt_adapter_file "$1") || return 1
  kv_get "$f" "$2"
}

# ---- output -----------------------------------------------------------------

# Minimal JSON string escaping for --json; no jq dependency.
json_str() { printf '%s' "$1" | tr -d '\n\r' | sed 's/\\/\\\\/g; s/"/\\"/g'; }
json_field() { printf '"%s":"%s"' "$1" "$(json_str "$2")"; }
json_num() { # <value>; empty becomes null
  if [ -n "${1:-}" ]; then printf '%s' "$1"; else printf 'null'; fi
}

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_DIM=$'\033[2m'; C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_OFF=$'\033[0m'
else
  C_DIM=''; C_RED=''; C_GREEN=''; C_YELLOW=''; C_OFF=''
fi

ok()   { printf '%s✓%s %s\n' "$C_GREEN" "$C_OFF" "$*"; }
warn() { printf '%s!%s %s\n' "$C_YELLOW" "$C_OFF" "$*"; }
bad()  { printf '%s✗%s %s\n' "$C_RED" "$C_OFF" "$*"; }
dim()  { printf '%s%s%s\n' "$C_DIM" "$*" "$C_OFF"; }