# Publishing checklist

This is the gate before the repository goes public on GitHub. It is deliberately
manual: publishing is a human decision, not an automated one.

> The canonical copy lives on the internal server. Nothing here creates or
> pushes to a public repository by itself.

## Decision log

- 2026-12-09: repository confirmed as `ataola/zjt`; metadata (description and
  topics) approved; publish date was still TBD.
- 2026-12-10: **published**. The 2020 Node scaffold that used to occupy
  `ataola/zjt` was renamed to `ataola/zjt-node-legacy` (its npm package
  `@ataola/zjt` 1.0.3 keeps working through the rename redirect). A fresh repo
  was created, `main` (`ef47c3c`) and all 12 tags were pushed from the Mac, and
  the repository was switched to public after review. `ci` is green on `main`.
  Remaining manual settings: description, topics, branch protection, private
  vulnerability reporting.
- 2026-12-10: GitHub release automation added (`.github/workflows/release.yml`).
  Note that pushing more than three tags at once produces **no** `push` events
  for tags on GitHub, so tag-triggered workflows must be tested one tag at a time.
- 2026-12-10: Dependabot PRs #2/#3/#4 were merged before the merge button was
  switched to squash-only, so `main` carries three bot merge commits. They are
  kept: the branch is published and the rulesets block force pushes. Squash-only
  is now the only allowed merge method.

## 1. Ready on this side

- [ ] `bash tests/run.sh` passes locally (currently 46 checks).
- [ ] CI is green on the latest commit.
- [ ] `zjt --version` matches the newest tag.
- [ ] No credentials, internal addresses, hostnames or personal paths in the tree:
      `grep -rnE "192\.168\.|/vol[12]/|zjt\.lan|BEGIN .*PRIVATE KEY|sk-[A-Za-z0-9]{8,}" .`
- [ ] No files over 1 MB (`find . -type f -size +1M`, excluding `.git`).
- [ ] `git status` is clean and every commit is meant to be public.
- [ ] LICENSE, README (4 languages), CONTRIBUTING (4), SECURITY (4),
      CODE_OF_CONDUCT, `.github/ISSUE_TEMPLATE/`, `PULL_REQUEST_TEMPLATE.md`,
      `CODEOWNERS`, `.github/workflows/ci.yml` are present.

## 2. One-time setup on GitHub

- [ ] Create `ataola/zjt`, **public**, default branch `main`, no auto-init.
      (Done 2026-12-10: created private, pushed, then flipped to public.)
- [ ] Description: `zjt — the Swiss Army knife for AI-era workflows`.
- [ ] Topics: `ai`, `agents`, `cli`, `tmux`, `bash`, `orchestration`,
      `multi-agent`, `self-hosted`.
- [ ] Branch protection on `main`: no force push, no deletion.
- [ ] Settings → Security: enable private vulnerability reporting.
- [ ] Actions: allow the workflows in `.github/workflows/`.
- [ ] Optional: enable Discussions, or keep questions in issues.

## 2b. Settings applied by hand (2026-12-10)

These are web-UI toggles: they cannot be set with a read-only token.

| Where | Setting | Value |
| --- | --- | --- |
| About | Description | `One entry point for many AI CLIs: shared tmux/screen layout, cross-machine state, advisory write leases. Thin bash core, zero dependencies.` |
| About | Topics | `ai-agents, multi-agent, agent-orchestration, ai-cli, cli, tmux, bash, developer-tools, self-hosted, workflow-automation` |
| Settings → General | Social preview | upload `docs/social-preview.png` (regenerate with `scripts/social-preview.py`) |
| Settings → General | Merge button | allow **squash** only, tick *Automatically delete head branches* |
| Settings → Rules → main | Protection | no force push, no deletion, require `ci` before merging |
| Settings → Rules → tags | Protection | pattern `v*`, block deletion and force push |
| Settings → Features | Wiki | off (docs live in `docs/`) |
| Settings → Features | Discussions | on (Q&A + show and tell) |
| Settings → Features | Projects | off (the Gitea board is the only backlog) |
| Security | Dependabot alerts + security updates | on |
| Security | CodeQL | **advanced** setup only — the workflow is `.github/workflows/codeql.yml`; do not also enable default setup |
| Security | Secret scanning + push protection | on |
| Security | Private vulnerability reporting | on (`SECURITY.md` is the policy) |

Files that carry the rest (versioned, no UI needed): `.github/labels.yml`
(applied by the `labels` workflow), `.github/dependabot.yml`,
`.github/ISSUE_TEMPLATE/*.yml` (issue forms), `AGENTS.md` and
`.github/copilot-instructions.md` for coding agents.

Sync rule after a GitHub merge: the merge lands on GitHub only, so on the Mac run
`git pull --rebase github main` and push the result to Gitea (`origin`). Do that
**before** committing anything to Gitea, otherwise the two remotes diverge and
Gitea needs a force-push with `enable_force_push` flipped on temporarily
(done once, 2026-12-10). Set the merge button to squash only so merges do not
add merge commits.

Not done on purpose:

- No automatic PR labeler. `pull_request_target` is blocked by default in public
  repositories since 2026-12-02, and `pull_request` hands Dependabot and fork
  PRs a read-only token, so a labeler would fail exactly where it is needed.
  Dependabot still labels its own PRs from `.github/dependabot.yml`.
- No Projects board: the Gitea issues are the only backlog (decision 2026-12-09).
- No Wiki: `docs/` is the source, and Gitea keeps the internal wiki.

## 3. First push (from the Mac, after review)

```bash
git remote add github git@github.com:ataola/zjt.git
git push github main
git push github --tags
git ls-remote github refs/heads/main   # read back the SHA
```

- Do **not** push from the internal server: public pushes happen from the Mac
  with review.
- Do **not** rewrite history or move tags that were already pushed.
- After the first push, set `github` as the `origin` of a fresh clone for
  contributors; keep the internal remote as `internal`.

## 4. Post-push verification

- [ ] README renders: logo, badges, language links, command table.
- [ ] Issue templates and the PR template show up on "New issue" / "New PR".
- [ ] `CI` is green on GitHub Actions (Ubuntu).
- [ ] Tags and the release page are visible. Releases are created by
      `.github/workflows/release.yml` on every `v*` tag: it builds the five
      `zjt-serve` binaries and attaches them. Push tags **one at a time** —
      GitHub does not emit tag `push` events when more than three land in one
      push.
- [ ] Fresh machine check:

```bash
git clone https://github.com/ataola/zjt.git ~/work/zjt
~/work/zjt/scripts/install.sh
zjt init --name demo && zjt doctor
```

- [ ] Container check: `docker build -t zjt:test . && docker run --rm zjt:test --version`.

## 5. Known gaps (not blockers)

- Homebrew tap (#16) — needs a tap repository and a Mac.
- Native review of the Japanese and Korean translations (#13).
- The container image is built locally; it is not published to a registry.

## 6. If something leaks

1. Delete the GitHub repository (first push only) or force-push a cleaned history
   **before anyone clones it**; otherwise treat the data as public.
2. Rotate every credential that appeared, even briefly.
3. Record what happened in the internal archive, and add a check that would have
   caught it.