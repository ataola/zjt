#!/usr/bin/env bash
# zjt installer: symlink into ~/.local/bin and drop config examples when missing.
# No system directories, no dependencies, no root.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
force=0
[ "${1:-}" = "--force" ] && force=1
bindir="${ZJT_BIN_DIR:-$HOME/.local/bin}"
cfgdir="${ZJT_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/zjt}"

mkdir -p "$bindir" "$cfgdir/adapters"

link() {
  local src="$1" dst="$2" target
  if [ -L "$dst" ]; then
    target=$(readlink -f "$dst" 2>/dev/null || readlink "$dst")
    case "$target" in
      "$root"/*) ;;
      *)
        if [ "$force" -ne 1 ]; then
          printf 'refusing to replace %s -> %s: not this checkout.\n' "$dst" "$target" >&2
          printf 'This machine already runs another zjt. Re-run with --force only if you mean it.\n' >&2
          exit 1
        fi
        ;;
    esac
  elif [ -e "$dst" ]; then
    if [ "$force" -ne 1 ]; then
      printf 'refusing to replace existing file %s; use --force\n' "$dst" >&2
      exit 1
    fi
  fi
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    mv "$dst" "$dst.bak-$(date +%Y%m%d-%H%M%S)"
    printf 'backed up existing %s\n' "$dst"
  fi
  ln -sfn "$src" "$dst"
  printf 'linked %s -> %s\n' "$dst" "$src"
}

link "$root/bin/zjt" "$bindir/zjt"
chmod +x "$root/libexec/"* "$root/bin/zjt"

[ -f "$cfgdir/layout.conf" ] || { cp "$root/config/layout.example.conf" "$cfgdir/layout.conf"; printf 'wrote %s\n' "$cfgdir/layout.conf"; }
[ -f "$cfgdir/node.conf" ]   || { cp "$root/config/node.example.conf" "$cfgdir/node.conf"; printf 'wrote %s\n' "$cfgdir/node.conf"; }
[ -f "$cfgdir/gate.conf" ]   || { cp "$root/config/gate.example.conf" "$cfgdir/gate.conf"; printf 'wrote %s\n' "$cfgdir/gate.conf"; }

cat <<EOF

Installed. Next:
  export PATH="$bindir:\$PATH"     # if ~/.local/bin is not on PATH yet
  zjt init --name "\$(hostname)"
  zjt doctor
  zjt

Config directory: $cfgdir
EOF