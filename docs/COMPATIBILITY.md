# Compatibility policy

Status: draft for v1.0. This file is the contract we will freeze at v1.0; until
then it describes intent, and deviations must be called out in the changelog.

## Stable contracts

Changing any of these is a **major** version change.

### Event log

`events/<node-id>/<YYYY-MM>.tsv`, seven tab-separated columns in this order:

```
ts  kind  agent  parent  task  scope  note
```

- `ts` is UTC ISO 8601.
- Known `kind` values: `start`, `done`, `block`, `note`, `task.new`, `task.run`,
  `task.done`, `task.failed`, `task.queued`.
- Values never contain tabs or newlines.
- New kinds may be added; existing kinds keep their meaning.

### RPC protocol

- `proto=1`, one `key=value` per line, request starts with `op=`, reply starts
  with `ok=1` or `ok=0`.
- Operations: `ping`, `capabilities`, `status`, `lease.take`, `lease.free`,
  `task.dispatch`.
- Adding an operation is compatible. Removing one, or changing its required
  inputs or semantics, requires a new `proto` version.

### Configuration keys

- `node.conf`: `id`, `name`, `created`, `peer.<name>`, `repo.<alias>`.
- `layout.conf`: `window.<n>.name|dir|adapter|command`.
- Adapters: `name`, `binary`, `detect`, `oneshot.args`, `result.capture`,
  `env_pass`, `trust`.
- `gate.conf`: `io.*`, `cpu.*`, `memory.*` with `yellow` and `red`.

Unknown keys are ignored. New keys are optional and have documented defaults.
Keys are never renamed in a minor release.

### Directories

- Config: `$ZJT_CONFIG_DIR` (`node.conf`, `layout.conf`, `adapters/`).
- State: `$ZJT_STATE_DIR` (`leases/`, `run/outbox/`).
- Data: `$ZJT_DATA_DIR` (`sync/events/`, `sync/tasks/`, `sync/checkpoints/`).

Moving a directory requires a migration note and at least one minor release of
backward compatibility.

### File formats

- Task files: `id`, `to`, `from`, `scope`, `goal`, `acceptance`, `state`,
  `created`, `started`, `finished`, `result`, `timeout`.
  `state` is one of `queued`, `running`, `done`, `failed`.
- Lease files: `scope`, `holder`, `taken`, `expiry` (epoch seconds).
- Checkpoints: `checkpoints/<C-XXXX>.md`, body budget 60 lines.

### Exit codes

`0` success, `2` usage error, `3` denied by lease or red gate, `4` peer
unreachable, `124` timeout.

### Machine output

`--json` is available for `agent status`, `task list`, `outbox list`,
`sync status`, `gate` and `doctor`. Field names and types documented in
`docs/CONTRACTS.md` are stable. JSON consumers must ignore unknown fields.

## Not stable

These may change in any release:

- Human-readable text, colors, table widths and the banner.
- Log and error wording.
- Internal structure (files under `libexec/`, helper functions).
- Default values that are not part of a contract (for example a backoff
  sequence), unless a document says otherwise. Changes still get a changelog
  line.

## Deprecation process

1. Open an issue labeled `deprecation` with the change, the replacement and the
   migration steps.
2. Keep the old behaviour for at least one minor release; warn when practical.
3. Remove it only in a major release, with a `Removed` changelog entry and a
   migration note.
4. Never rewrite published tags and never rewrite public history.

## State migration

- The directory layout introduced in v0.1 is final. New fields are added with a
  default; existing fields are never renamed.
- If an on-disk format must change, add a new file or a new column rather than
  reinterpreting an old one.
- Extensions (for example `extensions/dashboard`) read the core data but do not
  define it. Their own compatibility is their responsibility.

## Versioning

- SemVer: major = stable contracts, minor = features, patch = fixes and docs.
- `proto` versions independently from the package version.
- Release notes are generated from commits; the changelog is curated by hand.

## v1.0 exit criteria

- [x] The contracts above are documented and covered by `tests/contract.sh`.
- [ ] Deprecation process exercised at least once.
- [ ] GitHub publication done (#20) and one external install verified.
- [ ] Japanese and Korean docs reviewed by native speakers (#13).
- [ ] At least one packaging path beyond the tarball (Homebrew #16 or a registry
      image #28).
- [ ] No known data-loss or contract-breaking bug open.

## Out of scope

Extensions, adapters for third-party CLIs, and protocol bridges (see
`docs/INTEROP.md`) are not part of this policy. They may change without a core
major version, as long as the core contracts above are respected.