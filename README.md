<p align="center"><img src="assets/logo.png" width="120" alt="zjt logo"></p>

# zjt

多 AI 工作流的入口命令：一个 tmux 会话装下多个 AI CLI，跨机器交换状态，按约定分配写路权。

目标很简单：**换一台电脑或一台 NAS，照样能跑；两台机器要能互相看见、互相派活。**

```
zjt init --name mybox        # 初始化节点
zjt doctor                   # 体检：缺什么直接说
zjt                          # 进入布局会话（tmux）
zjt agent start "改登录"      # 登记在干什么
zjt task new --to claude@nas --goal "跑测试"
zjt task send <单号>          # 本地或 ssh 远端派发
```

## 为什么又是「一个入口命令」

因为原来的痛点是**每台机器、每个 AI 各有一份配置和状态**。zjt 只做三件事：

1. **布局**：窗口、目录、用哪个 AI，全在 `layout.conf` 里，换机器只改配置。
2. **状态**：谁在干什么、单子派给谁、谁拿着写路权，落成追加日志，经 git 在机器之间交换。
3. **调用**：本地和远端用同一个 `agent@node` 寻址，区别只在于要不要加 `ssh`。

它不管各 AI 工具自己的配置，不拥有你的服务，不存任何凭据。

## 安装

需要 bash 3.2+ 与 coreutils。`git` / `ssh` / `tmux` 按需使用：缺了只让对应功能降级。

```bash
git clone <repo> ~/work/zjt
~/work/zjt/scripts/install.sh      # 软链到 ~/.local/bin，放配置示例
zjt init --name "$(hostname)"
zjt doctor
```

## 目录（都可用环境变量覆盖）

| 用途 | 默认位置 | 是否同步 |
|---|---|---|
| 配置 | `${XDG_CONFIG_HOME:-~/.config}/zjt` | 人写，可 `zjt export` 带走 |
| 状态 | `${XDG_STATE_HOME:-~/.local/state}/zjt` | 机器本地，绝不同步 |
| 数据 | `${XDG_DATA_HOME:-~/.local/share}/zjt` | 事件仓，git 同步 |

## 双机互联

```bash
# 两台都装好、能 ssh 到对方
zjt init --name laptop
# 在 node.conf 里写对端
#   peer.server = user@host
zjt sync init --local
zjt task new --to claude@server --goal "跑测试"
zjt task send <单号>
```

对端加固：在 `~/.ssh/authorized_keys` 里给这把 key 加
`command="zjt rpc serve",no-pty,no-agent-forwarding`，它就只能调 rpc，拿不到 shell。

## 子命令

| 命令 | 作用 |
|---|---|
| `zjt init` | 初始化 / `--import` 导入设备包 |
| `zjt export` | 导出无凭据设备包 |
| `zjt doctor` | 平台体检 |
| `zjt layout` | 会话布局：enter / repair / list / status / kill |
| `zjt adapter` | AI CLI 适配器：list / show / detect / run |
| `zjt agent` | 干活登记：start / done / block / note / status |
| `zjt task` | 派单：new / list / show / send / done |
| `zjt lease` | 写路权租约：take / free / status / break |
| `zjt rpc` | 跨机调用：serve / call |
| `zjt sync` | 事件仓：init / status / pull / push |
| `zjt wt` | 工作树：new / ls / path / rm |
| `zjt outbox` | 派单待发：list / add / flush / drop（5m→24h 退避） |
| `zjt ckpt` | 断点：new / list / show / done / lint |
| `zjt gate` | 资源闸门：PSI 判定绿 / 黄 / 红 |
| `zjt heavy` | 重活受控：过闸门 + MemoryMax / CPUQuota + nice |

## 边界（重要）

- **租约是约定，不是强制锁**。agent 可以无视它；真正的强制只有 `zjt wt` 的工作树隔离和文件权限。
- 不存凭据。适配器只声明环境变量名，值由你的 shell 提供。
- 不做自动模型降级，不代你决定用哪个上游。

## 文档

- [`docs/ARCH.md`](docs/ARCH.md) 结构与状态模型
- [`docs/SCOPE.md`](docs/SCOPE.md) 做什么、不做什么
- [`docs/CONTRACTS.md`](docs/CONTRACTS.md) 协议、目录、兼容性
- [`docs/PORTABILITY.md`](docs/PORTABILITY.md) 换平台要过哪些检查

## 许可

MIT