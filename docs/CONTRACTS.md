# CONTRACTS — 动这些之前先对齐

## 1. 子命令 = 一个可执行文件

- `zjt xxx` 分派到 `libexec/zjt-xxx`；找不到再看 `ZJT_EXTRA_PATH` 里的同名文件。
- 短参数与长参数等价：`zjt -h` / `zjt --help`；新增子命令要同时在 `usage()` 与 README 登记。
- 退出码：`0` 成功，`2` 参数错，`3` 被租约拒绝，`4` 远端不可达。别的码留给子命令自己定义。

## 2. 配置是 k=v，不是 YAML

- 一行一个 `key = value`，`#` 开头是注释；键名带点表示层级（`window.1.name`、`peer.mac`）。
- 不用 YAML / TOML / JSON：bash 3.2 没有解析器，加一个依赖就多一种坏法。
- 空值合法（`command =` 表示没有命令）。

## 3. 三个目录不许混

| 变量 | 缺省 | 规则 |
|---|---|---|
| `ZJT_CONFIG_DIR` | `~/.config/zjt` | 人可以改；导出带走 |
| `ZJT_STATE_DIR` | `~/.local/state/zjt` | 机器本地；删了回默认；不进 git（含 `leases/`、`run/outbox/`） |
| `ZJT_DATA_DIR` | `~/.local/share/zjt` | 只放事件仓（`sync/`，含 `events/` `tasks/` `checkpoints/`） |

任何子命令要写盘，必须先判断写的是哪一类；状态目录里不许放配置，配置目录里不许放运行数据。

## 4. 事件格式冻结

```
ts \t kind \t agent \t parent \t task \t scope \t note
```

- `ts` 是 UTC ISO8601；`kind` 见下表；空字段也必须占位。
- 值里禁止制表符、换行；写入前由 `zjt_event` 替换成空格。
- 加新 `kind` 可以，改列顺序不行。

| kind | 含义 |
|---|---|
| `start` / `done` / `block` / `note` | agent 状态 |
| `task.new` / `task.run` / `task.done` / `task.failed` / `task.queued` | 单子生命周期 |

## 5. 适配器

```ini
name = claude
binary = claude
detect = claude --version
oneshot.args = -p {prompt}
result.capture = stdout
env_pass = ANTHROPIC_API_KEY
trust = elevated
```

- `oneshot.args` 按空白拆参数，**`{prompt}` 必须独占一个参数**（拼进字符串会拆坏带空格的目标）。
- `env_pass` 只做提示，zjt 不存值、不读取值。
- `trust`：`untrusted`（只跑公开内容）/ `standard` / `elevated`（可碰内网与密钥）。

## 6. rpc 协议

请求与回执都是 k=v 行；请求第一行必须是 `op=`，回执第一行必须是 `ok=1` 或 `ok=0`。

| op | 入参 | 说明 |
|---|---|---|
| `ping` | — | 探活 |
| `capabilities` | — | 节点名、proto、os、mux、cgroups |
| `status` | — | 对端注册表 |
| `lease.take` | `scope` `holder` `ttl` | 被拒回 `ok=0` |
| `lease.free` | `scope` `holder` | |
| `task.dispatch` | `id` `to` `scope` `goal` `acceptance` | 落单并立即执行 |

## 7. 版本与兼容

- 版本号只在 `bin/zjt` 的 `ZJT_VERSION`；发版打 `v*` tag。
- `proto=1` 不变；新增 op 属于兼容变更，删除或改语义必须升 proto。
- 目录结构、事件列、配置文件键名都算公共契约，改之前先开 Issue。

## 8. 待发队列与断点

- 待发队列在 `$ZJT_STATE_DIR/run/outbox/<单号>`：键 `task` `peer` `attempts` `next_at`。
  退避固定 5m → 15m → 45m → 2h → 6h → 12h → 24h；`next_at` 是 epoch 秒。
- 队列**不同步**：换机器不继承「重试到第几次」。单子本体在事件仓，换机器仍能看到。
- 断点在 `$ZJT_DATA_DIR/sync/checkpoints/<C-XXXX>.md`，随 `zjt sync` 走。
  编号规则 `C-` + 2 字节随机（大写）；正文预算 60 行，超出 `zjt ckpt lint` 失败。

## 9. 资源闸门

- `zjt gate` 只看 PSI `avg10`，阈值写死在 `config/gate.conf` 的键里（io/cpu/memory 各黄红两档）。
- 红灯 `exit 3`；无 PSI 的平台不判断、不报错、放行。
- `zjt heavy` 必须能「无 systemd 也能跑」：降级顺序 systemd-run scope → nice+ionice → nice。

## 10. 提交约定

- 一次提交一件事；`CHANGELOG.md` 记一行，说清「为什么」。
- 改 shell 先 `bash -n`，再 `tests/run.sh`；两者都过才提交。
- 不往仓库里放凭据、内网地址、个人路径。

最后核对：2026-12-09