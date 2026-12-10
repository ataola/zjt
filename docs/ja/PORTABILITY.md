# 可搬性

> 目標: Linux / macOS / NAS で「clone → init → doctor → 使える」。root も同一ユーザー名も不要です。

[English](../PORTABILITY.md) | [简体中文](../zh-CN/PORTABILITY.md) | **日本語** | [한국어](../ko/PORTABILITY.md)

## プラットフォーム対応

| プラットフォーム | CLI 本体 | `zjt serve` | 状態 |
|---|---|---|---|
| Linux x86_64 | 対応 | 対応 | 主力・CI あり |
| Linux arm64 | 対応 | 対応 | 本体は ARM 未検証 |
| NAS（Linux） | 対応 | 対応 | ドキュメントあり。tmux はしばしば無し |
| macOS Intel / Apple Silicon | 対応 | 対応 | bash 3.2 向けに実装。**CI は未整備** |
| Windows WSL2 | 対応 | 対応 | 推奨経路 |
| Windows ネイティブ | 非対応 | バイナリのみ | WSL を使ってください |
| FreeBSD / Termux など | 不明 | 自行ビルド | コミュニティ |
| コンテナ（Linux） | 対応 | 対応 | 検証済み |

Windows は WSL2 を使ってください。ネイティブの `cmd`/PowerShell は非対応です。
`zjt serve` のバイナリは Windows 上でも同期済みリポジトリを読めます。

## 必須要件

| 項目 | 要件 | 無い場合 |
|---|---|---|
| bash | 3.2+ | 入口が起動しない（連想配列も `mapfile` も使わない） |
| coreutils | `date` `od` `tar` `awk` `tr` `find` | イベントと設定の読み書きが壊れる |
| 書き込み可能なディレクトリ | 3 つの `ZJT_*_DIR` | `doctor` が失敗を報告 |

## 任意の能力

| 能力 | 無い場合の降格 |
|---|---|
| `tmux` | screen があれば screen を使用。無ければレイアウトセッション無し |
| `screen` | ヘッドレスへ降格。`agent` / `task` / `lease` / `rpc` は動作 |
| `git` | 単一マシンのみ。`sync` 不可 |
| `ssh` | 単一マシンのみ。`peer.*` と遠隔 `task send` 不可 |
| cgroup | `doctor` が警告。リソース制限なし |
| `python3` | `zjt digest` は使えません。他のコマンドは動作します |

## プラットフォーム別

### Linux

- 標準パスで動きます。NAS では `ZJT_STATE_DIR` と `ZJT_DATA_DIR` をデータボリュームへ。
- 任意: systemd user timer で `zjt sync pull`。

### macOS

- 標準 bash は 3.2 です。`mapfile`、連想配列、`${var,,}` は**使えません**（`tests/run.sh` が検出します）。
- `readlink -f` は存在しません。`bin/zjt` はループでシンボリックリンクを解決します。
- `date -u +%Y-%m-%dT%H:%M:%SZ` は動きます。GNU 専用フラグは使わないでください。

### NAS（Synology / TrueNAS / OMV）

- SSH が既定で無効な場合があります。有効化後、非対話シェルの `PATH` に `zjt` があるか確認してください。最も安全なのは `node.conf` に絶対パスを書くか、相手側で `command="/usr/local/bin/zjt rpc serve"` を指定することです。
- ホームディレクトリが永続化されない場合があります。`ZJT_STATE_DIR` と `ZJT_DATA_DIR` をボリュームへ。
- tmux は通常無く、レイアウトセッションが無いのは想定内です。
- 標準のタスクスケジューラで `zjt sync pull && zjt sync push` を実行してください。cron 以外は入れません。

### Windows

**WSL2 を使ってください。ネイティブ Windows はサポート対象外です。**

ネイティブを勧めない理由:

- 本体は bash 3.2 + POSIX ツールです。`cmd`/PowerShell には POSIX のパス、シンボリックリンク、実行ビット、シグナル、プロセスグループの等価な意味論がありません。
- `tmux` / `screen` はネイティブに存在せず、レイアウト層を別プログラムにする必要があります。
- Git Bash / MSYS2 / Cygwin は互換層で、パス（`/c/...`）、改行、実行ビット、シグナルの挙動が異なります。未検証でありサポートしません。
- Windows 向けに CLI を書き直す（PowerShell や Go）と第二の実装になり、bash コアから乖離して保守コストが倍増します。

WSL2 の手順:

```powershell
wsl --install -d Ubuntu     # 管理者 PowerShell、その後再起動
```

```bash
# WSL 内。 /mnt/c は使わない
sudo apt install -y git openssh-client tmux python3
git clone <repo> ~/work/zjt
~/work/zjt/scripts/install.sh
zjt init --name wsl && zjt doctor
```

作業コピーは Linux 側のファイルシステム（`~/work/...`）に置きます。`/mnt/c` は 9p マウントで遅く、権限と改行の扱いも変わります。

注意点:

- **CRLF**: `core.autocrlf=false` を保ち、`.gitattributes` に任せます。CRLF のスクリプトは `bad interpreter` で失敗します。
- **パス**: `layout.conf` / `node.conf` で `C:\...` と `/mnt/c/...` を混ぜず、Linux パスだけを使います。
- **SSH 鍵**: WSL の `~/.ssh` に置きます。Windows の鍵ストアは `peer` / `sync` から見えません。
- **Web ビュー**: WSL2 は `localhost` を転送するので、Windows のブラウザで `http://localhost:8787` を開けます。ネイティブの `zjt-serve-windows-amd64.exe` は同期済みリポジトリを読めますが、CLI 本体の代替ではありません。
- **設定の改行**: LF で書くエディタを使ってください。

非対応: ネイティブ `cmd` / PowerShell、Git Bash / MSYS2、Cygwin。情報提供は歓迎しますが、サポート保証ではありません。

## 新しいマシンへの移行（3 ステップ）

```bash
# 旧マシン
zjt export -o /tmp/zjt-node.tar.gz

# 新マシン
zjt init --import /tmp/zjt-node.tar.gz --name newbox
zjt doctor
```

- バンドルには `node.conf`、`layout.conf`、`adapters/` だけが入り、**資格情報は入りません**。
- 取り込み時にノード ID を再生成し、`doctor` が ID が 1 つだけか確認します。
- 新しい環境に合わせて相手先を更新します: `peer.<name> = <ssh target>`。

## 2 台構成の受け入れ確認

```bash
printf 'op=ping\n'         | zjt rpc call server
printf 'op=capabilities\n' | zjt rpc call server
zjt task new --to echo@server --goal "hello"
zjt task send <task-id>          # 完了するはず
```

相手がオフラインなら、`task send` は `4` を返し、タスクは `queued` のままアウトボックスに入ります。再試行の嵐は起きません。

## 自動化

任意のタイマーでアウトボックスとイベントリポジトリを動かせます。常駐プロセスは不要です。

**systemd（Linux）**

```bash
mkdir -p ~/.config/systemd/user
cp config/systemd/zjt-*.service config/systemd/zjt-*.timer ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now zjt-outbox.timer zjt-sync.timer
systemctl --user list-timers 'zjt-*'
```

**launchd（macOS）**

```bash
cp config/launchd/com.zjt.tick.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.zjt.tick.plist
```

**NAS / cron**

```cron
*/15 * * * * $HOME/.local/bin/zjt outbox flush
*/10 * * * * $HOME/.local/bin/zjt sync pull && $HOME/.local/bin/zjt sync push
```

やることが無いときは何もしません。リモート未設定なら `sync pull` / `sync push` は静かにスキップします。

## パッケージング

- ソース tarball と `scripts/install.sh`。npm パッケージもパッケージマネージャ依存もありません。
- コンテナイメージは NAS の利便性用で、主経路にはしません。
- Homebrew tap は計画中です。

**コンテナ（NAS または Docker ホスト）**

```bash
docker build -t zjt:latest .
docker run --rm -it \
  -v "$PWD/zjt-data:/data" \
  -v "$HOME/.ssh:/root/.ssh:ro" \
  zjt:latest
```

イメージには bash、git、ssh、tmux、screen、jq、python3 が入り、
`ZJT_CONFIG_DIR=/data/config`、`ZJT_STATE_DIR=/data/state`、
`ZJT_DATA_DIR=/data/data` を設定済みです。1 つのボリュームに 3 つを収めます。
`docker-compose.example.yml` を参照してください。

最終確認: 2026-12-09。