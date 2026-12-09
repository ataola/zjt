# How we use Gitea

A small repository can use Wiki, Projects and Packages without adding process
weight. This is the template we copy to other repositories; the live instance is
the reference implementation.

## Issues are the only backlog

- Open issues are work not done; closed issues are work shipped.
- Every issue carries an acceptance line. No acceptance, no merge.
- Closing leaves a comment with the commit and the verification output.
- Milestones map to releases (`v0.5.x`, `v0.6.x`), not to dates.

## Projects are a view of the same issues

- One repository project with three columns: **Todo**, **In progress**, **Done**.
- The board is a view. Never create a card that is not an issue.
- Move a card when the issue moves; the issue stays the source of truth.

Current board: open work in Todo, closed work in Done. "In progress" is used only
while someone is actively working, not as a parking lot.

## Wiki is navigation, FAQ and recipes

- The wiki is an entry point, not a copy of the documentation.
- Reference material stays in the repository; wiki pages link to it.
- When wiki and repository disagree, the repository wins.
- One topic per page. Home links to README, architecture, scope, roadmap and the
  compatibility policy; FAQ answers recurring questions; Deploy holds recipes.

The wiki is a separate git repository (`<repo>.wiki.git`), so it can be cloned
and edited offline like any other page source.

## Packages are artifacts

Gitea's package registry holds build outputs next to the source and the release
notes. We publish the container image there:

```bash
docker tag zjt:test <gitea-host>/<owner>/<repo>:<version>
docker login <gitea-host> -u <user>      # password = a token with package scope
docker push <gitea-host>/<owner>/<repo>:<version>
```

Rules:

- Package version matches the release tag.
- A package is public only if the repository is public and the content is
  publishable; never push secrets or private configuration.
- Pull and run the pushed tag once before announcing a release.

Gitea also supports generic, npm, PyPI, Go, Cargo and other package types; use
the one that matches the artifact instead of inventing a custom layout.

Automation: the release workflow builds and pushes `<registry>/<owner>/<repo>:<version>`
on every `v*` tag. It refuses to push when `zjt --version` does not match the tag,
and only moves `latest` for non-prerelease tags. It needs a `REGISTRY_TOKEN` secret
with `write:package`.

## Releases

- Tag `vX.Y.Z` on `main`; CI generates the notes from commits.
- Attach or reference the artifact (package or release asset).
- Pushed tags are never moved; fix forward with a patch release.

## Bootstrap checklist for a new repository

1. Labels: `bug`, `enhancement`, `documentation`, `question`.
2. Milestone for the next release.
3. Project with Todo / In progress / Done.
4. Wiki `Home` with links to README and docs.
5. Issue and PR templates, `CODEOWNERS`, `SECURITY.md`.
6. Enable the package registry when the first artifact exists.

## What not to do

- Do not keep a second todo list on the board that is not issues.
- Do not duplicate reference documentation in the wiki.
- Do not push artifacts that contain credentials or internal addresses.
- Do not treat the board as a permission system; leases and worktrees are the
  concurrency control.