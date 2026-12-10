# Orchestration with zjt

zjt is the substrate, not the model client. It does not call model APIs; the AI
CLIs do. "Connecting an AI" means making that CLI callable in one shot, and
"orchestration" means a script or an agent issuing zjt commands while zjt keeps
the state.

![terminal demo](orchestrate-demo.gif)

## Try it

```bash
bash scripts/orchestrate-demo.sh            # fake adapters, no model keys
bash scripts/orchestrate-demo.sh --keep     # keep the sandbox and event files
```

The demo runs a lead, two successful workers and one failing worker, then shows
the task list, registry, leases and the optional dashboard.

## 1. Connect one AI

Install the CLI and log it in first. zjt never handles API keys.

An adapter is a small `key = value` file. Built-in adapters already describe the
common CLIs:

```ini
# adapters/claude.conf
name = claude
binary = claude
detect = claude --version
oneshot.args = -p {prompt}
env_pass = ANTHROPIC_API_KEY
trust = elevated
```

For a new CLI, copy `adapters/generic.conf` and change the binary and one-shot
arguments. `{prompt}` must be a whole argument.

```bash
zjt adapter list
zjt adapter detect claude
zjt adapter run claude "say hello"     # one-shot, prints the result
```

`trust` is a label for humans and scripts: `untrusted` (public content only),
`standard`, `elevated` (may touch credentials and internal networks).

## 2. The human loop

```bash
zjt                    # layout: one window per adapter
zjt agent start "refactor auth" --id lead --scope repo:app#src/auth
zjt lease take repo:app#src/auth --holder lead
```

In a window you talk to the CLI as usual. zjt records what is happening and who
may write where; it does not sit between you and the model.

## 3. The commands agents use

An agent does not need an SDK. It needs a shell:

| Goal | Command |
|---|---|
| Say what it is doing | `zjt agent start "<task>" --id <name>` |
| Create a task for another agent | `zjt task new --to claude@laptop --goal "..." --scope ...` |
| Dispatch it | `zjt task send <id>` |
| Wait for the result | `zjt task wait <id> --timeout 300` |
| Claim a write scope | `zjt lease take <scope> --holder <name>` |
| Hand off | `zjt ckpt new "<title>"` |
| Read state as data | `zjt agent status --json`, `zjt task list --json` |

`task wait` exits `0` on done, `1` on failed, `124` on timeout, so a script can
branch on it.

## 4. Three orchestration patterns

### Human orchestration

You keep several windows open, assign roles yourself, and use `lease` plus
`task` so two agents do not edit the same scope. This is the lowest-tech pattern
and the one zjt is designed for first.

### Scripted orchestration

A shell script is the orchestrator:

```bash
#!/usr/bin/env bash
set -uo pipefail
zjt agent start "release check" --id lead

review=$(zjt task new --to claude@laptop --goal "review src/auth for races" \
  --scope repo:app#src/auth | head -1)
zjt task send "$review"
if ! zjt task wait "$review" --timeout 600; then
  echo "review failed or timed out"; exit 1
fi

tests=$(zjt task new --to codex@server --goal "run the test suite" | head -1)
zjt task send "$tests"
zjt task wait "$tests" --timeout 1800
zjt agent done "release check finished" --id lead
```

Results land in `$ZJT_DATA_DIR/sync/tasks/<id>.log`; the task file records the
final state. A failed run does not stop the next task unless the script does.

### Agent-led orchestration

One agent acts as the lead. It has a shell, so it can call zjt itself:

```text
Lead (Claude) reads the goal, splits it, runs:
  zjt task new --to codex@server --goal "migrate the schema"
  zjt task send <id>
  zjt task wait <id>
Then it reads tasks/<id>.log and decides the next step.
```

zjt does not pass conversation memory between agents. Context travels as files,
diffs, checkpoints, or the task goal you write. That is deliberate: a shared
chat log would be a second, unreviewable state store.

## 5. Across machines

```bash
zjt init --name laptop
zjt peer add server user@host
zjt peer allow server              # authorized_keys line to paste on the peer
zjt peer list                      # probes rpc ping
zjt task new --to codex@server --goal "run tests"
zjt task send <id>
```

The peer receives `task.dispatch` over ssh, runs the task with its own adapter,
and writes its own task file. Sync the event repository separately
(`zjt sync init <git-remote>`); the queue for unreachable peers is `zjt outbox`.

## 6. What actually protects you

- **Leases are advisory.** An agent can ignore them. Worktrees (`zjt wt`) and
  filesystem permissions are the real boundary.
- **One-shot vs interactive.** Orchestration uses one-shot adapters (`-p`,
  `exec`, `run`). Interactive windows are for humans; driving a TUI
  programmatically is not supported.
- **Version and trust.** Keep adapters in the repository, not in a chat message.
  Mark a CLI `untrusted` when it only sees public content.
- **No model routing.** zjt does not choose models or retry with another
  provider; that belongs to the CLI.

## 7. Watching it

```bash
zjt agent status --json
zjt task list --json
zjt dashboard --out /tmp/zjt.html     # optional extension
zjt digest list --since 7d            # local session inventory (needs python3)
```

## 8. What zjt is not

- Not an agent graph engine. The graph lives in your script or in the lead
  agent's head.
- Not a scheduler. No daemon, no queue server, no cron inside zjt.
- Not a model gateway or a tool router.
- Not shared memory. State is events, tasks and checkpoints, not conversation.

If you need a visual graph editor or a hosted workflow service, use a platform.
zjt is the piece that lets existing CLIs and machines cooperate underneath it.