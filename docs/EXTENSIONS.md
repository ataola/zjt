# Extensions

The core is deliberately small. Anything that is not needed by every install
ships as an extension instead.

## How it works

`zjt <name>` looks for `libexec/zjt-<name>` first, then each directory in
`ZJT_EXTRA_PATH` (colon separated, default `~/.config/zjt/libexec`). An
extension is simply an executable with the right name. It inherits the exported
`ZJT_*` variables and shares `lib/zjt_lib.sh` if it wants to.

```bash
# install an extension
ln -s /path/to/zjt/extensions/dashboard/zjt-dashboard ~/.config/zjt/libexec/zjt-dashboard
zjt dashboard --out ~/zjt-dashboard.html
```

## Rules for extensions

- Read-only by default. Extensions that write must say so in their help.
- No required dependencies. Python 3 is acceptable for an optional extension
  (as in `dashboard` and `digest`), but the core must keep working without it.
- Do not hide core behaviour: an extension cannot shadow a bundled subcommand.
- No secrets in generated output. Escape everything you print into HTML.

## Included: serve

`extensions/serve` is a read-only web view: agents, tasks, leases, timeline and
node health, built from the same event files. It is optional and never a
dependency of the core.

```bash
(cd extensions/serve && go build -o zjt-serve-bin .)
zjt serve --demo            # sample data, no setup
zjt serve                   # real event repository
```

Localhost by default; `--token` for remote access; SSH tunnel recommended.
Read-only: no task edits and no lease writes. See `extensions/serve/README.md`.

## Included: dashboard

`extensions/dashboard/zjt-dashboard` produces one self-contained HTML file from
the event repository:

- agents and their latest state (folded from `events/`)
- tasks and states (from `tasks/`)
- leases and remaining time (from the local state directory)

It has no server, no JavaScript and no authentication. Dark and light follow the
operating system. Open the file directly in a browser; it is a snapshot, not a
live view.

```bash
zjt dashboard                 # writes $ZJT_STATE_DIR/dashboard.html
zjt dashboard --out page.html
zjt dashboard --out -         # stdout
```
