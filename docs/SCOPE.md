# Scope

> One sentence: zjt is an **entry point and collaboration layer**. The tools and services it launches are not its responsibility.

**English** | [简体中文](zh-CN/SCOPE.md) | [日本語](ja/SCOPE.md) | [한국어](ko/SCOPE.md)

## In scope

| Area | What it does |
|---|---|
| Session layout | Fixed tmux windows; headless when tmux is absent |
| Adapters | Declarative description of any AI CLI's one-shot call |
| State | Who is working on what, which task went where, receipts and blocks |
| Write leases | Advisory per-scope locks |
| Cross-machine | SSH `rpc` plus a git event repository |
| Worktrees | One isolated directory per task |
| Health and migration | `doctor`, `export` / `init --import` |

## Out of scope

| Not doing | Why |
|---|---|
| Managing each AI tool's own config | That belongs to the tool; zjt only describes how to launch it |
| Storing credentials | Adapters name environment variables; the user's shell provides values |
| Owning dashboards, services, alerting | They do not belong in this repository; use an extension subcommand |
| Enforced mutual exclusion | Leases are advisory; enforcement is worktrees and file permissions |
| Automatic model selection or fallback | Switching models mid-task drifts behavior and can lower the trust level |
| Distributed consensus | Single user, few nodes; a local file is the authority |
| Adding runtime dependencies | bash 3.2 + coreutils is a hard ceiling |

## Does a feature belong in zjt?

1. Is it a step *between* tools or machines? If not, it belongs to its own project.
2. Is it still useful on a different machine? If not, put it in the extension directory, not the core.
3. Does it slow down startup or add a dependency? If yes, reconsider it or make it an on-demand subcommand.

Last verified: 2026-12-09.