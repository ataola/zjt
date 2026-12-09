# CHANGELOG

## v0.2.1

- 补 `config/gate.example.conf`，安装时写一份到配置目录。
- 版本号 0.2.1（v0.2.0 标签早于上面两个文件，不移动已推送的标签）。

## v0.2.0

- `outbox`：远端不可达时自动入队，5m→15m→45m→2h→6h→12h→24h 退避，`flush` 到点重发。
- `ckpt`：断点编号（`C-XXXX`），存事件仓；`lint` 守 60 行正文预算。
- `gate`：读 PSI avg10（io/cpu/mem）判绿黄红，红灯 exit 3；无 PSI 平台直接放行并说明。
- `heavy`：先过闸门，再套 `MemoryMax` / `CPUQuota` / `nice` / `ionice`；无 systemd 时退回 nice。
- `task send` 失败自动入 outbox；ssh 统一 `ConnectTimeout=5`，不再卡死。
- 项目 logo（`assets/logo.png`）。

## v0.1.0

首个可用版本：单机 + 双机一步到位。

- 薄壳 `bin/zjt` + `libexec/zjt-*`，bash 3.2 兼容（macOS 自带 bash 能跑）。
- `init` / `export` / `init --import`：换机器只搬配置，身份重新生成。
- `doctor`：bash / tar / git / ssh / tmux / 目录 / 节点 / 同步仓 / 适配器 / cgroup 一次说清。
- `layout`：tmux 固定布局，缺 tmux 时降级为 headless。
- `adapter`：声明式适配器（claude / codex / opencode / pi / generic），`{prompt}` 按参数替换。
- `agent` / `task` / `lease`：登记、派单、写路权；事件落追加日志。
- `rpc`：k=v 行协议，ssh 调用；本地与远端同一套动作。
- `sync`：事件仓 git 同步，每节点只写自己的目录，rebase 不冲突。
- `wt`：工作树隔离。
- 测试：`tests/run.sh` 在临时目录跑全流程，不碰真实配置。