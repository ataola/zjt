# Working in this repository

zjt is a thin entry point for AI CLIs that already exist. Read `docs/SCOPE.md`
before adding anything: if a feature is only useful on one machine, or if it
adds a runtime dependency, it does not belong in the core.

## Hard constraints

- **bash 3.2 + coreutils is the ceiling.** No `gawk`, no bash 4 features
  (`mapfile`, `declare -A`, `${var,,}`), nothing that `zjt doctor` does not list
  as optional.
- **The entry point stays thin.** `bin/zjt` locates itself, resolves the config,
  state and data directories, then dispatches; behaviour lives in
  `libexec/zjt-<name>`.
- **Degrade, do not abort.** No tmux → screen → headless; no git or ssh only
  removes the cross-machine half.
- **Both shells matter.** Linux usually has bash 5, macOS ships bash 3.2. CI only
  runs Ubuntu: say in the PR when you could not exercise the 3.2 path.
- **State is plain text.** No database, no daemon, no account.

## Layout

| Path | What lives there |
| --- | --- |
| `bin/zjt` | dispatcher and `ZJT_VERSION` |
| `lib/zjt_lib.sh` | shared helpers: paths, kv, mux detection |
| `libexec/zjt-*` | one file per subcommand |
| `adapters/*.conf` | declarative description of one AI CLI call |
| `extensions/serve` | read-only web view (Go) |
| `scripts/install.sh` | installer; refuses to replace a foreign symlink |
| `tests/run.sh`, `tests/contract.sh` | the two suites CI runs |

## Verify before you commit

```bash
bash tests/run.sh
bash tests/contract.sh
shellcheck -S warning $(git ls-files 'bin/zjt' 'lib/*.sh' 'libexec/zjt-*' 'scripts/*.sh' 'tests/*.sh')
```

All three must be clean. If behaviour changes, update `docs/` and the four
READMEs (`README.md`, `README.zh-CN.md`, `README.ja.md`, `README.ko.md`) in the
same commit — the translations are not allowed to drift.

## Commits and releases

- One change per commit; imperative subject; the body says why and how it was
  verified.
- Never move or delete a tag that was already pushed.
- Releases come from `v*` tags: `.github/workflows/release.yml` builds the five
  `zjt-serve` binaries on GitHub, `.gitea/workflows/release.yml` builds the
  container image internally. Pushing more than three tags at once produces no
  GitHub workflow run, so tag one at a time.
- Bump `ZJT_VERSION` in `bin/zjt` and `CHANGELOG.md` together.

## Do not

- Add credentials, internal hostnames, private paths, or screenshots containing
  them.
- Rewrite published history, force-push `main`, or push a release from a machine
  that skipped review.
- Add a dependency to the core to save a few lines of shell.