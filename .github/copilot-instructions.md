# Copilot instructions

`AGENTS.md` in the repository root is the single source of rules for coding
agents. Read it first; this file only repeats the parts that matter for a diff.

- bash 3.2 + coreutils only. No new runtime dependencies, no bash 4 features.
- `bin/zjt` stays a dispatcher; put behaviour in `libexec/zjt-<name>`.
- Missing tools must degrade (tmux → screen → headless), never abort.
- Before proposing a patch, run `bash tests/run.sh`, `bash tests/contract.sh`
  and `shellcheck -S warning` on the files you touched.
- When behaviour changes, update `docs/` and all four READMEs in the same change.
- Never include credentials, internal hostnames, private paths, or personal
  machine details in code, docs, or issue text.
