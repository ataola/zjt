# 可移植性

> 目标：Linux / macOS / NAS 上「clone → init → doctor → 能用」，不要求 root，不要求同一个用户名。

[English](../PORTABILITY.md) | **简体中文** | [日本語](../ja/PORTABILITY.md) | [한국어](../ko/PORTABILITY.md)

## 平台支持

| 平台 | CLI 核心 | `zjt serve` | 状态 |
|---|---|---|---|
| Linux x86_64 | 支持 | 支持 | 主力；有 CI |
| Linux arm64 | 支持 | 支持 | 核心未在 ARM 实测 |
| NAS（Linux） | 支持 | 支持 | 有文档；常缺 tmux |
| macOS Intel / Apple Silicon | 支持 | 支持 | 按 bash 3.2 写；**暂无 CI** |
| Windows WSL2 | 支持 | 支持 | 推荐路径 |
| Windows 原生 | 不支持 | 仅二进制 | 用 WSL |
| FreeBSD / Termux 等 | 未知 | 自行编译 | 社区支持 |
| 容器（Linux） | 支持 | 支持 | 已实测 |

Windows 用 WSL2；原生 cmd/PowerShell 不支持。`zjt serve` 二进制可在 Windows 上读同步后的仓。

## 硬性要求

| 项 | 要求 | 缺了会怎样 |
|---|---|---|
| bash | 3.2+ | 入口直接不启动（不用关联数组、不用 `mapfile`） |
| coreutils | `date` `od` `tar` `awk` `tr` `find` | 事件与配置读写失效 |
| 可写目录 | 三个 `ZJT_*_DIR` | `doctor` 报失败 |

## 可选能力

| 能力 | 缺了降级成 |
|---|---|
| `tmux` | 有 screen 就用 screen；否则无布局会话 |
| `screen` | 降级为 headless：无布局会话，但 `agent` / `task` / `lease` / `rpc` 照常 |
| `git` | 只能单机；`sync` 不可用 |
| `ssh` | 只能单机；`peer.*` 与远端 `task send` 不可用 |
| cgroup | `doctor` 提示；不做资源限制 |
| `python3` | `zjt digest` 不可用；其余命令照常 |

## 平台清单

### Linux

- 标准路径即可；NAS 上把 `ZJT_STATE_DIR`、`ZJT_DATA_DIR` 指到数据卷。
- 可选：systemd user timer 跑 `zjt sync pull`。

### macOS

- 自带 bash 是 3.2：**不要用** `mapfile`、关联数组、`${var,,}`（`tests/run.sh` 会挡住）。
- `readlink -f` 不存在；`bin/zjt` 用循环解析软链。
- `date -u +%Y-%m-%dT%H:%M:%SZ` 可用；不要用 GNU 专有参数。

### NAS（Synology / TrueNAS / OMV）

- SSH 可能默认关闭。开启后确认非交互 shell 的 `PATH` 里有 `zjt`。
  最稳的是在 `node.conf` 记录绝对路径，或在对端写 `command="/usr/local/bin/zjt rpc serve"`。
- 家目录可能不持久：`ZJT_STATE_DIR`、`ZJT_DATA_DIR` 指到卷上。
- 通常没有 tmux，没有布局会话是预期行为。
- 用自带的任务计划跑 `zjt sync pull && zjt sync push`，不要装 cron 之外的东西。

### Windows

**用 WSL2。原生 Windows 不是支持目标。**

不建议原生的原因：

- 核心是 bash 3.2 + POSIX 工具。`cmd`/PowerShell 没有等价的 POSIX 路径、软链、执行位、信号和进程组语义。
- `tmux` / `screen` 原生不存在；布局层得另写一套程序。
- Git Bash / MSYS2 / Cygwin 是兼容层：路径（`/c/...`）、换行、执行位、信号都会变；未测试，不提供支持。
- 为 Windows 重写 CLI（PowerShell 或 Go）等于第二套实现，会和 bash 核心漂移，维护成本翻倍。

WSL2 安装：

```powershell
wsl --install -d Ubuntu     # 管理员 PowerShell，之后重启
```

```bash
# 在 WSL 里，不要放 /mnt/c
sudo apt install -y git openssh-client tmux python3
git clone <仓库> ~/work/zjt
~/work/zjt/scripts/install.sh
zjt init --name wsl && zjt doctor
```

工作副本放 Linux 文件系统（`~/work/...`）。`/mnt/c` 是 9p 挂载：慢，而且权限和换行行为不同。

坑：

- **CRLF**：保持 `core.autocrlf=false`，让 `.gitattributes` 生效；带 CRLF 的脚本会报 `bad interpreter`。
- **路径**：`layout.conf` / `node.conf` 里不要混用 `C:\...` 和 `/mnt/c/...`，只用 Linux 路径。
- **SSH key**：放 WSL 的 `~/.ssh`，不是 Windows 的；`peer` 和 `sync` 看不到 Windows 钥匙串。
- **网页视图**：WSL2 会转发 `localhost`，Windows 浏览器打开 `http://localhost:8787` 即可。原生 `zjt-serve-windows-amd64.exe` 能读同步仓，但不能替代 CLI 核心。
- **配置换行**：用写 LF 的编辑器。

不支持：原生 `cmd` / PowerShell、Git Bash / MSYS2、Cygwin。欢迎提供这些环境的信息，但不构成支持承诺。

## 换机流程（三步）

```bash
# 旧机
zjt export -o /tmp/zjt-node.tar.gz

# 新机
zjt init --import /tmp/zjt-node.tar.gz --name newbox
zjt doctor
```

- 包内只有 `node.conf`、`layout.conf`、`adapters/`，**没有凭据**。
- 导入会重新生成节点 id；`doctor` 会核对只有一个 id。
- 按新环境改对端地址：`peer.<名字> = <ssh 目标>`。

## 双机验收

```bash
printf 'op=ping\n'         | zjt rpc call server
printf 'op=capabilities\n' | zjt rpc call server
zjt task new --to echo@server --goal "hello"
zjt task send <单号>          # 应完成
```

对端离线时，`task send` 必须返回 `4`、任务保持 `queued`、并进待发队列；不会重试风暴。

## 自动化

可选的定时器让待发队列和事件仓自己动起来，不需要常驻进程。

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

没有事做时定时器是空转：没配远端时 `sync pull` / `sync push` 直接跳过，不报错。

## 打包

- 源码 tarball + `scripts/install.sh`；不发 npm 包，不依赖包管理器。
- 提供容器镜像，作为 NAS 的便利入口，永不作为主路径。
- Homebrew tap 在计划中。

**容器（NAS 或任何 Docker 主机）**

```bash
docker build -t zjt:latest .
docker run --rm -it \
  -v "$PWD/zjt-data:/data" \
  -v "$HOME/.ssh:/root/.ssh:ro" \
  zjt:latest
```

镜像里装了 bash、git、ssh、tmux、screen、jq、python3，并设好
`ZJT_CONFIG_DIR=/data/config`、`ZJT_STATE_DIR=/data/state`、
`ZJT_DATA_DIR=/data/data`，一个卷装下三者。见 `docker-compose.example.yml`。

最后核对：2026-12-09。