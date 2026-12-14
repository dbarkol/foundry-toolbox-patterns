# How could a discovery layer route across a growing set of Toolboxes and MCP servers?

Research for issue #9 (part of #1). It broadens the brief's P02 (custom router over domain Toolboxes) and P08h (agent/router → multiple domain Toolboxes). All sources were retrieved on **2026-12-13**.

This file doesn't repeat earlier findings. Endpoint shapes, Tool Search mechanics, auth types, and AI Gateway schema are in [foundry-toolbox.md](foundry-toolbox.md) and [ai-gateway.md](ai-gateway.md). Those findings are cited here as **[PRIOR]**.

## Evidence labels

| Label | Meaning |
| --- | --- |
| **[DOC]** | Documented on learn.microsoft.com. |
| **[SPEC]** | Official spec or SDK source: Azure REST TypeSpec, MCP specification or extension, MCP registry repo docs. |
| **[OBS]** | Observed live this week by the maintainer and reported in the research request. Raw evidence isn't in `results/` yet. |
| **[PRIOR]** | Established in an earlier research file in this folder. |
| **[INFERENCE]** | Our reasoning from the cited sources. It isn't a documented fact. |
| **[UNKNOWN]** | Not documented in any source listed here. These are open questions to settle with an observed Outcome. |

## Sources

| ID | Source | Last updated (page metadata or last commit) |
| --- | --- | --- |
| D1 | [Use skills in Foundry (preview)](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/skills) | 2026-12-06 |
| D2 | [Create and manage a toolbox](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/toolbox) | 2026-12-09 |
| D3 | [Enable tool search in a toolbox](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/tool-search) | 2026-11-24 |
| D4 | [What is Toolbox in Foundry?](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/toolbox-overview) | 2026-12-09 |
| D5 | [Use the Microsoft Copilot harness with prompt agents](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/use-tools-skills-copilot-harness) | 2026-12-09 |
| D6 | [Create a private tool catalog (preview)](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/private-tool-catalog) | 2026-11-24 |
| D7 | `https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/tool-catalog`. It now serves the "What is Toolbox in Foundry?" page (same title and date as D4). | 2026-12-09 |
| D8 | [Register and discover MCP servers in your API inventory](https://learn.microsoft.com/en-us/azure/api-center/register-discover-mcp-server) (API Center) | 2026-11-03 |
| D9 | [Discover APIs with the Azure API Center MCP server](https://learn.microsoft.com/en-us/azure/api-center/discover-catalog-mcp-server) | 2026-08-03 |
| D10 | [Register and discover skills in your API inventory](https://learn.microsoft.com/en-us/azure/api-center/register-discover-skills) (API Center) | 2026-06-02 |
| D11 | [Azure AI Gateway concepts](https://learn.microsoft.com/en-us/azure/ai-gateway/concepts) | 2026-11-18 |
| D12 | [Connect Azure AI Gateway to Microsoft Agent 365 (preview)](https://learn.microsoft.com/en-us/microsoft-agent-365/admin/connect-azure-ai-gateway) | 2026-12-11 |
| S1 | [Toolbox REST routes `routes.tsp`](https://github.com/Azure/azure-rest-api-specs/blob/main/specification/ai-foundry/data-plane/Foundry/src/toolboxes/routes.tsp) and [`models.tsp`](https://github.com/Azure/azure-rest-api-specs/blob/main/specification/ai-foundry/data-plane/Foundry/src/toolboxes/models.tsp) | folder last commit 2026-12-14T06:31Z |
| S2 | [MCP Skills extension overview](https://modelcontextprotocol.io/extensions/skills/overview) (`io.modelcontextprotocol/skills`, SEP-2640 Final) and [ext-skills repo](https://github.com/modelcontextprotocol/ext-skills) | repo last commit 2026-11-29 |
| S3 | [MCP Registry README](https://github.com/modelcontextprotocol/registry), [`about.mdx`](https://github.com/modelcontextprotocol/registry/blob/main/docs/modelcontextprotocol-io/about.mdx), [`registry-aggregators.mdx`](https://github.com/modelcontextprotocol/registry/blob/main/docs/modelcontextprotocol-io/registry-aggregators.mdx), [`generic-registry-api.md`](https://github.com/modelcontextprotocol/registry/blob/main/docs/reference/api/generic-registry-api.md), [`registry-authorization.md`](https://github.com/modelcontextprotocol/registry/blob/main/docs/reference/api/registry-authorization.md) | repo last commit 2026-12-13T23:15Z |
| O1 | Maintainer live check: Toolbox A → Toolbox B nesting works. Tool names are `{A label}___{B label}___{tool}`. | week of 2026-12-07 |
| O2 | Maintainer live check: an AI Gateway `toolServer` can front a Toolbox. Tool names are `{namespace}_{toolbox tool}`. | week of 2026-12-07 |
| O3 | Maintainer live check: Tool Search is BM25 with a limit of 10 results. This matches [PRIOR] and D3. | week of 2026-12-07 |

## Three jobs, kept apart

- **Discovery:** what capabilities exist and where.
- **Routing:** which Toolbox or tool to call for a given request.
- **Authorization:** whether this caller may call it.

The brief requires that search results never grant access. Every block below is graded against these three jobs.

---

## 1. Foundry Skills on a Toolbox

**What a skill is.**

- A skill is a folder with a `SKILL.md` file (YAML front matter `name` + `description`, then Markdown instructions) and optional supporting files. It follows the open Agent Skills format [DOC D1].
- Skills are stored centrally through a versioned Skills API at `{project}/skills`. Versions are immutable, and the parent skill tracks a `default_version` [DOC D1].
- Skills are **preview** on Learn [DOC D1, D4]. This conflicts with the SDK changelog, which calls them GA [PRIOR].

**How a skill gets onto a Toolbox.**

- A Toolbox version has a top-level `skills` array of `skill_reference` entries alongside `tools` [DOC D1, D2; SPEC S1 `ToolboxSkillReference {name, version?}`].
- If `version` is omitted, the reference follows the skill's `default_version`. Set `version` to pin an immutable snapshot [DOC D1].
- **Skills must be in the same Foundry project as the Toolbox. "Cross-project references aren't supported."** [DOC D1, D2]

**How the agent selects a skill.**

- The Toolbox advertises the MCP Skills extension `io.modelcontextprotocol/skills` [DOC D1, D2].
- The client discovers skills with `skills/list` or `skills/get`, then reads `SKILL.md` with `resources/read`, after any required approval [DOC D1].
- Selection belongs to the host, not the server [SPEC S2]:
  - "Skills can be selected by the model based on their names and descriptions, or explicitly by the user. The extension does not mandate a specific user interaction model."
  - "Reading `SKILL.md` through `resources/read` does not itself activate a skill."
- Microsoft Agent Framework's `AgentSkillsProvider` uses progressive disclosure [DOC D1]:
  1. It injects skill names and descriptions into the system prompt.
  2. It loads the full body only when the model decides the skill is relevant.
  3. It reads resources on demand.
- In other words, the **model picks the skill from its name and description**. There's no ranking or search step like Tool Search.
- Skill identity is (originating server, URI). "Names are labels and are not guaranteed to be unique." [SPEC S2] So two Toolboxes can each expose a skill with the same name.
- Prompt agents on the Copilot harness can reference skills directly, or "discover skills attached to a compatible toolbox" [DOC D5].

**What it contributes.**

| Job | Contribution |
| --- | --- |
| Discovery | Yes, of *procedures*, not endpoints. `skills/list` advertises playbooks such as "for order questions, use tools prefixed `orders___`". |
| Routing | Indirect only. A skill body can tell the model which tool or nested label to use, but nothing enforces it. It's guidance in context. **[INFERENCE]** |
| Authorization | None. A skill grants no tool access. D2 separately requires the *reading* identity to have access to the skill resources: a `403` on `resources/read` must be fixed by the project owner. |

**Native or custom:** Native, preview. Hosting skills on a Toolbox and listing them is native. Using a skill to *route across Toolboxes* is a custom convention written in skill text. It isn't a platform feature.

**How a new Toolbox or server becomes discoverable through skills:**

1. Write a skill that describes it.
2. Create a new Toolbox version that references the skill.
3. Promote that version. Imperative azd skill changes "don't take effect for MCP clients until you promote the new version with `azd ai toolbox publish`" [DOC D1].

Editing an existing skill only needs a new skill version and a `default_version` change, as long as the Toolbox reference doesn't pin a version [DOC D1]. The client also has to support the Skills extension [DOC D1].

## 2. Tool Search

The mechanics are [PRIOR] and [DOC D3], confirmed live [OBS O3]:

- BM25 over tool name, description, and parameters
- `limit` defaults to 5, max 10
- `tool_search` and `call_tool` meta-tools
- pinning, `additional_search_text`, and per-user auto-pinning

What matters here:

- The Toolbox overview frames Tool Search as the **Discover** pillar: "A single toolbox can hold hundreds of tools without flooding the model's context." [DOC D4]
- Scope is **one Toolbox**. With `toolbox_search` on, "no other toolbox tools appear in `tools/list`"; tools attached directly to an agent stay visible [DOC D3]. Nothing describes searching *across* Toolboxes. Tool Search isn't available as a direct agent tool [DOC D4].
- `call_tool` invokes "any discovered tool by name" [DOC D3].
- **[UNKNOWN]** Whether `call_tool` rejects a valid tool name that `tool_search` didn't return in this turn. Either way, search isn't an authorization layer. Everything in the Toolbox is reachable by anyone who can call its endpoint.

| Job | Contribution |
| --- | --- |
| Discovery | Yes. This is native runtime discovery of tools inside one Toolbox. |
| Routing | Yes, within one Toolbox: lexical top-k (≤10) and then `call_tool`. No semantic ranking and no domain grouping [DOC D3]. |
| Authorization | None. Access is decided by the caller's access to the Toolbox endpoint (Foundry User on the project) and by each tool's connection identity [PRIOR]. |

**Native or custom:** Native, GA on Learn.

**How a new Toolbox or server becomes discoverable through Tool Search:**

1. Add it as a tool entry (an MCP `server_url`, which can be another Toolbox per O1).
2. Create a new version.
3. Promote it.

Indexing is automatic: "Foundry indexes each tool's name, description, and parameter information" when `tool_search` is called [DOC D3].

**Open questions:**

- **[UNKNOWN]** Index freshness when an *existing* child MCP server adds a tool without a new parent version.
- **[UNKNOWN]** Whether a parent's Tool Search indexes a nested child's real tools or only the child's own `tool_search`/`call_tool` meta-tools. This is P08c, still open.

## 3. Nested Toolboxes

- **Works live [OBS O1].** Child tools are flattened into the parent's `tools/list` as `{A label}___{B label}___{tool}`.
- **Conflicts with the docs.** D2 documents MCP tool names as `{server_label}.{tool_name}` with a dot. The observed separator is a triple underscore, so don't hard-code either; parse what `tools/list` returns.
- Nesting is still **not documented** as a supported topology. The audience, metadata propagation, and approval propagation questions in [PRIOR] stay open, except that `tools/list` and invocation now pass.

| Job | Contribution |
| --- | --- |
| Discovery | Yes. One endpoint exposes many child Toolboxes' tools, and the label prefix acts as a domain namespace [OBS O1]. |
| Routing | Yes, structurally. The parent forwards `tools/call` to the right child by prefix. Combined with Tool Search on the parent, this is the most "native-looking" router available. The cross-hop Tool Search behavior is **[UNKNOWN]** (P08c). |
| Authorization | Two layers: the caller must have access to parent A, and A's connection identity must have access to B. With `user-entra-token`, the end user needs Foundry User on B's project too [PRIOR]. That's the only documented way to keep per-user authorization at the child. With app-only identities (`project-managed-identity`, `agentic-identity`), anyone who can call A can reach all of B. |

**Native or custom:** Works without custom code, but it's **not documented as a supported feature**. By this repo's rule (built-in capability only counts as supported), record it as *observed PASS, undocumented*. Don't call it "supported".

**How a new Toolbox becomes discoverable:**

1. Create a project connection for it.
2. Add an MCP tool entry to the parent.
3. Create a new parent version and promote it.

Consumers don't change, because they keep calling the parent's default endpoint [PRIOR].

**Open questions:**

- **[UNKNOWN]** Whether a *child's* newly promoted version or newly added tool appears in the parent without a parent version bump. If the parent connects to B's default `/mcp` endpoint, it probably does. Not tested.

## 4. AI Gateway federation and allow-lists

- A federated MCP server "combines tools from backend services behind one MCP endpoint. A backend can be a remote MCP server, an OpenAPI-described API, or a built-in connector." [DOC D11]
- The schema is `toolServers.endpoints[]`, each with a `namespace`, a per-source `tools[]`, and `failOpen`/`failClosed`. Server-level `allowList`/`blockList` match `<namespace>_<tool>` [PRIOR].
- It can front a Toolbox live, with names `{namespace}_{toolbox tool}` [OBS O2].
- **Runtime discovery:** none beyond the federated server's own `tools/list`. None of the AI Gateway sources we checked document tool search, semantic routing, or a runtime registry endpoint [DOC D11; PRIOR]. **[INFERENCE]** Listing which tool servers exist is a management-plane operation (`az aigateway mcp list`), not something an agent calls at runtime.
- **Inventory:** Agent 365 can sync a connected AI Gateway's MCP servers into the Microsoft 365 admin center, but only through "manual, on-demand synchronization. Scheduled synchronization isn't supported." Frontier preview; Global Administrator required [DOC D12]. That's governance inventory, not runtime routing.

| Job | Contribution |
| --- | --- |
| Discovery | Partial: one aggregated `tools/list`, with tool names prefixed by namespace. No search. |
| Routing | Yes, by namespace. The gateway sends each call to the source that owns the prefix. Choosing *which* tool is still the model's job, or a Toolbox's Tool Search if a Toolbox sits in front (P07). |
| Authorization | Strongest of the native blocks. Caller RBAC scoped per tool server (AI Gateway Tools User), static allow-lists and block-lists, `accessState: blocked`, and Agent 365 tool blocking [PRIOR]. Allow-lists control what's *exposed*, so a tool that isn't listed can't be called. RBAC is per server, not per tool or per user [PRIOR]. |

**Native or custom:** Native. Gateway federation and allow-lists are documented features. The CLI extension is still preview [PRIOR].

**How a new server becomes discoverable:** `az aigateway mcp source add` or a Bicep `endpoints[]` change. That's one config change on the gateway and nothing on the clients. If an `allowList` is set, update it too, because new tools are hidden until they match [PRIOR].

**Open questions:**

- **[UNKNOWN]** Whether a Foundry Toolbox in front of the gateway (P07) picks up new gateway tools without a new Toolbox version.

## 5. Registries

### 5a. MCP Registry (modelcontextprotocol.io)

- It's a metadata registry for **publicly accessible** MCP servers. "The MCP Registry **does not** support private servers... we recommend that you host your own private MCP registry." [SPEC S3 about.mdx]
- It's still in preview. The API froze at v0.1 on 2025-10-24 [SPEC S3 README].
- **Generic Registry API:** `GET /v0.1/servers` (paginated, `updated_since`), plus versions and `latest`, and an optional publish endpoint. It's unauthenticated by default, and subregistries may add OAuth "following the MCP Authorization Specification" [SPEC S3 generic-registry-api, registry-authorization].
- "The MCP Registry is not intended to be directly consumed by host applications." Hosts should consume a downstream subregistry that implements the same OpenAPI spec [SPEC S3 about.mdx].
- There's an experimental `/.well-known/ai-catalog.json` (AI Catalog v0.9 with MCP Server Cards). It's disabled by default and "does not contact the remote servers or verify ownership of their URLs" [SPEC S3 README].
- Registry scopes (`mcp-registry:read/write`) "only control what *types* of operations a user can perform" [SPEC S3 registry-authorization]. Listing a server in a registry never grants access to the server itself.

| Job | Contribution |
| --- | --- |
| Discovery | Yes: server metadata (name, remote URL, transport, packages), but not tool lists. |
| Routing | None. A client has to pick a server and connect to it. |
| Authorization | None for the listed servers. Registry auth covers reading metadata only. |

**Native or custom:** It's an open spec, so it's native to MCP but not to Foundry. For our private Toolboxes the public registry doesn't apply. We'd need a private implementation, and API Center is one (5b).

### 5b. Azure API Center as an MCP registry

- API Center inventories remote and local MCP servers (title, summary, description, use cases, remotes with runtime URL, versions, lifecycle) [DOC D8].
- **Registry endpoint:** `https://<apic>.data.<region>.azure-apicenter.ms/workspaces/default/v0.1/servers` [DOC D8]. Its `v0.1/servers` path matches the MCP Generic Registry API [SPEC S3]. **[INFERENCE]** D8 doesn't claim spec conformance.
- **Doc conflict:** D8's example URL omits `/workspaces`: `https://contoso-api-center.data.eastus.azure-apicenter.ms/default/v0.1/servers`.
- Custom metadata can be mapped into `_meta` namespaces [DOC D8].
- **Auto-sync:** inventory can sync from Azure API Management or from a Git repository [DOC D8]. Sync from the standalone AI Gateway or from Foundry Toolboxes **isn't documented**.
- **API Center MCP server (runtime discovery for agents):** `https://<apic>.data.<region>.azure-apicenter.ms/mcp` exposes `mcp_registry_search` ("by name, type, or metadata") and `mcp_registry_fetch` (endpoints, versions, definitions). It requires the Standard tier [DOC D9].
  - **[UNKNOWN]** The ranking method behind `mcp_registry_search`.
- **Skills too:** API Center can register skills, with an **Allowed tools** field that lists the APIs or MCP servers a skill may use "to help ensure proper governance" [DOC D10].
  - **[UNKNOWN]** Whether anything *enforces* the Allowed tools field. As documented it's metadata.
- **Visibility vs access:** the API Center portal and data API visibility are governed by API Center RBAC (e.g., Azure API Center Data Reader) [DOC D6, D8]. That controls who can *see* entries, not who can call the servers.

| Job | Contribution |
| --- | --- |
| Discovery | Yes. This is the only native, private, cross-project, cross-resource inventory: an MCP-registry-shaped REST endpoint plus an agent-callable search MCP server. |
| Routing | Metadata only. An agent can `mcp_registry_search` → `mcp_registry_fetch` → endpoint URL, but **connecting to that URL is custom client work**. **[INFERENCE]** Prompt agents bind Toolboxes and MCP servers in their definition [DOC D5], so a dynamically fetched URL needs a hosted agent or custom MCP client. |
| Authorization | None for the target servers. Data Reader only governs catalog visibility. The target Toolbox still checks the caller's token and RBAC. This is the property the brief wants: search results never grant access. |

**Native or custom:** The registry and search are native (API Center). Using them to route at runtime is custom.

**How a new Toolbox becomes discoverable:**

1. Register its consumer `/mcp` URL as a remote MCP server asset, manually or through Git sync [DOC D8].
2. Wait for any new Data Reader assignments, which can take "up to 24 hours" to propagate [DOC D6].

Router code doesn't change. **[UNKNOWN]** Whether a Toolbox endpoint (Entra, `?api-version=v1`) registers and validates cleanly as an API Center MCP asset. Not documented and not tested.

### 5c. Foundry's own tool catalog and discovery

- **Private tool catalog (preview):** the Foundry portal's **Build > Tools** page shows MCP servers from an API Center, found "by the API Center name" [DOC D6].
  - It's design-time discovery for *developers* configuring agents, not runtime discovery for agents. A developer still adds the chosen server as a tool [DOC D6].
  - **[UNKNOWN]** Whether the catalog flow can add a server into a *Toolbox*, rather than an agent.
- **Public "tool catalog" concept page:** its URL (D7) now serves the Toolbox overview. **[INFERENCE]** Foundry has folded the catalog story into Toolbox; API Center still links to "Tool catalog for agents in Foundry" [DOC D8].
- **`listToolboxes`:** `GET {project}/toolboxes` lists the Toolboxes in a project [SPEC S1].
  - Versions carry a `description` (≤512 chars), and create requests accept arbitrary `metadata` (`Record<string>`) [SPEC S1 `CreateToolboxVersionRequest`, `MetadataPropertyForResponse`].
  - That's a native, **project-scoped** list with free-form metadata, enough for a per-project lookup. Nothing lists Toolboxes across projects or resources.
- **Foundry MCP Server (preview):** exposes `toolbox_get` and `toolbox_version_get` [DOC D2]. It's a management tool for developers, not a runtime router.

| Job | Contribution |
| --- | --- |
| Discovery | Design-time: portal catalog backed by API Center. Runtime, per project: `listToolboxes` plus `metadata`. |
| Routing | None native. |
| Authorization | None. Listing needs project access; calling still needs Foundry User on the target project [PRIOR]. |

**Native or custom:** The catalog and `listToolboxes` are native. A cross-project runtime directory doesn't exist.

---

## Summary matrix

| Block | Discovery | Routing | Authorization | Native? | New Toolbox or server becomes discoverable by… |
| --- | --- | --- | --- | --- | --- |
| Skills on a Toolbox | Playbooks (`skills/list`) | Advisory text only | None | Native (preview); routing use is custom | New skill, new Toolbox version, promote |
| Tool Search | Tools inside one Toolbox, BM25, ≤10 | Within one Toolbox | None | Native | New Toolbox version with the entry, promote; auto-indexed |
| Nested Toolboxes | Flattened child tools under a label prefix | By prefix | Caller → parent, plus parent connection → child | Observed PASS, **undocumented** | New connection and parent entry, new version, promote |
| AI Gateway federation | Aggregated `tools/list`, no search | By namespace | Per-server RBAC, allow-list and block-list | Native | `mcp source add` (+ allow-list update) |
| MCP Registry | Public server metadata | None | None (metadata only) | Open spec; not for private servers | Publish via `mcp-publisher` (public only) |
| API Center registry | Private server and skill metadata, plus agent search tools | None native | Catalog visibility only | Native registry; runtime use custom | Register the asset (portal or Git sync) |
| Foundry catalog / `listToolboxes` | Portal catalog; per-project list with metadata | None | None | Native | Register in API Center / create a Toolbox with metadata |

**Headline:** no Foundry or Azure feature routes an agent across an open-ended set of Toolboxes. The native pieces each cover part of it:

- Tool Search and nesting give routing *inside* one Toolbox tree.
- AI Gateway gives routing *inside* one federated server, with the best authorization controls.
- API Center gives a private registry that agents can search.

Turning registry entries into routed calls is custom work. In every native option, adding a Toolbox is a **configuration** change (new parent version, gateway source, or registry entry), not a router code change.

---

## Candidate architectures for P02

### Candidate A: catalog Toolbox (nested + Tool Search + skills), the most native

```text
agent ──► Catalog Toolbox (tool_search on, skills: domain playbooks)
            ├── MCP entry → orders Toolbox   (orders___…)
            ├── MCP entry → knowledge Toolbox (knowledge___…)
            └── MCP entry → AI Gateway toolServer (gw___ns_…)
```

- **Discovery:** Tool Search over the flattened child tools, plus `skills/list` playbooks that name domain prefixes.
- **Routing:** BM25 top-10, then `call_tool`, then prefix forwarding to the child.
- **Authorization:** the caller has access to the catalog. Each child is reached with the catalog's connection identity. Use `user-entra-token` so each child project checks the *user* [PRIOR].
- **Adding a Toolbox:** new connection, new catalog version, promote. Consumers don't change.
- **Trade-offs:**
  - Fewest custom parts.
  - BM25 is lexical and capped at 10, so similar domains can collide. Disambiguate with `additional_search_text` and skills.
  - Names grow with depth (`A___B___tool`).
  - Nesting is undocumented, so it could change without notice.
  - App-only connections make authorization all-or-nothing at the catalog.
- **Unknowns:**
  - Whether catalog Tool Search indexes nested child tools (P08c).
  - Whether new tools in a child appear without a new catalog version.
  - Approval-metadata propagation.
  - Tool-name length limits after flattening.
  - Per-user auto-pinning drift [PRIOR].

### Candidate B: gateway-federated catalog, governance first

```text
agent ──► (optional) Toolbox with tool_search ──► AI Gateway toolServer
                                                    ├── ns orders    → orders Toolbox
                                                    ├── ns knowledge → knowledge Toolbox
                                                    └── ns crm       → any MCP server
```

- **Discovery:** the gateway's aggregated `tools/list`. Add a Toolbox with Tool Search in front (P07) if the count exceeds about 10–15 tools.
- **Routing:** gateway forwarding by namespace. Tool selection by the model or by Tool Search.
- **Authorization:** per-toolServer RBAC and allow-lists or block-lists at the gateway. Agent 365 blocking. Gateway → Toolbox uses MI or OBO [PRIOR].
- **Adding a server:** `mcp source add` plus an allow-list edit. With a front Toolbox, possibly nothing else (UNKNOWN).
- **Trade-offs:**
  - Strongest native authorization and inventory (Agent 365).
  - The extra hop adds latency.
  - Delegated identity through the gateway needs `entraOnBehalfOf`, which has no Learn guide [PRIOR].
  - Without a front Toolbox there's no search.
  - Per-tool or per-user visibility isn't available. Allow-lists are per server.
- **Unknowns:**
  - Whether a front Toolbox picks up new gateway tools without a new version.
  - `failOpen` effect on `tools/list`.
  - Gateway → Toolbox RBAC.

### Candidate C: registry-driven router (custom P02, data-driven)

```text
agent/router (hosted, custom MCP client)
  1. mcp_registry_search / GET v0.1/servers (API Center)  ─ or listToolboxes + metadata
  2. choose domain by explicit metadata (and skill guidance)
  3. connect to chosen Toolbox /mcp with the caller's own token
  4. tools/list (or tool_search) → tools/call
```

- **Discovery:** API Center registry (cross-project, private), or `listToolboxes` metadata within one project.
- **Routing:** a **custom** router that matches explicit metadata, as the brief requires. It can still use each Toolbox's Tool Search internally.
- **Authorization:** each target Toolbox checks the caller's own token. Registry visibility (Data Reader) is separate and never enough to call anything. This is the cleanest way to show that discovery is separate from authorization.
- **Adding a Toolbox:** register it in API Center, manually or by Git sync. Router code doesn't change.
- **Trade-offs:**
  - It's the most custom code (dynamic MCP sessions, metadata schema, ambiguity policy).
  - Hosted agent or custom client only, because prompt agents bind Toolboxes statically [DOC D5].
  - Data Reader propagation can take up to 24 hours [DOC D6].
  - Registry staleness has to be handled.
- **Unknowns:**
  - Whether API Center accepts a Toolbox endpoint as an MCP asset.
  - `mcp_registry_search` ranking.
  - Whether the registry `_meta` custom properties carry enough routing metadata.

Hybrids are possible. Example: C chooses a domain, then that domain's Toolbox uses A-style Tool Search internally.

---

## Implications for the map

**Proposed fog update.** Replace the fog "P02 router (custom, explicit metadata)" with **"P02 discovery layer"** and make it testable as Variants:

| Variant | Topology | Expected Outcome basis |
| --- | --- | --- |
| P02a | Custom router over explicit static metadata (the brief's baseline; also P08h) | Custom, labeled as such |
| P02b | Catalog Toolbox: nested domain Toolboxes + Tool Search + skill playbooks (Candidate A) | Observed nesting works (O1). Search across nesting is UNKNOWN. |
| P02c | AI Gateway federated catalog, optionally behind a Toolbox with Tool Search (Candidate B) | DOC federation + O2 |
| P02d | Registry-driven router via API Center (`v0.1/servers` or the `/mcp` search tools) (Candidate C) | DOC registry; runtime routing is custom |

**Tests every Variant needs (to keep discovery separate from authorization):**

1. **Unauthorized domain is discoverable but not callable.**
   - Remove the user's Foundry User role on the knowledge project, but leave the domain listed in the registry, Tool Search, or skill.
   - Assert that discovery still returns it, `tools/call` fails with 401/403 or a documented equivalent, and backend state is unchanged.
2. **Add a new domain Toolbox** using only the Variant's documented config step. Assert that the router code hash is unchanged and that the new domain routes correctly.
3. **Ambiguous query:** record the top-10 Tool Search results or registry hits and the defined behavior.
4. **Namespace collision:** give two domains the same tool name and record the observed names. Use `___` for nested and `_` for gateway; the docs say `.` [DOC D2].

**Open questions to promote into the spec:**

- P08c: does the parent's Tool Search index nested child tools?
- Do a child's or gateway's new tools appear in the parent without a parent version bump?
- Can API Center register a Toolbox `/mcp` endpoint, and does the Foundry private catalog let you add it to a Toolbox?
- Does `call_tool` accept a name that wasn't returned by `tool_search`?
- What tool-name length and character limits apply after flattening, across model providers?

**Risks:**

- Skills, the private tool catalog, API Center MCP endpoints, and Agent 365 sync are all **preview**.
- Nesting is undocumented.
- Don't describe any Variant as "native cross-Toolbox routing". That doesn't exist in any source checked.
