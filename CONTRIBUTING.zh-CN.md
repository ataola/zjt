# 为 zjt 做贡献

感谢你愿意花时间。这个项目由一个人维护、每天在用，所以小而聚焦的改动审得最快。

[English](CONTRIBUTING.md) | **简体中文** | [日本語](CONTRIBUTING.ja.md) | [한국어](CONTRIBUTING.ko.md)

## 动手之前

- **Bug**：用 bug 模板开 issue，贴上 `zjt doctor` 的输出。
- **新功能**：先开 feature request。项目的范围刻意很小，能不能进内核先看 [docs/SCOPE.md](docs/SCOPE.md) 的三条判据。
- **安全问题**：不要开公开 issue，按 [SECURITY.md](SECURITY.md) 私下报。
- **提问**：用 question 模板。

## 开发环境

```bash
git clone <本仓库> ~/work/zjt
cd ~/work/zjt
./scripts/install.sh      # 可选：把 zjt 软链进 ~/.local/bin
bash tests/run.sh         # 全部在临时 HOME 里跑
```

测试不会碰你真实的配置和 tmux 会话：`ZJT_CONFIG_DIR`、`ZJT_STATE_DIR`、`ZJT_DATA_DIR`、`ZJT_SESSION` 都会被改到临时目录。

## 硬性约定

1. **不引入运行时依赖。** bash 3.2 + coreutils 是上限。不要用 `mapfile`、关联数组、`${var,,}`——它们会打断 macOS 自带的 bash。
2. **一个子命令一个文件。** 新命令放 `libexec/zjt-<名字>`，并在 `bin/zjt` 的用法里登记。`bin/zjt` 保持在 300 行以内。
3. **配置与状态分家。** 配置是人写的（`key = value`），状态是机器写的，状态永不进 git。
4. **仓库不放凭据。** 适配器只写环境变量名，从不带值。
5. **无聊胜过聪明。** 需要守护进程、数据库或后台服务的方案，多半属于扩展目录，不属于内核。

## 代码风格

- Shell：两空格缩进，`set -uo pipefail`，函数变量用 `local`，所有展开都加引号。
- 能用 `awk`/`sed` 就别引入 JSON 解析器。
- 面向用户的提示：短、直接、如实说明限制。
- 新子命令必须带：用法头注释、`-h`/`--help`、`README.md` 对应条目。

## 测试

测试就是契约。改完必须两条都过：

```bash
bash -n bin/zjt lib/zjt_lib.sh libexec/* scripts/*.sh tests/*.sh
bash tests/run.sh
```

新行为要在 `tests/run.sh` 里加断言。测试不得依赖网络、时间或宿主机负载。

## 提交

- 一次提交一件事，不要混入无关重构。
- 信息格式：`type: 改了什么、为什么`（type：`feat` `fix` `docs` `chore` `ci` `test`）。
- 用户可见的改动在 `CHANGELOG.md` 的 `Unreleased` 下记一行。
- 动了文档就顺手更新能更新的翻译；更新不了在 PR 里说明即可。

## Pull Request

按模板填写。好的 PR 会：

- 先讲问题，再讲改法；
- 列出实际跑过的命令与看到的结果；
- 行为变了就同步 `README.md`、`docs/`、`CHANGELOG.md`；
- 控制在一口气能审完的大小。

如果改动由 AI agent 完成，在 PR 里写明；责任仍由提交者承担。

## 发版

维护者在 `main` 上打 `vX.Y.Z` 标签发版，CI 会从提交信息生成 Release notes。**已经推送的标签不要移动**，补一个 patch 版本。

## 翻译

翻译文件与英文并排：

- `README.md` → `README.zh-CN.md`、`README.ja.md`、`README.ko.md`
- `CONTRIBUTING.md` → `CONTRIBUTING.zh-CN.md`、`CONTRIBUTING.ja.md`、`CONTRIBUTING.ko.md`
- `docs/*.md` → `docs/{zh-CN,ja,ko}/*.md`

英文是唯一事实源。英文改动时，能同 PR 更新翻译最好；不能就开一个 `documentation` 标签的后续 issue。