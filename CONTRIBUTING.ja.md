# zjt へのコントリビュート

時間を割いてくれてありがとうございます。このプロジェクトは 1 人で維持し、毎日使っています。小さく焦点の合った変更が最も早くレビューされます。

[English](CONTRIBUTING.md) | [简体中文](CONTRIBUTING.zh-CN.md) | **日本語** | [한국어](CONTRIBUTING.ko.md)

## 始める前に

- **バグ**: バグ用テンプレートで issue を作成し、`zjt doctor` の出力を貼ってください。
- **新機能**: まず feature request を立ててください。スコープは意図的に小さく、内核に入るかの判断は [docs/SCOPE.md](docs/SCOPE.md) の 3 つの基準で行います。
- **セキュリティ**: 公開 issue は作らず、[SECURITY.md](SECURITY.md) に従って非公開で報告してください。
- **質問**: question テンプレートを使ってください。

## 開発環境

```bash
git clone <this-repo> ~/work/zjt
cd ~/work/zjt
./scripts/install.sh      # 任意: zjt を ~/.local/bin にリンク
bash tests/run.sh         # すべて一時 HOME で実行
```

テストは実際の設定や tmux セッションに触れません。`ZJT_CONFIG_DIR`、`ZJT_STATE_DIR`、`ZJT_DATA_DIR`、`ZJT_SESSION` は一時ディレクトリへ書き換えられます。

## 守るべきこと

1. **実行時依存を増やさない。** bash 3.2 + coreutils が上限です。`mapfile`、連想配列、`${var,,}` は macOS 標準 bash を壊すので使いません。
2. **サブコマンド 1 つにつきファイル 1 つ。** 新しいコマンドは `libexec/zjt-<name>` に置き、`bin/zjt` の usage に登録します。`bin/zjt` は 300 行未満に保ちます。
3. **設定と状態を分ける。** 設定は人が書き（`key = value`）、状態はマシンが書きます。状態は git に入れません。
4. **リポジトリに秘密情報を置かない。** アダプタは環境変数名だけを書き、値は書きません。
5. **退屈さは賢さに勝る。** デーモン、データベース、常駐サービスが必要な案は、内核ではなく拡張ディレクトリ向きです。

## コードスタイル

- Shell: 2 スペースインデント、`set -uo pipefail`、関数変数は `local`、展開はすべて引用。
- JSON パーサを足す前に `awk`/`sed` で済ませられないか考えてください。
- 利用者向けのメッセージは短く、命令形で、制限は正直に書きます。
- 新しいサブコマンドには、usage のヘッダコメント、`-h`/`--help`、`README.md` の該当行が必要です。

## テスト

テストが契約です。次は両方通す必要があります。

```bash
bash -n bin/zjt lib/zjt_lib.sh libexec/* scripts/*.sh tests/*.sh
bash tests/run.sh
```

新しい挙動には `tests/run.sh` のアサーションを追加してください。テストはネットワーク、時刻、ホストの負荷に依存してはいけません。

## コミット

- 1 コミット 1 トピック。無関係なリファクタを混ぜないでください。
- メッセージ: `type: 何を変えたか、なぜ`（type: `feat` `fix` `docs` `chore` `ci` `test`）。
- 利用者に見える変更は `CHANGELOG.md` の `Unreleased` に 1 行追加します。
- ドキュメントを触ったら、可能な範囲で翻訳も更新してください。できない場合は PR にその旨を書けば構いません。

## Pull Request

テンプレートに記入してください。良い PR は:

- 修正より先に問題を説明する。
- 実際に実行したコマンドと結果を書く。
- 挙動が変わる場合は `README.md`、`docs/`、`CHANGELOG.md` を更新する。
- 一度のレビューで読み切れる大きさに保つ。

AI エージェントが作成した場合は PR に明記してください。責任は提出者にあります。

## リリース

メンテナが `main` に `vX.Y.Z` タグを打つと、CI がコミットメッセージからリリースノートを生成します。**すでに push したタグは動かさないでください**。パッチリリースを切ります。

## 翻訳

翻訳は英語ファイルの隣に置きます。

- `README.md` → `README.zh-CN.md`、`README.ja.md`、`README.ko.md`
- `CONTRIBUTING.md` → `CONTRIBUTING.zh-CN.md`、`CONTRIBUTING.ja.md`、`CONTRIBUTING.ko.md`
- `docs/*.md` → `docs/{zh-CN,ja,ko}/*.md`

英語が唯一の正です。英語が変わったら、可能なら同じ PR で翻訳も更新してください。難しい場合は `documentation` ラベルの issue を立ててください。