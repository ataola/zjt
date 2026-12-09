# CHANGELOG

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