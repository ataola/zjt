# Contracts

> Things you must align on before changing them.

**English** | [简体中文](zh-CN/CONTRACTS.md) | [日本語](ja/CONTRACTS.md) | [한국어](ko/CONTRACTS.md)

## 1. A subcommand is an executable file

- `zjt xxx` dispatches to `libexec/zjt-xxx`; if not found, it searches `ZJT_EXTRA_PATH`.
- Short and long flags are equivalent: `zjt -h` / `zjt --help`. New subcommands must be registered in both `usage()` and `README.md`.
- Exit codes: `0` success, `2` usage error, `3` denied by lease or red gate, `4` peer unreachable, `124` timeout (`task wait`). Anything else is subcommand-specific.

## 2. Configuration is `key = value`

- One `key = value` per line; `#` starts a comment; dotted keys express hierarchy (`window.1.name`, `peer.mac`).
- No YAML/TOML/JSON: bash 3.2 has no parser, and one dependency is one more way to break.
- Empty values are valid (`command =` means no command).

## 3. Three directories must not be mixed

| Variable | Default | Rule |
|---|---|---|
| `ZJT_CONFIG_DIR` | `~/.config/zjt` | Humans edit it; `zjt export` moves it |
| `ZJT_STATE_DIR` | `~/.local/state/zjt` | Machine-local; delete to reset; never in git (`leases/`, `run/outbox/`) |
| `ZJT_DATA_DIR` | `~/.local/share/zjt` | Only the event repository (`sync/`, including `events/ tasks/ checkpoints/`) |

Any subcommand that writes must decide which category it is writing; configuration never goes into the state directory and runtime data never goes into the config directory.

## 4. Event format is frozen

```
ts \t kind \t agent \t parent \t task \t scope \t note
```

- `ts` is UTC ISO 8601; `kind` is listed below; empty fields still occupy a column.
- Values may not contain tabs or newlines; `zjt_event` replaces them with spaces.
- New `kind` values are fine; reordering columns is not.

| kind | Meaning |
|---|---|
| `start` / `done` / `block` / `note` | Agent state |
| `task.new` / `task.run` / `task.done` / `task.failed` / `task.queued` | Task lifecycle |

## 5. Adapters

```ini
name = claude
binary = claude
detect = claude --version
oneshot.args = -p {prompt}
result.capture = stdout
env_pass = ANTHROPIC_API_KEY
trust = elevated
```

- `oneshot.args` is split on whitespace, and **`{prompt}` must be a whole argument** (embedding it in a string breaks prompts containing spaces).
- `env_pass` is advisory only. zjt neither stores nor reads the value.
- `trust`: `untrusted` (public content only) / `standard` / `elevated` (may touch internal networks and credentials).

## 6. RPC protocol

Requests and replies are `k=v` lines. A request starts with `op=`; a reply starts with `ok=1` or `ok=0`.

| op | Input | Notes |
|---|---|---|
| `ping` | — | Liveness |
| `capabilities` | — | Node name, proto, OS, mux, cgroups |
| `status` | — | Peer registry |
| `lease.take` | `scope` `holder` `ttl` | Denial replies `ok=0` |
| `lease.free` | `scope` `holder` | |
| `task.dispatch` | `id` `to` `scope` `goal` `acceptance` | Stores the task and runs it |

## 7. Versioning and compatibility

- The version lives only in `ZJT_VERSION` inside `bin/zjt`; releases are `v*` tags.
- `proto=1` stays stable. Adding an op is compatible; removing or changing semantics requires a new proto version.
- Directory layout, event columns, and config keys are public contracts. Open an issue before changing them.

## 8. Outbox and checkpoints

- Outbox entries live in `$ZJT_STATE_DIR/run/outbox/<task-id>` with `task`, `peer`, `attempts`, `next_at`.
  Backoff is fixed: 5m → 15m → 45m → 2h → 6h → 12h → 24h; `next_at` is epoch seconds.
- The queue is **not synced**: another machine does not inherit retry counts. Task files are synced, so the task itself is visible.
- Checkpoints live in `$ZJT_DATA_DIR/sync/checkpoints/<C-XXXX>.md` and travel with `zjt sync`.
  IDs are `C-` plus two random bytes in uppercase. The body budget is 60 lines; `zjt ckpt lint` fails when exceeded.

## 9. Resource gate

- `zjt gate` reads PSI `avg10` only; thresholds are keys in `config/gate.conf` (yellow/red per resource).
- Red exits with `3`; platforms without PSI are not judged and do not fail.
- `zjt heavy` must work without systemd: systemd-run scope → nice + ionice → nice.

## 10. JSON output

- `--json` prints a single JSON value on stdout and nothing else on stdout.
- No `jq` or Python is required to produce it. Numbers stay numbers; missing values are `null`.
- JSON is an output format only; the on-disk format remains `key = value` and TSV.

## 11. Commit conventions

- One topic per commit; note the "why" in `CHANGELOG.md`.
- After changing shell code, run `bash -n` and `tests/run.sh`; both must pass before committing.
- Never put credentials, internal addresses, or personal paths in the repository.

Last verified: 2026-12-09.