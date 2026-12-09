# 架构

> 一句话：**薄分派器 + 一命令一文件 + 追加式事件日志**。没有守护进程，没有数据库，没有必需的网络。

[English](../ARCH.md) | **简体中文** | [日本語](../ja/ARCH.md) | [한국어](../ko/ARCH.md)

## 分层

```
bin/zjt            入口：找到自己、确定目录、分派
libexec/zjt-*      子命令：一个文件一件事
lib/zjt_lib.sh     共享函数：配置、事件、注册表
adapters/*.conf    AI CLI 的声明式描述
```

`bin/zjt` 只做分派。新增子命令就是新增 `libexec/zjt-<名字>`，入口不用改。私有或第三方命令放 `ZJT_EXTRA_PATH`（默认 `~/.config/zjt/libexec`），它在仓库自带的 `libexec/` 之后搜索，所以扩展无法覆盖内核命令。

## 三个目录，三种命运

| 目录 | 内容 | 谁写 | 跨机 |
|---|---|---|---|
| `$ZJT_CONFIG_DIR` | `node.conf`、`layout.conf`、`adapters/` | 人 | 用 `zjt export` 搬 |
| `$ZJT_STATE_DIR` | `leases/`、`run/`（含 `outbox/`） | 机器 | **永不** |
| `$ZJT_DATA_DIR/sync` | `events/`、`tasks/`、`checkpoints/` | 机器 | git |

配置缺失不是错误：布局会回落到仓库里的 `config/layout.example.conf`。这个回落就是「clone 下来就能在新机器跑」的前提。

## 节点身份

- `zjt init` 生成随机 id（日期 + 8 字节随机），不从 hostname 推导。
- 克隆磁盘、复制配置会带出同一个 id；`zjt doctor` 检查 `node.conf` 里只有一个 id。
- `zjt init --import` 永远重新生成 id。设备包只带布局、适配器、对端，不带身份。

## 事件日志

每个节点只写 `events/<自己的 id>/<YYYY-MM>.tsv`，固定 7 列：

```
ts  kind  agent  parent  task  scope  note
```

- 两台机器永远不会写同一个文件，所以 git 合并不会冲突，`pull --rebase` 是安全的。
- 注册表是 fold：按时间排序，取每个 `agent` 的最后一条 `kind`。
- 只追加，不改旧行；按月分文件控制增长。

为什么用 TSV 而不是 JSONL：bash 3.2 没有 JSON 解析器，v0.1 拒绝依赖 `jq` 或 Python。字段固定、值里不允许制表符和换行，`awk -F'\t'` 就能折叠。JSON 只是**输出**格式（`--json`），从不用作存储格式。

## 租约（advisory）

- 存在 `$ZJT_STATE_DIR/leases/<slug>.lease`，键：`scope`、`holder`、`taken`、`expiry`。
- 只保证「按约定不并发写」。agent 无视它照样能写。**真正的强制只有 `zjt wt` 和文件权限。**
- 默认 TTL 900 秒，到期可被接管；`zjt lease break` 是人工拆锁。
- 一个 scope 的权威就是持有租约文件的那台机器，没有分布式共识。

## 跨机

- 同步动作走 `zjt rpc`：SSH 的 stdin/stdout 上的 `k=v` 行协议。
- 异步状态走 `zjt sync`：git 事件仓。
- 没有守护进程、没有 HTTP、没有消息队列。对端不可达时任务保持 `queued`，不会重试风暴。

## 失败与退避（v0.2）

- 不可达时任务进 `$ZJT_STATE_DIR/run/outbox/`。
- `zjt outbox flush` 按 5m → 15m → 45m → 2h → 6h → 12h → 24h 退避重试；`--force` 忽略退避。
- 退避状态只在本机：换一台机器不会继承「已经重试了几次」。

## 资源闸门（v0.2）

- `zjt gate` 只读 PSI `avg10`：io 20/50、cpu 30/80、memory 20/60（黄/红）。
- 红灯 exit 3。没有 PSI 的平台（macOS）不做判断，直接放行并说明。
- `zjt heavy` 先过闸门，再套 `MemoryMax` / `CPUQuota` / `nice` / `ionice`；没有 systemd 只用 `nice`。

## 把复杂度关在门外

- 没有插件运行时：扩展就是名字对得上的可执行文件。
- 没有配置语言：`key = value`，`#` 注释。
- 没有带版本的状态迁移：v0.1 的目录就是最终目录，字段只加不改名。

最后核对：2026-12-09，与 `libexec/`、`lib/zjt_lib.sh` 实测一致。