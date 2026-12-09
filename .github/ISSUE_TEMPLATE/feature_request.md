---
name: Feature request
about: Propose a capability, not an implementation
title: "[feat] "
labels: enhancement
assignees: ''
---

## Problem

What are you unable to do today? Describe the workflow, not the command name.

## Why the core

Read [docs/SCOPE.md](../docs/SCOPE.md) first. Explain why this belongs in the core rather than in `ZJT_EXTRA_PATH`:

- Is it a step *between* tools or machines?
- Does it need to work on every install?
- Does it stay useful when the project is moved to another platform?

## Proposed behavior

What a user would type, and what they would see. A rough sketch is enough.

## Dependencies

- [ ] No new runtime dependencies
- [ ] Needs (name it, and explain why it cannot be avoided)

## Acceptance

One command or test that proves it works:

```
# e.g. zjt <cmd> --json | checks
```