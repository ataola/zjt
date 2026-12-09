# Architecture

> One sentence: **a thin dispatcher, one file per subcommand, an append-only event log**. No daemon, no database, no required network.

**English** | [简体中文](zh-CN/ARCH.md) | [日本語](ja/ARCH.md) | [한국어](ko/ARCH.md)

![How zjt connects machines](architecture.svg)

Two nodes run their own CLIs. Synchronous calls (lease, status, dispatch) go over ssh;
asynchronous state (events, tasks, checkpoints) goes through a git repository.
Leases are advisory; worktrees and file permissions enforce writes.

## Layers

```
bin/zjt            entry point: locate itself, resolve directories, dispatch
libexec/zjt-*      subcommands: one job per file
lib/zjt_lib.sh     shared helpers: config, events, registry
adapters/*.conf    declarative description of an AI CLI
```

`bin/zjt` only dispatches. Add a subcommand by adding `libexec/zjt-<name>`; the entry point does not change. Private or third-party commands live in `ZJT_EXTRA_PATH` (default `~/.config/zjt/libexec`), which is searched after the bundled `libexec/` so extensions cannot shadow core commands.

## Three directories, three lifetimes

| Directory | Contents | Written by | Cross-machine |
|---|---|---|---|
| `$ZJT_CONFIG_DIR` | `node.conf`, `layout.conf`, `adapters/` | human | via `zjt export` |
| `$ZJT_STATE_DIR` | `leases/`, `run/` (incl. `outbox/`) | machine | **never** |
| `$ZJT_DATA_DIR/sync` | `events/`, `tasks/`, `checkpoints/` | machine | git |

A missing config is not an error: the layout falls back to `config/layout.example.conf` in the repository. That fallback is the precondition for "clone and run on a new machine".

## Node identity

- `zjt init` generates a random id (date + 8 random bytes). It is not derived from the hostname.
- Cloned disks and copied configs carry the same id; `zjt doctor` checks that `node.conf` contains exactly one id.
- `zjt init --import` always regenerates the id. A bundle carries layout, adapters and peers — not identity.

## Event log

Each node writes only `events/<its own id>/<YYYY-MM>.tsv`, with seven fixed columns:

```
ts  kind  agent  parent  task  scope  note
```

- Two machines never write the same file, so git merges cannot conflict and `pull --rebase` is safe.
- The registry is a fold: sort by timestamp and take the last `kind` per `agent`.
- Appends only; old lines are never edited. Growth is bounded by monthly files.

Why TSV instead of JSONL: bash 3.2 has no JSON parser, and v0.1 refused to depend on `jq` or Python. Fields are fixed and values may not contain tabs or newlines, so `awk -F'\t'` folds the log. JSON is an *output* format (`--json`), never the storage format.

## Leases (advisory)

- Stored in `$ZJT_STATE_DIR/leases/<slug>.lease` with `scope`, `holder`, `taken`, `expiry`.
- They only guarantee "by agreement, no concurrent writes". An agent can ignore them and write anyway. **Real enforcement is `zjt wt` plus filesystem permissions.**
- Default TTL is 900 seconds; an expired lease can be taken over. `zjt lease break` is the human override.
- The authority for a scope is the machine that holds the lease file. There is no distributed consensus.

## Cross-machine

- Synchronous actions go through `zjt rpc`: a line-based `k=v` protocol over SSH stdin/stdout.
- Asynchronous state goes through `zjt sync`: a git event repository.
- No daemon, no HTTP, no message queue. When a peer is unreachable the task stays `queued` and nothing retries in a storm.

## Failure and backoff (v0.2)

- Unreachable peers put the task into `$ZJT_STATE_DIR/run/outbox/`.
- `zjt outbox flush` retries with backoff 5m → 15m → 45m → 2h → 6h → 12h → 24h; `--force` ignores backoff.
- Backoff state is local only: a different machine does not inherit "how many times it has been retried".

## Resource gate (v0.2)

- `zjt gate` reads PSI `avg10`: io 20/50, cpu 30/80, memory 20/60 (yellow/red).
- Red exits with 3. Platforms without PSI (macOS) are not judged and are allowed through with a note.
- `zjt heavy` passes the gate first, then applies `MemoryMax` / `CPUQuota` / `nice` / `ionice`; without systemd it only uses `nice`.

## Keeping complexity out

- No plugin runtime: an extension is just an executable with the right name.
- No configuration language: `key = value`, `#` for comments.
- No versioned state migration: the v0.1 layout is the final layout. New fields are added, never renamed.

Last verified: 2026-12-09 against `libexec/` and `lib/zjt_lib.sh`.