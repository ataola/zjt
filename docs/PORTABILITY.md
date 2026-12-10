# Portability

> Goal: on Linux, macOS, or a NAS, "clone → init → doctor → usable" with no root and no shared username.

**English** | [简体中文](zh-CN/PORTABILITY.md) | [日本語](ja/PORTABILITY.md) | [한국어](ko/PORTABILITY.md)

## Platform support

| Platform | CLI core | `zjt serve` | Status |
|---|---|---|---|
| Linux x86_64 | yes | yes | primary; CI |
| Linux arm64 | yes | yes | core not tested on ARM yet |
| NAS (Linux) | yes | yes | documented; tmux often missing |
| macOS Intel / Apple Silicon | yes | yes | written for bash 3.2; **no CI yet** |
| Windows WSL2 | yes | yes | supported path |
| Windows native | no | binary only | use WSL |
| FreeBSD / Termux / other | unknown | build yourself | community |
| Containers (Linux) | yes | yes | tested |

Windows: use WSL2. Native `cmd`/PowerShell is not supported; the `zjt serve`
binary can still run on Windows against a synced repository.

## Hard requirements

| Item | Requirement | If missing |
|---|---|---|
| bash | 3.2+ | The entry point does not start (no associative arrays, no `mapfile`) |
| coreutils | `date` `od` `tar` `awk` `tr` `find` | Events and config break |
| Writable directories | The three `ZJT_*_DIR` | `doctor` reports failure |

## Optional capabilities

| Capability | Degrades to |
|---|---|
| `tmux` | Uses `screen` if present; otherwise no layout session |
| `screen` | Headless: no layout session, but `agent` / `task` / `lease` / `rpc` still work |
| `git` | Single machine only; `sync` unavailable |
| `ssh` | Single machine only; `peer.*` and remote `task send` unavailable |
| cgroups | `doctor` warns; no resource limits |
| `python3` | `zjt digest` unavailable; every other command still works |

## Platform checklist

### Linux

- Standard paths work. On a NAS, point `ZJT_STATE_DIR` and `ZJT_DATA_DIR` at a data volume.
- Optional: a systemd user timer that runs `zjt sync pull`.

### macOS

- The built-in bash is 3.2: **no** `mapfile`, associative arrays, or `${var,,}` (`tests/run.sh` enforces this).
- `readlink -f` does not exist; `bin/zjt` resolves symlinks with a loop instead.
- `date -u +%Y-%m-%dT%H:%M:%SZ` works; do not use GNU-only flags.

### NAS (Synology / TrueNAS / OMV)

- SSH may be disabled by default. After enabling it, make sure the non-interactive shell's `PATH` contains `zjt`. The safest option is an absolute path in `node.conf` or `command="/usr/local/bin/zjt rpc serve"` on the peer.
- Home directories may not persist: point `ZJT_STATE_DIR` and `ZJT_DATA_DIR` at a volume.
- tmux is usually absent; no layout session is expected.
- Use the built-in task scheduler to run `zjt sync pull && zjt sync push`. Do not install anything beyond cron.

## Moving to a new machine (three steps)

```bash
# old machine
zjt export -o /tmp/zjt-node.tar.gz

# new machine
zjt init --import /tmp/zjt-node.tar.gz --name newbox
zjt doctor
```

- The bundle contains only `node.conf`, `layout.conf` and `adapters/`. **No credentials.**
- Import regenerates the node id; `doctor` verifies that only one id exists.
- Update peer addresses for the new environment: `peer.<name> = <ssh target>`.

## Two-machine acceptance

```bash
printf 'op=ping\n'         | zjt rpc call server
printf 'op=capabilities\n' | zjt rpc call server
zjt task new --to echo@server --goal "hello"
zjt task send <task-id>          # should complete
```

With the peer offline, `task send` must return `4`, leave the task `queued`, and enqueue it in the outbox. There is no retry storm.

## Automation

Optional timers keep the outbox and the event repository moving without a daemon.

**systemd (Linux)**

```bash
mkdir -p ~/.config/systemd/user
cp config/systemd/zjt-*.service config/systemd/zjt-*.timer ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now zjt-outbox.timer zjt-sync.timer
systemctl --user list-timers 'zjt-*'
```

**launchd (macOS)**

```bash
cp config/launchd/com.zjt.tick.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.zjt.tick.plist
```

**NAS / cron**

```cron
*/15 * * * * $HOME/.local/bin/zjt outbox flush
*/10 * * * * $HOME/.local/bin/zjt sync pull && $HOME/.local/bin/zjt sync push
```

Timers are no-ops when there is nothing to do: `sync pull` and `sync push` skip silently when no remote is configured.

## Packaging

- Source tarball plus `scripts/install.sh`. No npm package, no package manager.
- A container image is provided as a NAS convenience, never the primary path.
- A Homebrew tap is planned.

**Container (NAS or any Docker host)**

```bash
docker build -t zjt:latest .
docker run --rm -it \
  -v "$PWD/zjt-data:/data" \
  -v "$HOME/.ssh:/root/.ssh:ro" \
  zjt:latest
```

The image installs bash, git, ssh, tmux, screen, jq and python3, and sets
`ZJT_CONFIG_DIR=/data/config`, `ZJT_STATE_DIR=/data/state`,
`ZJT_DATA_DIR=/data/data`, so one volume holds all three.
See `docker-compose.example.yml`.

Last verified: 2026-12-09.