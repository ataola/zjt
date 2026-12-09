# Security Policy

**English** | [简体中文](SECURITY.zh-CN.md) | [日本語](SECURITY.ja.md) | [한국어](SECURITY.ko.md)

## Supported versions

| Version | Supported |
|---|---|
| 0.2.x | Yes |
| 0.1.x | No — upgrade to 0.2.x |

## Reporting a vulnerability

**Do not open a public issue.**

- Preferred: use GitHub's private vulnerability reporting ("Report a vulnerability" on the Security tab) once the GitHub mirror is available.
- Otherwise: contact the maintainer, [@ataola](https://github.com/ataola), directly on GitHub and ask for a private channel.

Please include:

- affected version (`zjt --version`) and platform;
- the smallest reproduction you can produce;
- what an attacker gains (read a file, run a command, escape the intended scope);
- whether the issue requires a malicious peer, a malicious task payload, or only local access.

You can expect an acknowledgement on a best-effort basis, usually within a week. This is a single-maintainer project and there is no bug bounty.

## Scope

In scope:

- command or argument injection through task text, adapter fields, or `node.conf`;
- path traversal through `scope`, task IDs, or peer names;
- SSH/RPC surface: anything that lets a restricted peer key obtain more than `zjt rpc serve`;
- secret leakage into logs, events, or the synced repository.

Out of scope by design:

- **Lease bypass.** Leases are advisory. Any local process can ignore them; the only enforcement is worktrees and filesystem permissions. This is documented, not a vulnerability.
- A local user with write access to the config or state directory. They can already run the binary.
- Denial of service through a huge event log or a slow peer.

## Handling

1. The maintainer reproduces privately and confirms impact.
2. A fix lands on `main` with a `CHANGELOG.md` entry that does not disclose the details.
3. A patched tag is released; the report is disclosed after users have had a reasonable window to upgrade.
4. Credit is given unless you ask otherwise.