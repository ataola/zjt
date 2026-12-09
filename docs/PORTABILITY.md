# PORTABILITY — 换一台机器要过哪些检查

> 目标：Linux / macOS / NAS 上「clone → init → doctor → 能用」，不要求 root，不要求同一个用户名。

## 一、硬性要求

| 项 | 要求 | 缺了会怎样 |
|---|---|---|
| bash | 3.2+ | 主命令直接不启动（脚本只用 POSIX 子集 + `local`/数组） |
| coreutils | `date` / `od` / `tar` / `awk` / `tr` / `find` | 事件与配置读写失效 |
| 可写目录 | 三个 `ZJT_*_DIR` | `doctor` 报 fail |

## 二、按需能力（缺了只降级）

| 能力 | 缺了降级成 |
|---|---|
| `tmux` | 无布局会话；`agent` / `task` / `lease` / `rpc` 照常 |
| `screen` | 同上，`layout` 暂不自动接管（v0.2） |
| `git` | 单机可用；`sync` 不可用 |
| `ssh` | 单机可用；`peer.*` 与 `task send` 远端不可用 |
| cgroup | `doctor` 提示；不做资源限制 |

## 三、平台清单

### Linux

- 标准路径即可；NAS 上把 `ZJT_STATE_DIR` / `ZJT_DATA_DIR` 指到数据卷。
- 服务化可选：systemd user timer 跑 `zjt sync pull`。

### macOS

- 自带 bash 是 3.2，**不要用** `mapfile`、关联数组、`${var,,}`（`tests/run.sh` 会挡住）。
- `readlink -f` 不存在：`bin/zjt` 用循环解析软链，不依赖 `-f`。
- `date -u +%Y-%m-%dT%H:%M:%SZ` 可用；不要用 GNU 专有参数。

### NAS（Synology / TrueNAS / OMV）

- SSH 可能默认关闭；开了之后确认非交互 shell 的 `PATH` 里有 `zjt`。
  最稳的做法是在 `node.conf` 里记录绝对路径，或在对端写 `command="/usr/local/bin/zjt rpc serve"`。
- 家目录可能不持久：`ZJT_STATE_DIR`、`ZJT_DATA_DIR` 指到卷上。
- 通常没有 tmux，`layout` 不可用是预期行为。
- 用 NAS 自带的任务计划跑 `zjt sync pull && zjt sync push`，不要装 cron 之外的东西。

## 四、换机流程（固定三步）

```bash
# 旧机
zjt export -o /tmp/zjt-node.tar.gz
# 新机
zjt init --import /tmp/zjt-node.tar.gz --name newbox
zjt doctor
```

- 包内只有 `node.conf`、`layout.conf`、`adapters/`；**没有凭据**。
- 导入会重新生成节点 id（`doctor` 会核对只有一个 id）。
- 对端地址要按新环境改：`peer.<名字> = <ssh 目标>`。

## 五、双机验收

```bash
printf 'op=ping\n'         | zjt rpc call server
printf 'op=capabilities\n' | zjt rpc call server
zjt task new --to echo@server --goal "hello"   # 单号
zjt task send <单号>                            # 回执应为 done
```

断网时 `task send` 应返回 4 且单子保持 `queued`；恢复后重发即可，不自动重试风暴。

## 六、打包

- v0.1 只有 tarball + `scripts/install.sh`；不发布 npm 包，不依赖包管理器。
- 后续：`brew tap`（v0.3）、Docker（只作为 NAS 便利选项，不进主路径）。

最后核对：2026-12-09