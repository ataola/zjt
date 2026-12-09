# ARCH — 结构与状态模型

> 一句话：**薄壳 + 子命令脚本 + 追加日志**。没有守护进程，没有数据库，没有必需的网络。

## 一、四层

```
bin/zjt            入口：找自己、定目录、分派
libexec/zjt-*      子命令：每个文件一件事
lib/zjt_lib.sh     共享函数：配置读写、事件、注册表
adapters/*.conf    AI CLI 的声明式描述
```

`bin/zjt` 只做分派，不放业务逻辑。要加子命令就加一个 `libexec/zjt-xxx`，主命令不用动。
私有或第三方子命令放 `ZJT_EXTRA_PATH`（默认 `~/.config/zjt/libexec`），
优先级低于仓库自带的 `libexec/`，所以扩展不会覆盖内核。

## 二、三个目录，三种生命周期

| 目录 | 内容 | 谁写 | 是否跨机 |
|---|---|---|---|
| `$ZJT_CONFIG_DIR` | `node.conf`、`layout.conf`、`adapters/` | 人 | 用 `zjt export` 搬 |
| `$ZJT_STATE_DIR` | `leases/`、`run/`（含 `outbox/`） | 机器 | **永不** |
| `$ZJT_DATA_DIR/sync` | `events/`、`tasks/`、`checkpoints/` | 机器 | git |

配置缺失不报错：布局回落仓库里的 `config/layout.example.conf`，这一步是「换台机器也能跑」的前提。

## 三、节点身份

- `zjt init` 生成随机 id（日期 + 8 字节随机），**不从 hostname 推导**。
- 克隆磁盘、复制配置都会带出同一个 id；`zjt doctor` 检查 `node.conf` 里只有一个 id。
- `zjt init --import` 导入别人的设备包时**强制换新 id**——包只带布局、适配器、对端，不带身份。

## 四、事件日志

每节点只写 `events/<自己的 id>/<YYYY-MM>.tsv`，固定 7 列：

```
ts  kind  agent  parent  task  scope  note
```

- 因为两台机器写的是不同文件，git 合并永远不冲突，可以直接 `pull --rebase`。
- 注册表是 fold：按 ts 排序，取每个 `agent` 的最后一条 `kind`。
- 追加写，不改旧行；日志膨胀靠按月分文件控制。

为什么用 TSV 而不是 JSONL：bash 3.2 没有 JSON 解析器，v0.1 不想引入 `jq`/`python3`。
字段固定、值里禁止制表符与换行，`awk -F'\t'` 就能折叠。JSON 输出会在 v0.2 作为可选格式加回。

## 五、租约（advisory）

- 文件在 `$ZJT_STATE_DIR/leases/<slug>.lease`，键：`scope`、`holder`、`taken`、`expiry`。
- 只保证「按约定不并发写」；agent 无视它照样能写。**真正的强制只有 `zjt wt` 与文件权限。**
- 默认 TTL 900 秒，到期可被接管；人工拆锁 `zjt lease break`。
- 每个 scope 的权威就是它所在地那台机器（本地文件即权威），不做分布式共识。

## 六、跨机

- 同步操作走 `zjt rpc`：k=v 行协议，ssh 的 stdin/stdout。
- 异步状态走 `zjt sync`：git 事件仓。
- 没有 daemon，没有 HTTP，没有队列。对端不可达时派单保持 `queued` 并记事件，不做自动重放风暴。

## 七、失败与退避（v0.2）

- 远端不可达时，单子保持 `queued`，并进 `$ZJT_STATE_DIR/run/outbox/`。
- `zjt outbox flush` 按 5m → 15m → 45m → 2h → 6h → 12h → 24h 退避重发；`--force` 忽略退避。
- 退避状态只在本地，不跨机：换一台机器不会继承「上次重试到第几次」。

## 八、资源闸门（v0.2）

- `zjt gate` 读 PSI `avg10`：io 20/50、cpu 30/80、mem 20/60（黄/红）。
- 红灯 exit 3；没有 PSI 的平台（macOS）不判断，直接放行并说明。
- `zjt heavy` 先过闸门，再套 `MemoryMax` / `CPUQuota` / `nice` / `ionice`；没有 systemd 就只跑 nice。

## 九、把复杂度关在门外

- 没有插件运行时：扩展就是「同名的可执行文件」。
- 没有配置语言：`key = value`，注释用 `#`。
- 没有版本化状态迁移：v0.1 的目录就是最终目录，新增字段只加不改。

最后核对：2026-12-09（与 `libexec/`、`lib/zjt_lib.sh` 实测一致）