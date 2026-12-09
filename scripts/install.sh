#!/usr/bin/env bash
# zjt 安装：软链到 ~/.local/bin，配置缺失时放一份示例。
# 不写系统目录，不装依赖，不用 root。
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
bindir="${ZJT_BIN_DIR:-$HOME/.local/bin}"
cfgdir="${ZJT_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/zjt}"

mkdir -p "$bindir" "$cfgdir/adapters"

link() {
  local src="$1" dst="$2"
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    mv "$dst" "$dst.bak-$(date +%Y%m%d-%H%M%S)"
    printf '备份已有 %s\n' "$dst"
  fi
  ln -sfn "$src" "$dst"
  printf '链接 %s → %s\n' "$dst" "$src"
}

link "$root/bin/zjt" "$bindir/zjt"
chmod +x "$root/libexec/"* "$root/bin/zjt"

[ -f "$cfgdir/layout.conf" ] || { cp "$root/config/layout.example.conf" "$cfgdir/layout.conf"; printf '写入 %s\n' "$cfgdir/layout.conf"; }
[ -f "$cfgdir/node.conf" ]   || { cp "$root/config/node.example.conf" "$cfgdir/node.conf"; printf '写入 %s\n' "$cfgdir/node.conf"; }
[ -f "$cfgdir/gate.conf" ]   || { cp "$root/config/gate.example.conf" "$cfgdir/gate.conf"; printf '写入 %s\n' "$cfgdir/gate.conf"; }

cat <<EOF

装好了。下一步：
  export PATH="$bindir:\$PATH"     # 如果 ~/.local/bin 还不在 PATH 里
  zjt init --name "\$(hostname)"
  zjt doctor
  zjt

配置目录: $cfgdir
EOF