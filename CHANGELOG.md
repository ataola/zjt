# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- GitHub project setup: issue forms (`bug` / `feature` / `question`) with
  required environment fields, `labels.yml` plus a label-sync workflow,
  Dependabot for actions / gomod / docker, CodeQL for Go and Actions, a `lint`
  workflow (shellcheck at warning level and actionlint), `AGENTS.md`,
  `.github/copilot-instructions.md` and `docs/social-preview.png` (regenerate
  with `scripts/social-preview.py`).

### Changed

- Scripts quote the literal `done` and split one `local` assignment, so
  `shellcheck -S warning` is clean across the tree.
- `ci` declares a read-only `contents` permission and cancels superseded runs on
  the same ref.

### Notes

- No automatic PR labeler. `pull_request_target` is blocked by default in public
  repositories since 2026-12-02, and `pull_request` gives Dependabot and fork
  PRs a read-only token, so the labeler would fail exactly where it is needed.

## [0.9.3] - 2026-12-10

### Added

- GitHub release automation: `.github/workflows/release.yml` builds the five
  `zjt-serve` binaries and attaches them to the release with generated notes on
  every `v*` tag.

### Documentation

- `docs/PORTABILITY.md`: why native Windows is not supported and how to run under WSL2 (paths, CRLF, SSH keys, web view).
- `docs/PUBLISHING.md`: how the 2026-12-10 public launch was done, and why tags
  must be pushed one at a time.

## [0.9.2] - 2026-12-10

### Added

- `zjt-serve-windows-amd64.exe` release asset (the CLI core on Windows still requires WSL2).
- Platform support matrix in `docs/PORTABILITY.md` (Linux, NAS, macOS, WSL, native Windows, containers).

## [0.9.1] - 2026-12-10

### Added

- Container image now includes `zjt serve` via a multi-stage Go build; `ZJT_EXTRA_PATH` points at the extension inside the image.
- Release notes embed the 13-second demo GIF at the top.

### Documentation

- `docs/zjt-demo.gif`: 13-second demo (terminal dispatch + the read-only web view); `orchestrate-demo.gif` and `serve-demo.gif` used by the guides.

## [0.9.0] - 2026-12-10

### Added

- `extensions/serve`: optional read-only web view (overview, timeline, tasks, leases, nodes) with `--demo`, localhost default, `--token` for remote access and SSE updates.
- Release assets: cross-compiled `zjt-serve` binaries for linux/darwin, amd64/arm64, attached to each release.
- `scripts/orchestrate-demo.sh`: a runnable orchestration demo with fake adapters (lease, dispatch, wait, failure, checkpoint, dashboard).
- `zjt agent status` now ignores task events when folding agent state.

### Documentation

- `docs/ORCHESTRATION.md`: how to connect an AI CLI, the commands agents use, and three orchestration patterns (human, scripted, agent-led).

## [0.8.0] - 2026-12-10

### Documentation

- `docs/COMPATIBILITY.md`: stable contracts, deprecation process and v1.0 exit criteria.
- `docs/GITEA.md`: how this repository uses Wiki, Projects and Packages (issues = backlog, board = view, packages = artifacts).

### Added

- Custom command name and profile: `scripts/install.sh --name NAME [--profile NAME]`; `ZJT_NAME` drives the banner, version, error prefix and default session; `ZJT_REMOTE_CMD` controls the peer command.
- Installer guard: `scripts/install.sh` refuses to replace a `zjt` that points to another checkout unless `--force` is passed.
- `tests/contract.sh`: 46 assertions for the public contracts (event columns, task/lease fields, checkpoint format, RPC replies, exit codes, JSON shapes).
- Release workflow: on a `v*` tag it builds the container image, checks that `zjt --version` matches the tag, and pushes it to the Gitea package registry (with `latest` only for non-prerelease tags).

## [0.7.0] - 2026-12-09

### Documentation

- `docs/INTEROP.md`: MCP/A2A position — no protocol in the core, read-only MCP server as a future extension, no A2A bridge without a named consumer.

### Added

- `extensions/dashboard/zjt-dashboard`: optional read-only HTML snapshot of events, tasks and leases (no server, no writes).

## [0.6.0] - 2026-12-09

### Added

- `zjt task wait <id> [--timeout] [--interval]`: block until a task is done (0), failed (1) or timed out (124).
- `zjt peer add|list|remove|allow`: manage `peer.<name>` entries in `node.conf`; `list` probes `rpc ping` and supports `--json` / `--no-probe`; `allow` prints the restricted `authorized_keys` line for a peer.

## [0.5.0] - 2026-12-09

### Added

- `zjt doctor --json`: the same checks and exit code as the human report, in JSON.
- README comparison table: orchestration framework vs agent platform vs terminal agent vs zjt.

### Documentation

- `docs/architecture.svg` and `docs/demo-preview.svg`: how nodes connect, and a terminal preview of the demo.
- `scripts/demo.sh` plus `docs/demo.cast`: a real end-to-end run in a throwaway sandbox (`asciinema play docs/demo.cast`).
- `docs/ROADMAP.md`: positioning (substrate, not framework), principles, permanent non-goals and the v0.5–v1.0 plan.
- `docs/PUBLISHING.md`: the manual gate before publishing on GitHub, and `.github/workflows/ci.yml` for the mirror.

## [0.4.1] - 2026-12-09

### Added

- `zjt digest` now also reads OpenCode's sqlite database (`session_v2` / `session_message` / `session_part`) read-only when the database exists; `search` scans user text by default and `--all` also scans assistant text.

## [0.4.0] - 2026-12-09

### Changed

- All CLI help and messages are now English (entry point, every subcommand, installer and the test suite). Code comments are English too.
- README hero rewritten around "The Swiss Army knife for AI-era workflows", with `What it is not` to state the boundaries.

### Added

- `zjt digest`: read-only inventory, search and markdown report across local AI session logs (Claude / Codex / Pi JSONL); needs Python 3.
- CLI banner: an ASCII wordmark plus tagline on bare `zjt` (when not already inside tmux) and on `zjt --help`. It is shown only on a TTY; `NO_COLOR=1` or `ZJT_NO_BANNER=1` turns it off. Piped output stays clean.
- Container image: `Dockerfile` (Alpine, with bash, git, ssh, tmux, screen, jq and python3) using a single `/data` volume for config, state and data; example `docker-compose.example.yml`.

## [0.3.0] - 2026-12-09

### Added

- `layout` now falls back to GNU screen when tmux is unavailable; `ZJT_MUX=tmux|screen|none` overrides the choice. Screen windows are spawned directly in their directory, and `repair` appends missing windows.
- `--json` output for `agent status`, `task list`, `outbox list`, `sync status` and `gate`.
- systemd and launchd timer templates for `outbox flush` and event sync (`config/systemd/`, `config/launchd/`); `sync pull` and `sync push` skip silently when no remote is configured.
- Documentation in English, Simplified Chinese, Japanese and Korean; issue forms, pull request template, security policy and code of conduct.

## [0.2.1] - 2026-12-09

### Added

- `config/gate.example.conf`; the installer now writes it to the config directory.

### Fixed

- Version bumped to 0.2.1 because the `v0.2.0` tag predates these files. Pushed tags are never moved.

## [0.2.0] - 2026-12-09

### Added

- `outbox`: unreachable peers enqueue the task and retry with backoff 5m → 15m → 45m → 2h → 6h → 12h → 24h; `flush --force` bypasses it.
- `ckpt`: numbered checkpoints (`C-XXXX`) stored in the synced event repository; `lint` enforces a 60-line body budget.
- `gate`: PSI `avg10` verdict for io/cpu/memory (green/yellow/red); red exits with 3; platforms without PSI pass through with a note.
- `heavy`: gate check followed by `MemoryMax` / `CPUQuota` / `nice` / `ionice`; falls back to `nice` without systemd.
- `task send` now enqueues on failure; SSH calls use `ConnectTimeout=5`.
- Project logo (`assets/logo.png`).

## [0.1.0] - 2026-12-09

### Added

- Thin `bin/zjt` dispatcher plus `libexec/zjt-*` subcommands, compatible with bash 3.2.
- `init` / `export` / `init --import`: move configuration between machines, regenerate identity.
- `doctor`: checks bash, tools, directories, node identity, sync repository, adapters and cgroups.
- `layout`: fixed tmux layout, headless fallback.
- `adapter`: declarative adapters (claude, codex, opencode, pi, generic) with whole-argument `{prompt}` substitution.
- `agent` / `task` / `lease`: registry, dispatch and advisory write leases backed by an append-only event log.
- `rpc`: `k=v` protocol over SSH; local and remote agents use the same operations.
- `sync`: git event repository; each node writes only its own directory, so rebases never conflict.
- `wt`: worktree isolation.
- `tests/run.sh`: full flow in a temporary HOME, never touching real configuration.

[Unreleased]: https://github.com/ataola/zjt/compare/v0.9.2...HEAD
[0.9.2]: https://github.com/ataola/zjt/compare/v0.9.1...v0.9.2
[0.9.1]: https://github.com/ataola/zjt/compare/v0.9.0...v0.9.1
[0.9.0]: https://github.com/ataola/zjt/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/ataola/zjt/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/ataola/zjt/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/ataola/zjt/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/ataola/zjt/compare/v0.4.1...v0.5.0
[0.4.1]: https://github.com/ataola/zjt/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/ataola/zjt/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/ataola/zjt/compare/v0.2.1...v0.3.0
[0.2.1]: https://github.com/ataola/zjt/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/ataola/zjt/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/ataola/zjt/releases/tag/v0.1.0