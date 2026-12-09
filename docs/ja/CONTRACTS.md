# 契約

> 変更する前にすり合わせるべき事項です。

[English](../CONTRACTS.md) | [简体中文](../zh-CN/CONTRACTS.md) | **日本語** | [한국어](../ko/CONTRACTS.md)

## 1. サブコマンド = 実行ファイル

- `zjt xxx` は `libexec/zjt-xxx` にディスパッチし、無ければ `ZJT_EXTRA_PATH` を探します。
- 短い/長いフラグは等価: `zjt -h` / `zjt --help`。新しいサブコマンドは `usage()` と `README.md` の両方に登録します。
- 終了コード: `0` 成功、`2` 引数エラー、`3` リースまたは赤ゲートによる拒否、`4` 相手に到達不能、`124` タイムアウト（`task wait`）。それ以外はサブコマンド固有です。

## 2. 設定は `key = value`

- 1 行 1 つの `key = value`、`#` はコメント、ドット付きキーで階層を表します（`window.1.name`、`peer.mac`）。
- YAML/TOML/JSON は使いません。bash 3.2 にパーサが無く、依存が 1 つ増えるたびに壊れ方が増えます。
- 空値は有効です（`command =` はコマンド無し）。

## 3. 3 つのディレクトリを混ぜない

| 変数 | 既定 | 規則 |
|---|---|---|
| `ZJT_CONFIG_DIR` | `~/.config/zjt` | 人が編集。`zjt export` で移動 |
| `ZJT_STATE_DIR` | `~/.local/state/zjt` | マシンローカル。消せば既定に戻る。git に入れない（`leases/`、`run/outbox/`） |
| `ZJT_DATA_DIR` | `~/.local/share/zjt` | イベントリポジトリのみ（`sync/`、`events/ tasks/ checkpoints/`） |

書き込むサブコマンドは必ずどれに書くかを判定します。設定を状態ディレクトリに置かず、実行データを設定ディレクトリに置きません。

## 4. イベント形式は凍結

```
ts \t kind \t agent \t parent \t task \t scope \t note
```

- `ts` は UTC ISO 8601、`kind` は下表、空フィールドも桁を占めます。
- 値にタブと改行は禁止。`zjt_event` が空白に置換します。
- 新しい `kind` の追加は可、列順の変更は不可。

| kind | 意味 |
|---|---|
| `start` / `done` / `block` / `note` | エージェント状態 |
| `task.new` / `task.run` / `task.done` / `task.failed` / `task.queued` | タスクのライフサイクル |

## 5. アダプタ

```ini
name = claude
binary = claude
detect = claude --version
oneshot.args = -p {prompt}
result.capture = stdout
env_pass = ANTHROPIC_API_KEY
trust = elevated
```

- `oneshot.args` は空白で分割され、**`{prompt}` は 1 引数として独立**している必要があります（文字列に埋め込むと空白入りの目標が壊れます）。
- `env_pass` は助言のみ。zjt は値を保存も読み取りもしません。
- `trust`: `untrusted`（公開内容のみ）/ `standard` / `elevated`（内部ネットワークと資格情報に触れてよい）。

## 6. RPC プロトコル

要求と応答は `k=v` 行です。要求は `op=` で始まり、応答は `ok=1` または `ok=0` で始まります。

| op | 入力 | 備考 |
|---|---|---|
| `ping` | — | 死活確認 |
| `capabilities` | — | ノード名、proto、OS、mux、cgroup |
| `status` | — | 相手のレジストリ |
| `lease.take` | `scope` `holder` `ttl` | 拒否は `ok=0` |
| `lease.free` | `scope` `holder` | |
| `task.dispatch` | `id` `to` `scope` `goal` `acceptance` | 保存して実行 |

## 7. バージョンと互換性

- バージョンは `bin/zjt` の `ZJT_VERSION` のみ。リリースは `v*` タグ。
- `proto=1` は安定。op の追加は互換、削除や意味変更は proto を上げます。
- ディレクトリ構造、イベント列、設定キーは公開契約です。変更前に issue を立ててください。

## 8. アウトボックスとチェックポイント

- アウトボックスは `$ZJT_STATE_DIR/run/outbox/<task-id>`、キーは `task` `peer` `attempts` `next_at`。
  バックオフは固定: 5 分 → 15 分 → 45 分 → 2 時間 → 6 時間 → 12 時間 → 24 時間。`next_at` は epoch 秒。
- キューは**同期しません**。別マシンに再試行回数は引き継がれません。タスク本体は同期されるので見えます。
- チェックポイントは `$ZJT_DATA_DIR/sync/checkpoints/<C-XXXX>.md` に置き、`zjt sync` で移動します。
  ID は `C-` + ランダム 2 バイト（大文字）。本文予算は 60 行で、超えると `zjt ckpt lint` が失敗します。

## 9. リソースゲート

- `zjt gate` は PSI `avg10` のみ。しきい値は `config/gate.conf` のキー（リソースごとに黄/赤）。
- 赤は `exit 3`。PSI の無いプラットフォームは判定せず、失敗もしません。
- `zjt heavy` は systemd 無しでも動く必要があります: systemd-run scope → nice + ionice → nice。

## 10. JSON 出力

- `--json` は stdout に 1 つの JSON 値だけを出力します。
- 生成に `jq` も Python も不要。数値は数値のまま、欠損は `null`。
- JSON は出力専用で、ディスク上は `key = value` と TSV のままです。

## 11. コミット規約

- 1 コミット 1 トピック。`CHANGELOG.md` に「なぜ」を書きます。
- shell を変えたら `bash -n` と `tests/run.sh`。両方通してからコミットします。
- 資格情報、内部アドレス、個人パスをリポジトリに入れません。

最終確認: 2026-12-09。