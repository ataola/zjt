<p align="center"><img src="assets/logo.png" width="120" alt="zjt logo"></p>

<h1 align="center">zjt</h1>

<p align="center"><strong>The Swiss Army knife for AI-era workflows.</strong></p>

<p align="center">One entry point for many AI CLIs: one tmux session, state that follows you across machines, and advisory write leases so two agents do not edit the same scope at the same time.</p>

<p align="center">
  <img alt="license: MIT" src="https://img.shields.io/badge/license-MIT-blue">
  <img alt="bash 3.2+" src="https://img.shields.io/badge/bash-3.2%2B-4EAA25">
  <img alt="platforms: Linux, macOS, WSL" src="https://img.shields.io/badge/platforms-Linux%20%7C%20macOS%20%7C%20WSL-lightgrey">
  <img alt="docs: EN, ZH, JA, KO" src="https://img.shields.io/badge/docs-EN%20%7C%20ZH%20%7C%20JA%20%7C%20KO-orange">
</p>

**English** | [简体中文](README.zh-CN.md) | [日本語](README.ja.md) | [한국어](README.ko.md)

## Why this exists

If you run more than one AI CLI, you end up with the same three problems on every machine: the layout is hand-written, nobody knows what the other agent is doing, and moving to a new box means rebuilding everything. zjt is the thin layer that fixes those three and nothing else.

It is deliberately boring: one dispatcher, one file per subcommand, plain text state, no daemon, no database, no account.

<p align="center"><img src="docs/architecture.svg" alt="two nodes connected by ssh rpc and a git event repository" width="820"></p>

## Where zjt fits

| | Examples | Gives you | Does not give you |
|---|---|---|---|
| Orchestration framework | LangGraph, CrewAI, AutoGen | agent graphs, message passing, tool routing | a place for existing CLIs to coexist across machines |
| Agent platform | Dify, n8n, Flowise | visual flows, a hosted runtime, a UI | freedom from that platform |
| Terminal agent | Claude Code, Codex, OpenCode, Aider | one strong agent in one repository | coordination between agents or machines |
| **zjt** | this repository | layout, shared state, advisory leases, dispatch and checkpoints for **existing** CLIs | an agent runtime, a model gateway, a UI |

If you want a graph editor, use a platform. If you want one agent, use a terminal agent. zjt is the piece between them.

<p align="center"><img src="docs/zjt-demo.gif" alt="zjt demo: a lead dispatches tasks, then the read-only web view" width="820"></p>
<p align="center"><sub>13 seconds: a lead dispatches two tasks and one failure, then the read-only web view.</sub></p>

## What it is not

- **Not a model or a proxy.** zjt launches and coordinates CLIs; it never calls a model itself.
- **Not a scheduler daemon.** No service, no database, no queue server.
- **Not an enforced lock.** Leases are advisory; worktrees and file permissions are the real boundary.

## Features

- **Layout** – a tmux session with fixed windows, one per AI CLI. Falls back to `screen`, then headless when neither is available.
- **Adapters** – a declarative file per CLI (`binary`, one-shot arguments, trust level). Unknown CLIs still work through the generic adapter.
- **Registry** – `start` / `done` / `block` / `note`, folded from an append-only event log.
- **Dispatch** – tasks addressed as `agent@node`; the same command runs locally or over SSH.
- **Leases** – advisory per-scope write locks with a TTL. Real isolation comes from worktrees and file permissions, not from the lease.
- **Outbox** – unreachable peers queue the task and retry with exponential backoff (5m → 24h).
- **Checkpoints** – numbered hand-off notes (`C-XXXX`) stored in the synced event repo.
- **Resource gate** – PSI-based green/yellow/red check, plus a `heavy` runner with cgroup limits.
- **Worktrees** – one task, one isolated working tree.
- **JSON output** – every listing command supports `--json`; `jq` is never required.
- **Optional web view** – read-only timeline, tasks and leases from the event repository; `zjt serve --demo` shows it with sample data.
- **Session digest** – read-only inventory and search across local AI sessions: JSONL logs (Claude, Codex, Pi) and the OpenCode sqlite database (optional, needs Python 3).

## Requirements

| Required | Optional (degrade gracefully) |
|---|---|
| bash 3.2+ (macOS built-in is fine), coreutils | `tmux` or `screen` (layout), `git` (sync), `ssh` (peers), cgroups (resource limits) |

No root, no service, no package manager.

## Install

```bash
git clone <this-repo> ~/work/zjt
~/work/zjt/scripts/install.sh    # symlinks into ~/.local/bin, writes config examples
zjt init --name "$(hostname)"
zjt doctor
```

**Custom name and profile**

```bash
./scripts/install.sh --name zs --profile zs   # command `zs`, isolated directories
zs init --name mybox
```

The alias changes the banner, `--version`, the error prefix and the default session
name. A profile moves config/state/data to `~/.config/zs`, `~/.local/state/zs` and
`~/.local/share/zs`. Peers must use the same command name, or set `ZJT_REMOTE_CMD`.

The installer refuses to replace an existing `zjt` that points to another checkout; use `--force` only when you mean it.

Windows: use WSL2; native Windows is not supported. See [Portability → Windows](docs/PORTABILITY.md#windows); the `zjt serve` binary can still read a synced repository.

`zjt doctor` is the only supported entry point for troubleshooting: it reports the bash version, missing tools, directory permissions, node identity, sync repo state, adapter binaries and cgroup support.

## Quick start

```bash
zjt                                   # enter (or create) the layout session
zjt agent start "refactor login"      # what am I doing
zjt lease take repo:app#src/auth      # claim a write scope
zjt task new --to claude@laptop --goal "run the test suite"
zjt task send <task-id>               # local or remote dispatch
zjt ckpt new "auth refactor"          # checkpoint for the next session
zjt gate                              # is it safe to start heavy work?
```

Prefer a recording? `asciinema play docs/demo.cast` (preview: [`docs/demo-preview.svg`](docs/demo-preview.svg)).

## Two machines

```bash
# both machines: install, then name them
zjt init --name laptop
zjt init --name server

# node.conf on each side
#   peer.server = user@host
#   peer.laptop = user@host

zjt sync init --local        # or: zjt sync init <git-remote-url>
zjt sync push
```

State exchange uses git; the only shared files are event logs, and each node writes only its own directory, so `pull --rebase` never conflicts. Synchronous operations (lease, dispatch, status) run over SSH and speak a line-based `k=v` protocol.

Harden the peer key so it cannot get a shell:

```
command="zjt rpc serve",no-pty,no-agent-forwarding ssh-ed25519 AAAA... zjt
```

## Commands

| Command | Purpose |
|---|---|
| `zjt init` | Initialise a node, or import an exported bundle |
| `zjt export` | Export a credential-free bundle for a new machine |
| `zjt doctor` | Platform and configuration checks (`--json`) |
| `zjt layout` | Session layout: `enter`, `repair`, `list`, `status`, `kill` |
| `zjt adapter` | Adapters: `list`, `show`, `detect`, `run` |
| `zjt agent` | Activity registry: `start`, `done`, `block`, `note`, `status` |
| `zjt task` | Tasks: `new`, `list`, `show`, `send`, `wait`, `done` |
| `zjt lease` | Write leases: `take`, `free`, `status`, `break` |
| `zjt outbox` | Pending dispatches: `list`, `add`, `flush`, `drop` |
| `zjt ckpt` | Checkpoints: `new`, `list`, `show`, `done`, `lint` |
| `zjt rpc` | Cross-machine calls: `serve`, `call` |
| `zjt sync` | Event repository: `init`, `status`, `pull`, `push` |
| `zjt peer` | Peers: `add`, `list` (reachability probe), `remove` |
| `zjt wt` | Worktrees: `new`, `ls`, `path`, `rm` |
| `zjt gate` | Resource pressure verdict (`--json`, `--quiet`) |
| `zjt heavy` | Run a heavy command under limits |
| `zjt digest` | Read-only session inventory and search (needs Python 3) |

Exit codes: `0` success, `2` usage error, `3` denied by lease or red gate, `4` peer unreachable.

## Directory layout

| Purpose | Default | Synced |
|---|---|---|
| Config | `${XDG_CONFIG_HOME:-~/.config}/zjt` | via `zjt export` |
| State | `${XDG_STATE_HOME:-~/.local/state}/zjt` | never |
| Data | `${XDG_DATA_HOME:-~/.local/share}/zjt` | git (`sync/`) |

All three can be overridden with `ZJT_CONFIG_DIR`, `ZJT_STATE_DIR`, `ZJT_DATA_DIR`.

## JSON output

```bash
zjt agent status --json
zjt task list --json
zjt outbox list --json
zjt sync status --json
zjt gate --json
```

Output is plain JSON on stdout. No `jq`, no Python required to produce it.

## Documentation

- [Architecture](docs/ARCH.md) · [简体中文](docs/zh-CN/ARCH.md) · [日本語](docs/ja/ARCH.md) · [한국어](docs/ko/ARCH.md)
- [Scope](docs/SCOPE.md) · [简体中文](docs/zh-CN/SCOPE.md) · [日本語](docs/ja/SCOPE.md) · [한국어](docs/ko/SCOPE.md)
- [Contracts](docs/CONTRACTS.md) · [简体中文](docs/zh-CN/CONTRACTS.md) · [日本語](docs/ja/CONTRACTS.md) · [한국어](docs/ko/CONTRACTS.md)
- [Portability](docs/PORTABILITY.md) · [简体中文](docs/zh-CN/PORTABILITY.md) · [日本語](docs/ja/PORTABILITY.md) · [한국어](docs/ko/PORTABILITY.md)
- [Roadmap](docs/ROADMAP.md) (English) · [Extensions](docs/EXTENSIONS.md) (English) · [MCP/A2A interop](docs/INTEROP.md) (English) · [Compatibility](docs/COMPATIBILITY.md) (English) · [Gitea usage](docs/GITEA.md) (English) · [Orchestration](docs/ORCHESTRATION.md) (English)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) ([简体中文](CONTRIBUTING.zh-CN.md) · [日本語](CONTRIBUTING.ja.md) · [한국어](CONTRIBUTING.ko.md)). Security issues: [SECURITY.md](SECURITY.md). Community expectations: [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md). Discussion and feedback also happen in the [LINUX DO](https://linux.do/) community.

## License

[MIT](LICENSE)