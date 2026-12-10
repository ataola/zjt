<p align="center"><img src="assets/logo.png" width="120" alt="zjt logo"></p>

<h1 align="center">zjt</h1>

<p align="center"><strong>AI 時代のスイスアーミーナイフ。</strong></p>

<p align="center">複数の AI CLI を 1 つの入口に。1 つの tmux セッション、マシンをまたぐ状態、スコープ単位の書き込みリースで、2 つのエージェントが同じ場所を同時に編集しません。</p>

<p align="center">
  <img alt="license: MIT" src="https://img.shields.io/badge/license-MIT-blue">
  <img alt="bash 3.2+" src="https://img.shields.io/badge/bash-3.2%2B-4EAA25">
  <img alt="platforms: Linux, macOS, WSL" src="https://img.shields.io/badge/platforms-Linux%20%7C%20macOS%20%7C%20WSL-lightgrey">
  <img alt="docs: EN, ZH, JA, KO" src="https://img.shields.io/badge/docs-EN%20%7C%20ZH%20%7C%20JA%20%7C%20KO-orange">
</p>

[English](README.md) | [简体中文](README.zh-CN.md) | **日本語** | [한국어](README.ko.md)

## なぜ作ったか

AI CLI を 2 つ以上使うと、どのマシンでも同じ 3 つの問題が起きます。レイアウトが手書きになる、別のエージェントが何をしているか分からない、新しいマシンへ移ると全部作り直しになる。zjt はこの 3 つだけを解く薄い層です。

意図的に地味に作っています。ディスパッチャが 1 つ、サブコマンドごとに 1 ファイル、状態はプレーンテキスト。デーモンもデータベースもアカウントもありません。

<p align="center"><img src="docs/architecture.svg" alt="two nodes connected by ssh rpc and a git event repository" width="820"></p>

## zjt の立ち位置

| | 例 | 提供するもの | 提供しないもの |
|---|---|---|---|
| オーケストレーションフレームワーク | LangGraph、CrewAI、AutoGen | エージェントグラフ、メッセージ受け渡し、ツールルーティング | 既存 CLI がマシンをまたいで共存する場所 |
| エージェントプラットフォーム | Dify、n8n、Flowise | ビジュアルフロー、ホスト型ランタイム、UI | そのプラットフォームからの自由 |
| ターミナルエージェント | Claude Code、Codex、OpenCode、Aider | 1 リポジトリに 1 つの強力なエージェント | エージェント間・マシン間の協調 |
| **zjt** | 本リポジトリ | **既存 CLI** のためのレイアウト、共有状態、助言的リース、ディスパッチ、チェックポイント | エージェントランタイム、モデルゲートウェイ、UI |

グラフエディタが欲しいならプラットフォームを。1 つのエージェントが欲しいならターミナルエージェントを。zjt はその間の層です。

<p align="center"><img src="docs/zjt-demo.gif" alt="zjt demo: a lead dispatches tasks, then the read-only web view" width="820"></p>
<p align="center"><sub>13 秒：lead が 2 つのタスクと 1 つの失敗を捌き、最後に読み取り専用の Web ビュー。</sub></p>

## これは何ではないか

- **モデルでも中継でもありません。** zjt は CLI の起動と調整だけを行い、モデルを呼びません。
- **スケジューラのデーモンではありません。** 常駐サービスもデータベースもキューもありません。
- **強制ロックではありません。** リースは助言的で、実際の境界はワークツリーとファイル権限です。

## 機能

- **レイアウト** — 固定ウィンドウの tmux セッション。tmux が無ければ screen、どちらも無ければヘッドレスに降格します。
- **アダプタ** — CLI ごとの宣言的ファイル（`binary`、ワンショット引数、信頼レベル）。未知の CLI も汎用アダプタで動きます。
- **レジストリ** — `start` / `done` / `block` / `note`。追記型イベントログから現在状態を折り畳みます。
- **ディスパッチ** — `agent@node` で宛先指定。同じコマンドがローカルでも SSH 越しでも動きます。
- **リース** — スコープ単位の助言的書き込みロック（TTL 付き）。実際の隔離はワークツリーとファイル権限で行います。
- **アウトボックス** — 相手に届かない場合はキューに入れ、5 分 → 24 時間の指数バックオフで再送します。
- **チェックポイント** — `C-XXXX` の引き継ぎメモ。同期されるイベントリポジトリに保存します。
- **リソースゲート** — PSI による緑/黄/赤の判定と、cgroup 制限付きの `heavy` ランナー。
- **ワークツリー** — 1 タスク 1 作業ツリー。
- **JSON 出力** — 一覧コマンドは `--json` に対応。`jq` は必須ではありません。
- **任意の Web ビュー** — イベントリポジトリからタイムライン・タスク・リースを読み取り専用で表示。`zjt serve --demo` でサンプルデータをすぐ確認できます。
- **セッション棚卸し** — ローカルの各 AI セッション（Claude/Codex/Pi の JSONL と OpenCode の sqlite）を読み取り専用で一覧・検索（任意、Python 3 が必要）。

## 動作要件

| 必須 | 任意（無い場合は降格） |
|---|---|
| bash 3.2+（macOS 標準で可）、coreutils | `tmux` または `screen`（レイアウト）、`git`（同期）、`ssh`（2 台構成）、cgroup（リソース制限） |

root 不要、常駐サービス不要、パッケージマネージャ不要です。

## インストール

```bash
git clone <this-repo> ~/work/zjt
~/work/zjt/scripts/install.sh    # ~/.local/bin にシンボリックリンク、設定例を書き込み
zjt init --name "$(hostname)"
zjt doctor
```

**コマンド名とプロファイルのカスタマイズ**

```bash
./scripts/install.sh --name zs --profile zs   # コマンド名 zs、ディレクトリも分離
zs init --name mybox
```

別名は banner、`--version`、エラー接頭辞、既定のセッション名を変えます。プロファイルは
設定/状態/データを `~/.config/zs`、`~/.local/state/zs`、`~/.local/share/zs` に移します。
ピア側も同じコマンド名にするか、`ZJT_REMOTE_CMD` を設定してください。

別のチェックアウトを指す `zjt` は上書きしません。本当に置き換えるときだけ `--force` を付けてください。

Windows は WSL2 を使ってください。ネイティブ Windows は非対応です。詳細は [可搬性 → Windows](docs/ja/PORTABILITY.md#windows) を参照。`zjt serve` のバイナリは Windows でも同期済みリポジトリを読めます。

トラブルシュートの入口は `zjt doctor` だけです。bash のバージョン、不足ツール、ディレクトリ権限、ノード ID、同期リポジトリの状態、アダプタの実行ファイル、cgroup 対応を報告します。

## クイックスタート

```bash
zjt                                   # レイアウトセッションへ入る（無ければ作成）
zjt agent start "ログイン改修"          # 何をしているか
zjt lease take repo:app#src/auth      # 書き込みスコープを確保
zjt task new --to claude@laptop --goal "テストを実行"
zjt task send <task-id>               # ローカルまたはリモートへ配送
zjt ckpt new "ログイン改修"             # 次のセッション用チェックポイント
zjt gate                              # 重い処理を始めてよいか
```

動画で見たい場合: `asciinema play docs/demo.cast`（プレビュー: [`docs/demo-preview.svg`](docs/demo-preview.svg)）。

## 2 台構成

```bash
# 両方にインストールし、名前を付ける
zjt init --name laptop
zjt init --name server

# それぞれの node.conf
#   peer.server = user@host
#   peer.laptop = user@host

zjt sync init --local        # または: zjt sync init <git-remote-url>
zjt sync push
```

状態の交換は git です。共有されるのはイベントログだけで、各ノードは自分のディレクトリにしか書きません。そのため `pull --rebase` が衝突しません。同期操作（リース、ディスパッチ、状態照会）は SSH 越しの `k=v` 行プロトコルです。

相手側の鍵にシェルを与えないよう制限します。

```
command="zjt rpc serve",no-pty,no-agent-forwarding ssh-ed25519 AAAA... zjt
```

## コマンド

| コマンド | 用途 |
|---|---|
| `zjt init` | ノード初期化、またはバンドルの取り込み |
| `zjt export` | 認証情報を含まない移行バンドルの書き出し |
| `zjt doctor` | プラットフォームと設定の検査（`--json`） |
| `zjt layout` | レイアウト: `enter` `repair` `list` `status` `kill` |
| `zjt adapter` | アダプタ: `list` `show` `detect` `run` |
| `zjt agent` | レジストリ: `start` `done` `block` `note` `status` |
| `zjt task` | タスク: `new` `list` `show` `send` `wait` `done` |
| `zjt lease` | 書き込みリース: `take` `free` `status` `break` |
| `zjt outbox` | 送信待ち: `list` `add` `flush` `drop` |
| `zjt ckpt` | チェックポイント: `new` `list` `show` `done` `lint` |
| `zjt rpc` | マシン間呼び出し: `serve` `call` |
| `zjt sync` | イベントリポジトリ: `init` `status` `pull` `push` |
| `zjt peer` | ピア: `add` `list`（到達性チェック）`remove` |
| `zjt wt` | ワークツリー: `new` `ls` `path` `rm` |
| `zjt gate` | リソース判定（`--json` / `--quiet`） |
| `zjt heavy` | 制限付きで重い処理を実行 |
| `zjt digest` | 読み取り専用のセッション一覧・検索（Python 3 が必要） |

終了コード: `0` 成功、`2` 引数エラー、`3` リースまたは赤ゲートによる拒否、`4` 相手に到達不能。

## ディレクトリ

| 用途 | 既定 | 同期 |
|---|---|---|
| 設定 | `${XDG_CONFIG_HOME:-~/.config}/zjt` | `zjt export` で移行 |
| 状態 | `${XDG_STATE_HOME:-~/.local/state}/zjt` | しない |
| データ | `${XDG_DATA_HOME:-~/.local/share}/zjt` | git（`sync/`） |

いずれも `ZJT_CONFIG_DIR` / `ZJT_STATE_DIR` / `ZJT_DATA_DIR` で上書きできます。

## JSON 出力

```bash
zjt agent status --json
zjt task list --json
zjt outbox list --json
zjt sync status --json
zjt gate --json
```

出力は素の JSON です。生成に `jq` も Python も要りません。

## ドキュメント

- [アーキテクチャ](docs/ja/ARCH.md) · [English](docs/ARCH.md) · [简体中文](docs/zh-CN/ARCH.md) · [한국어](docs/ko/ARCH.md)
- [スコープ](docs/ja/SCOPE.md) · [English](docs/SCOPE.md) · [简体中文](docs/zh-CN/SCOPE.md) · [한국어](docs/ko/SCOPE.md)
- [契約](docs/ja/CONTRACTS.md) · [English](docs/CONTRACTS.md) · [简体中文](docs/zh-CN/CONTRACTS.md) · [한국어](docs/ko/CONTRACTS.md)
- [可搬性](docs/ja/PORTABILITY.md) · [English](docs/PORTABILITY.md) · [简体中文](docs/zh-CN/PORTABILITY.md) · [한국어](docs/ko/PORTABILITY.md)
- [ロードマップ](docs/ROADMAP.md)（英語） · [拡張](docs/EXTENSIONS.md)（英語） · [MCP/A2A 相互運用](docs/INTEROP.md)（英語） · [互換性](docs/COMPATIBILITY.md)（英語） · [Gitea の使い方](docs/GITEA.md)（英語） · [エージェント編成](docs/ORCHESTRATION.md)（英語）

## コントリビューション

[CONTRIBUTING.ja.md](CONTRIBUTING.ja.md) を参照してください（[English](CONTRIBUTING.md) · [简体中文](CONTRIBUTING.zh-CN.md) · [한국어](CONTRIBUTING.ko.md)）。セキュリティ: [SECURITY.md](SECURITY.md)。コミュニティ規範: [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。議論とフィードバックは [LINUX DO](https://linux.do/) コミュニティでも行っています。

## ライセンス

[MIT](LICENSE)