<!-- Keep this PR self-contained. Describe the change, why it is needed, and the evidence. -->

### Related issues

Closes #

### What changed and why

<!--
Explain the problem first, then the fix. Assume the reviewer has not worked in
this part of the codebase.
-->

### How it was tested

<!--
Only report what you actually ran and saw. Do not present expected results as
observed results. CI output does not belong here.
-->

```
# command
# output
```

### Checklist

- [ ] `bash -n bin/zjt lib/zjt_lib.sh libexec/* scripts/*.sh tests/*.sh` passes
- [ ] `bash tests/run.sh` passes
- [ ] New behavior has a test
- [ ] `CHANGELOG.md` updated under `Unreleased` (user-visible changes)
- [ ] English docs updated; translations updated where possible
- [ ] No credentials, private hosts, or personal paths in the diff

### Authorship

- [ ] I wrote this change
- [ ] An AI agent wrote it under my direction, and I reviewed every line

If an AI agent participated, name the tool and the human who approved the change: