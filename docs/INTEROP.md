# Interop: MCP and A2A

Status: research note. **No implementation is planned in the core.** This
document decides how zjt should relate to the two protocols that keep coming up,
and what stays out on purpose.

## The question

Should zjt speak MCP, A2A, or both?

- **MCP** (Model Context Protocol) connects an AI host to tools and data. It is
  JSON-RPC 2.0 over stdio or Streamable HTTP, with capabilities negotiated at
  `initialize`, and exposes tools, resources and prompts. Remote servers add an
  OAuth-based auth story.
- **A2A** (Agent2Agent) connects agents to each other across vendors. It uses an
  Agent Card at a well-known URL for discovery, JSON-RPC 2.0 for tasks, task
  states (submitted / working / input-required / completed / failed / canceled),
  SSE streaming and push notifications. It was donated to the Linux Foundation.

Both are network protocols with a service process. zjt is a local substrate with
files, ssh and no listener. That mismatch is the whole answer.

## Where zjt sits

zjt coordinates **processes and state**: it lays out terminal windows, records
what agents are doing, hands out advisory write leases, dispatches tasks to
another machine over ssh, and keeps the event log in git.

It does not run an agent graph, route tool calls, or expose a service. MCP and A2A
solve problems one or two layers above that.

## Options

| Option | What it would add | Cost | Risk | Fit with zjt |
|---|---|---|---|---|
| Do nothing | — | none | none | Perfect for the core |
| Read-only MCP server (extension) | an MCP host can ask for agents, tasks, leases, recent events | small: one stdio process, no listener | low: read-only, local | Good, as an extension |
| Writable MCP server | MCP hosts could create tasks and take leases | medium: validation, idempotency, conflict rules | medium: two writers, advisory lease semantics to explain | Later, opt-in, still an extension |
| Consume MCP tools in the dispatcher | zjt calls tools itself | large: becomes a tool router | high: duplicates what agent CLIs already do | No |
| A2A bridge | remote agents can see and take zjt tasks | large: HTTP listener, auth, task mapping, discovery | high: network-facing service, new trust boundary | No in core; extension only if demanded |

## Recommendation

1. **Keep the core protocol-free.** Task files, the event log and `zjt rpc` stay
   the only contracts. No HTTP listener, no OAuth, no discovery endpoint.
2. **If MCP interop is wanted, ship a read-only stdio MCP server as an extension**
   (`zjt-mcp`, under `extensions/`). It would expose:
   - `agents.status` — latest state per agent
   - `tasks.list` / `tasks.get` — from `tasks/`
   - `leases.list` — scope, holder, remaining time
   - `events.tail` — the most recent N events
   A writable variant (`tasks.new`, `lease.take`) only after real demand, behind an
   explicit `--allow-writes` flag, with the advisory nature of leases stated in
   the tool description.
3. **Do not consume MCP tools in the dispatcher.** The CLIs already have their own
   MCP clients and tool policies. Turning zjt into a tool router would duplicate
   that and create a second place where permissions live.
4. **Do not implement A2A in the core.** A bridge, if it ever exists, is an
   extension that mirrors tasks one way and runs as a process the user starts. It
   must state clearly which fields are lossy and who authenticates callers.
5. **Never let a protocol rewrite the source of truth.** The event log stays
   TSV, tasks stay `key = value`. Bridges translate; they do not own the data.

## Trust notes

- A stdio MCP server runs with the user's privileges. Read-only tools are cheap
  to audit; write tools are not.
- An A2A endpoint is network-facing. It needs authentication, rate limits and an
  explicit decision about which tasks may leave the machine. That is a different
  product, not a flag.
- Advisory leases stay advisory no matter which protocol asks for them.

## Non-goals

- Becoming an MCP hub, tool registry or gateway.
- Hosting agent cards or discovery for third parties.
- Multi-tenant task routing.
- Replacing an agent framework's own graph or memory.

## Open questions

- Which MCP host would actually consume zjt state first? Without one, there is no
  reason to build even the read-only server.
- For a writable bridge: how are duplicate task IDs handled if two hosts create
  the same work?
- For A2A: who authenticates a remote agent, and what stops it from taking a lease
  it should not own?

Decision date: 2026-12-09. Revisit after v1.0, or earlier if a real integration
request appears with a named consumer.