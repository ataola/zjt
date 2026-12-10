# zjt serve

An optional, **read-only** web view of the zjt event repository. The core does
not depend on it; if the service is not running, every CLI command still works.

It reads the same files the CLI writes: `events/*.tsv`, `tasks/*.task` and the
local lease directory. It never writes, never calls a model, and has no database.

![web view demo](../../docs/serve-demo.gif)

## Build and run

```bash
(cd extensions/serve && go build -o zjt-serve-bin .)
extensions/serve/zjt-serve-bin --demo
# open http://127.0.0.1:8787
```

Install it as a zjt extension:

```bash
ln -s "$PWD/extensions/serve/zjt-serve" ~/.config/zjt/libexec/zjt-serve
zjt serve --demo
```

Without a built binary the wrapper falls back to `go run .`, which is fine for
development but slower to start.

## Release binaries

Each `v*` release attaches five binaries:

```
zjt-serve-linux-amd64
zjt-serve-linux-arm64
zjt-serve-darwin-amd64
zjt-serve-darwin-arm64
zjt-serve-windows-amd64.exe
```

Download one, `chmod +x`, and run it next to the extension wrapper (or replace
`zjt-serve-bin` in `extensions/serve/`). No Go needed on the target machine.

The released container image already contains the binary:

```bash
docker run --rm -p 8787:8787 zjt:latest serve --demo --bind 0.0.0.0
```

`--bind 0.0.0.0` is needed for Docker port publishing; add `--token` if the host
is reachable by others.

## Flags

| Flag | Default | Meaning |
|---|---|---|
| `--port` | `8787` | listen port |
| `--bind` | `127.0.0.1` | listen address; loopback by default |
| `--token` | empty | require `Bearer` header or `?token=` |
| `--demo` | off | serve embedded sample data, read no files |
| `--data` | `$ZJT_DATA_DIR` | event repository root |
| `--state` | `$ZJT_STATE_DIR` | leases and runtime state |
| `--config` | `$ZJT_CONFIG_DIR` | used for the local node name |

## Pages

- Overview: agents, task states, leases held, event count
- Timeline: recent events, filterable; live updates over SSE
- Tasks: id, state, target, goal, created
- Leases: scope, holder, remaining time
- Nodes: last seen and event count per node

## Security

- Binds to loopback by default.
- With `--token`, the page is opened as `/?token=...` and the browser uses the
  same token for the API and SSE.
- For remote access, prefer an SSH tunnel:

  ```bash
  ssh -L 8787:127.0.0.1:8787 user@host
  ```

- Binding to a public interface without a token prints a warning at startup.

## Limits

- Read-only by design: no task edits, no lease writes, no workflow editor.
- Tails the most recent events per file and caps the total; it does not load an
  unbounded log into memory.
- Demo mode is static sample data, not a simulation of your nodes.

## Tests

```bash
(cd extensions/serve && go test ./...)
```