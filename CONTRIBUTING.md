# Contributing to zjt

Thanks for taking the time to contribute. This project is maintained by one person and used daily, so small, focused changes get reviewed fastest.

**English** | [简体中文](CONTRIBUTING.zh-CN.md) | [日本語](CONTRIBUTING.ja.md) | [한국어](CONTRIBUTING.ko.md)

## Before you start

- **Bugs**: open an issue with the bug report template. Include the output of `zjt doctor`.
- **Features**: open a feature request first. This project has a deliberately small scope; see [docs/SCOPE.md](docs/SCOPE.md) for the test a feature must pass.
- **Security**: do not open a public issue. Read [SECURITY.md](SECURITY.md).
- **Questions**: use the question template.

## Development setup

```bash
git clone <this-repo> ~/work/zjt
cd ~/work/zjt
./scripts/install.sh      # optional: symlink zjt into ~/.local/bin
bash tests/run.sh         # runs everything in a temp HOME
```

The test suite never touches your real config or tmux sessions. `ZJT_CONFIG_DIR`, `ZJT_STATE_DIR`, `ZJT_DATA_DIR` and `ZJT_SESSION` are rewritten to a temporary directory.

## Ground rules

1. **No new runtime dependencies.** bash 3.2 + coreutils is the ceiling. Do not use `mapfile`, associative arrays, or `${var,,}` — they break macOS's built-in bash.
2. **One subcommand, one file.** Put new commands in `libexec/zjt-<name>` and register them in `bin/zjt` usage. Keep `bin/zjt` under 300 lines.
3. **Config and state stay separate.** Config is human-written (`key = value`), state is machine-written, and state never goes into git.
4. **No secrets in the repository.** Adapters name environment variables; they never carry values.
5. **Boring beats clever.** If a change adds a daemon, a database, or a background service, it probably belongs in an extension directory, not in core.

## Code style

- Shell: two-space indent, `set -uo pipefail`, `local` for function variables, quote all expansions.
- Prefer `awk`/`sed` over adding a JSON parser.
- User-facing messages: short, imperative, and truthful about limitations.
- Every new subcommand needs: a header comment with usage, `-h`/`--help`, and a matching entry in `README.md`.

## Tests

The test suite is the contract. A change is not done until:

```bash
bash -n bin/zjt lib/zjt_lib.sh libexec/* scripts/*.sh tests/*.sh
bash tests/run.sh
```

Both must pass. `tests/contract.sh` additionally guards the public formats in `docs/COMPATIBILITY.md`; run it when you touch events, tasks, leases, RPC or JSON output. New behavior needs a new assertion in `tests/run.sh`. Tests must not depend on the network, the clock, or the host's CPU load.

## Commits

- One topic per commit; do not mix refactoring with behavior changes.
- Message: `type: what changed and why` (types: `feat`, `fix`, `docs`, `chore`, `ci`, `test`).
- Add a `CHANGELOG.md` entry under `Unreleased` for user-visible changes.
- If you touch docs, update the translations you can; it is fine to leave a note in the PR when you cannot.

## Pull requests

Fill in the pull request template. A good PR:

- explains the problem before the fix;
- lists the exact commands you ran and what you saw;
- updates `README.md`, `docs/` and `CHANGELOG.md` when behavior changes;
- keeps the diff small enough to review in one sitting.

If an AI agent authored the change, say so in the PR. You remain responsible for it.

## Releases

Maintainers cut releases by tagging `vX.Y.Z` on `main`. The CI workflow creates the release notes from commit messages. Do not move a tag that has already been pushed; cut a patch release instead.

## Translations

Translations live next to the English files:

- `README.md` → `README.zh-CN.md`, `README.ja.md`, `README.ko.md`
- `CONTRIBUTING.md` → `CONTRIBUTING.zh-CN.md`, `CONTRIBUTING.ja.md`, `CONTRIBUTING.ko.md`
- `docs/*.md` → `docs/{zh-CN,ja,ko}/*.md`

English is the source of truth. When the English text changes, update translations in the same PR if you can, or open a follow-up issue labeled `documentation`.