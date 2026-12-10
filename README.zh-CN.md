<p align="center"><img src="assets/logo.png" width="120" alt="zjt logo"></p>

<h1 align="center">zjt</h1>

<p align="center"><strong>AI 时代的瑞士军刀。</strong></p>

<p align="center">一个入口装下多个 AI CLI：一个 tmux 会话、跨机器跟随你的状态、按 scope 的写路权，让两个 agent 不同时改同一处。</p>

<p align="center">
  <img alt="license: MIT" src="https://img.shields.io/badge/license-MIT-blue">
  <img alt="bash 3.2+" src="https://img.shields.io/badge/bash-3.2%2B-4EAA25">
  <img alt="platforms: Linux, macOS, WSL" src="https://img.shields.io/badge/platforms-Linux%20%7C%20macOS%20%7C%20WSL-lightgrey">
  <img alt="docs: EN, ZH, JA, KO" src="https://img.shields.io/badge/docs-EN%20%7C%20ZH%20%7C%20JA%20%7C%20KO-orange">
</p>

[English](README.md) | **简体中文** | [日本語](README.ja.md) | [한국어](README.ko.md)

## 为什么存在

同时用多个 AI CLI 时，每台机器都会遇到同样三个问题：布局靠手写、不知道另一个 agent 在干什么、换台机器要重建一遍。zjt 只解决这三件事，不做别的。

它刻意做得很薄：一个分派器，一个子命令一个文件，状态是纯文本，没有守护进程、没有数据库、不需要账号。

<p align="center"><img src="docs/architecture.svg" alt="two nodes connected by ssh rpc and a git event repository" width="820"></p>

## zjt 站在哪一层

| | 代表 | 给你什么 | 不给你什么 |
|---|---|---|---|
| 编排框架 | LangGraph、CrewAI、AutoGen | agent 图、消息传递、工具路由 | 让现成 CLI 跨机器共处的地方 |
| Agent 平台 | Dify、n8n、Flowise | 可视化流程、托管运行时、界面 | 脱离该平台的自由 |
| 终端 agent | Claude Code、Codex、OpenCode、Aider | 一个仓库里的一个强 agent | agent 之间、机器之间的协作 |
| **zjt** | 本仓库 | 为**现成 CLI** 提供布局、共享状态、advisory 租约、派单与断点 | agent 运行时、模型网关、界面 |

想要图形化编排，用平台；只想要一个 agent，用终端 agent。zjt 是它们中间的那一层。

<p align="center"><img src="docs/zjt-demo.gif" alt="zjt demo: a lead dispatches tasks, then the read-only web view" width="820"></p>
<p align="center"><sub>13 秒：lead 派两个任务、一个失败，然后是只读网页视图。</sub></p>

## 它不是什么

- **不是模型，也不是中转。** zjt 只负责启动和协调 CLI，自己从不调用模型。
- **不是调度守护进程。** 没有常驻服务、没有数据库、没有队列。
- **不是强制锁。** 租约是约定；真正的边界是工作树与文件权限。

## 特性

- **布局** —— 固定窗口的 tmux 会话，一个窗口一个 AI CLI；没有 tmux 时用 screen，两者都没有才降级为 headless。
- **适配器** —— 每个 CLI 一个声明式文件（`binary`、一次性调用参数、信任级别）。未知 CLI 走通用适配器。
- **登记** —— `start` / `done` / `block` / `note`，由追加式事件日志折叠出当前状态。
- **派单** —— 用 `agent@node` 寻址；同一条命令在本地和 SSH 远端行为一致。
- **租约** —— 按 scope 的 advisory 写锁，带 TTL。真正的隔离靠工作树和文件权限，不靠租约。
- **待发队列** —— 远端不可达时入队，按 5m → 24h 指数退避重试。
- **断点** —— 编号 `C-XXXX` 的交接笔记，存在同步的事件仓里。
- **资源闸门** —— 基于 PSI 的绿/黄/红判定，外加带 cgroup 限制的 `heavy` 运行器。
- **工作树** —— 一任务一隔离目录。
- **JSON 输出** —— 所有列表命令支持 `--json`，但从不强制依赖 `jq`。
- **可选网页视图** —— 从事件仓只读展示时间线、任务与租约；`zjt serve --demo` 用样例数据直接看。
- **会话盘点** —— 只读扫描本地各 AI 会话（Claude/Codex/Pi 的 JSONL 与 OpenCode 的 sqlite），输出清单与检索（可选，需要 Python 3）。

## 环境要求

| 必需 | 可选（缺了只降级） |
|---|---|
| bash 3.2+（macOS 自带即可）、coreutils | `tmux` 或 `screen`（布局）、`git`（同步）、`ssh`（双机）、cgroup（资源限制） |

不需要 root、不需要常驻服务、不需要包管理器。

## 安装

```bash
git clone <本仓库> ~/work/zjt
~/work/zjt/scripts/install.sh    # 软链到 ~/.local/bin，写入配置示例
zjt init --name "$(hostname)"
zjt doctor
```

**自定义命令名与 profile**

```bash
./scripts/install.sh --name zs --profile zs   # 命令叫 zs，目录独立
zs init --name mybox
```

别名会改 banner、`--version`、错误前缀和默认会话名。profile 把配置/状态/数据放到
`~/.config/zs`、`~/.local/state/zs`、`~/.local/share/zs`。对端要用同名命令，或设置 `ZJT_REMOTE_CMD`。

安装脚本不会覆盖指向其他目录的 `zjt`；确需替换才加 `--force`。

Windows 用 WSL2；原生 Windows 不支持，原因与坑见 [可移植性 → Windows](docs/zh-CN/PORTABILITY.md#windows)。`zjt serve` 二进制仍可在 Windows 上读同步后的仓。

排障只认 `zjt doctor`：它会报告 bash 版本、缺失工具、目录权限、节点身份、同步仓状态、适配器可执行文件与 cgroup 支持。

## 快速上手

```bash
zjt                                   # 进入（不存在则创建）布局会话
zjt agent start "改登录"               # 我在干什么
zjt lease take repo:app#src/auth      # 占用一个写 scope
zjt task new --to claude@laptop --goal "跑测试"
zjt task send <单号>                   # 本地或远端派发
zjt ckpt new "登录改造"                # 给下个会话留断点
zjt gate                              # 现在能不能起重活
```

想先看效果：`asciinema play docs/demo.cast`（预览图 [`docs/demo-preview.svg`](docs/demo-preview.svg)）。

## 双机

```bash
# 两台机器各自安装后命名
zjt init --name laptop
zjt init --name server

# 各自的 node.conf
#   peer.server = user@host
#   peer.laptop = user@host

zjt sync init --local        # 或：zjt sync init <git 远端地址>
zjt sync push
```

状态交换走 git；共享的只有事件日志，且每个节点只写自己的目录，所以 `pull --rebase` 不会冲突。同步类操作（租约、派单、查状态）走 SSH，用 k=v 行协议。

给对端 key 加限制，让它拿不到 shell：

```
command="zjt rpc serve",no-pty,no-agent-forwarding ssh-ed25519 AAAA... zjt
```

## 子命令

| 命令 | 作用 |
|---|---|
| `zjt init` | 初始化节点，或导入设备包 |
| `zjt export` | 导出无凭据设备包（换机用） |
| `zjt doctor` | 平台与配置体检（`--json`） |
| `zjt layout` | 会话布局：`enter` `repair` `list` `status` `kill` |
| `zjt adapter` | 适配器：`list` `show` `detect` `run` |
| `zjt agent` | 登记：`start` `done` `block` `note` `status` |
| `zjt task` | 派单：`new` `list` `show` `send` `wait` `done` |
| `zjt lease` | 写路权：`take` `free` `status` `break` |
| `zjt outbox` | 待发队列：`list` `add` `flush` `drop` |
| `zjt ckpt` | 断点：`new` `list` `show` `done` `lint` |
| `zjt rpc` | 跨机调用：`serve` `call` |
| `zjt sync` | 事件仓：`init` `status` `pull` `push` |
| `zjt peer` | 对端：`add` `list`（可达性探测）`remove` |
| `zjt wt` | 工作树：`new` `ls` `path` `rm` |
| `zjt gate` | 资源判定（`--json` / `--quiet`） |
| `zjt heavy` | 受限运行重活 |
| `zjt digest` | 只读会话盘点与检索（需要 Python 3） |

退出码：`0` 成功，`2` 参数错，`3` 被租约或红灯拒绝，`4` 远端不可达。

## 目录

| 用途 | 默认位置 | 是否同步 |
|---|---|---|
| 配置 | `${XDG_CONFIG_HOME:-~/.config}/zjt` | 用 `zjt export` 搬 |
| 状态 | `${XDG_STATE_HOME:-~/.local/state}/zjt` | 永不 |
| 数据 | `${XDG_DATA_HOME:-~/.local/share}/zjt` | git（`sync/`） |

三者都可用 `ZJT_CONFIG_DIR` / `ZJT_STATE_DIR` / `ZJT_DATA_DIR` 覆盖。

## JSON 输出

```bash
zjt agent status --json
zjt task list --json
zjt outbox list --json
zjt sync status --json
zjt gate --json
```

输出是纯 JSON，生成它不需要 `jq` 或 Python。

## 文档

- [架构](docs/zh-CN/ARCH.md) · [English](docs/ARCH.md) · [日本語](docs/ja/ARCH.md) · [한국어](docs/ko/ARCH.md)
- [范围](docs/zh-CN/SCOPE.md) · [English](docs/SCOPE.md) · [日本語](docs/ja/SCOPE.md) · [한국어](docs/ko/SCOPE.md)
- [契约](docs/zh-CN/CONTRACTS.md) · [English](docs/CONTRACTS.md) · [日本語](docs/ja/CONTRACTS.md) · [한국어](docs/ko/CONTRACTS.md)
- [可移植性](docs/zh-CN/PORTABILITY.md) · [English](docs/PORTABILITY.md) · [日本語](docs/ja/PORTABILITY.md) · [한국어](docs/ko/PORTABILITY.md)
- [路线图](docs/ROADMAP.md)（英文） · [扩展](docs/EXTENSIONS.md)（英文） · [MCP/A2A 互操作](docs/INTEROP.md)（英文） · [兼容性](docs/COMPATIBILITY.md)（英文） · [Gitea 用法](docs/GITEA.md)（英文） · [Agent 编排](docs/ORCHESTRATION.md)（英文）

## 参与

见 [CONTRIBUTING.zh-CN.md](CONTRIBUTING.zh-CN.md)（[English](CONTRIBUTING.md) · [日本語](CONTRIBUTING.ja.md) · [한국어](CONTRIBUTING.ko.md)）。安全问题：[SECURITY.md](SECURITY.md)。社区约定：[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。讨论与反馈也会发在 [LINUX DO](https://linux.do/) 社区。

## 许可

[MIT](LICENSE)