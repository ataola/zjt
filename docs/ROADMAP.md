# Roadmap

zjt is a **substrate**, not an orchestration framework and not a platform. It gives
existing AI CLIs a shared place to run, a shared event log, and a shared notion of
who may write where. Orchestration logic stays with the agents (or the human).

That single sentence decides what is on this roadmap and what never will be.

## Principles

1. **Boring and local.** bash 3.2 + coreutils; optional python3 for `digest`.
   No daemon, no database, no cloud account.
2. **Heterogeneous by default.** Any CLI that can run a prompt can plug in.
3. **Advisory, not magic.** Leases are agreements; worktrees and file permissions
   are the real boundary. We say so everywhere.
4. **Single operator.** One person, a few machines. No tenancy, no accounts.
5. **Degrade, never fail.** Missing tmux, screen, git, ssh, cgroups or python3
   downgrade a feature; they never stop the entry point.

## Non-goals (permanent)

- A visual graph editor or a hosted workflow platform (that is Dify/n8n territory).
- A model gateway or API proxy. zjt launches CLIs; it does not carry prompts for them.
- A scheduler daemon, a message broker, or a plugin marketplace.
- Multi-user teams, RBAC, or a SaaS offering.
- Native Windows outside WSL.

## v0.5 — Make it legible

Goal: a newcomer understands the substrate in 60 seconds.

- [ ] Architecture diagram (SVG or Mermaid) showing two nodes, the event
      repository, leases and adapters.
- [ ] A short terminal recording (asciinema cast, under ~60 KB) plus a static
      preview in the README: `init → agent → task → lease`.
- [ ] A comparison table in the README: framework vs platform vs terminal agent
      vs zjt.
- [ ] `zjt doctor --json` so setup problems can be collected by scripts.
- [ ] Native review of the Japanese and Korean translations (#13).
- [ ] Publish on GitHub (#20) once a date is chosen.

## v0.6 — Make it dependable

Goal: two-machine setups survive real use.

- [ ] `zjt peer add|list|remove`: write `peer.<name>` and check ssh/RPC reachability.
- [ ] `zjt task wait <id> [--timeout]`: block until a task is done or failed.
- [ ] Peer hardening helper: print the exact `authorized_keys` line for a key.
- [ ] Structured event export for external tooling (only if a real consumer appears).
- [ ] Outbox/timer install helper, or clearer docs for the existing templates.

## v0.7 — Make it extensible

Goal: integrations without turning the core into a platform.

- [ ] Homebrew tap (#16).
- [ ] Container image published to a registry (GHCR) on tags.
- [x] Optional read-only dashboard as an **extension**: static HTML generated
      from the event repository, never part of the core (`extensions/dashboard/`).
- [x] Research: how zjt should relate to MCP and A2A — see `docs/INTEROP.md`
      (read-only MCP server as an extension is the only candidate; no A2A in core).

## v0.9 — Make it visible

Goal: let a newcomer see the substrate working without reading the CLI docs.

- [x] Optional `zjt serve` extension: read-only web view of agents, tasks, leases,
      timeline and node health, built from the synced event repository.
- [x] `zjt serve --demo`: embedded sample events so the first screenshot needs no setup.
- [x] Localhost by default, token for remote access, SSH tunnel documented.
- [x] Release binaries for linux/amd64, linux/arm64, darwin/amd64 and darwin/arm64
      attached to the release.
- [x] Read-only. No web-side task edits, no lease writes, no workflow editor.

## v1.0 — Freeze the contract

- Event columns, RPC `proto`, config keys and directory layout are already public
  contracts. v1.0 means: a compatibility policy, a deprecation window, and a
  migration note for every breaking change. Draft: `docs/COMPATIBILITY.md`.
- No new runtime dependencies.

## Cadence

Single maintainer. Releases are cut when a milestone item is done, not on a
calendar. Every release has a tag, changelog entries and release notes generated
from commits. Issues are the backlog; a closed issue says what shipped and how it
was verified.

## How a feature gets in

1. It is a step *between* tools or machines, not inside one of them.
2. It is useful on a different machine and a different platform.
3. It does not add a required dependency or slow the entry point.
4. It has an acceptance command. No acceptance command, no merge.