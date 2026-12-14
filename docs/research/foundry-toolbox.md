# What does Foundry Toolbox support today?

Research for issue #2 (part of #1). All sources retrieved **2026-12-13**.

Each claim is tagged with how we know it:

- **[DOC]**: documented fact on learn.microsoft.com.
- **[SPEC]**: official REST spec, SDK source, SDK changelog, or Microsoft-owned sample repo on GitHub.
- **[CLI]**: observed from installed CLI help or `az provider show` / `az role definition list` (read-only).
- **[UNKNOWN]**: not documented in any source we checked. These are open questions, not answers.

Nothing here was observed against a live Toolbox. No Azure resources were created or changed.

## Sources

| ID | Source | Last updated (per page metadata) |
| --- | --- | --- |
| S1 | [Create and manage a toolbox](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/toolbox) | 2026-12-09 |
| S2 | [Toolbox authentication](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/tool-authentication) | 2026-12-12 |
| S3 | [Enable tool search in a toolbox](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/tool-search) | 2026-11-24 |
| S4 | [Network isolation for a toolbox](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/toolbox-network-isolation) | 2026-11-24 |
| S5 | [What is Toolbox in Foundry?](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/toolbox-overview) | 2026-12-09 |
| S6 | [Use a toolbox with a hosted agent](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/use-toolbox-hosted-agent) | 2026-12-11 |
| S7 | [Set up MCP server authentication](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/mcp-authentication) | n/a |
| S8 | [MCP tool (Model Context Protocol)](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/model-context-protocol) | n/a |
| S9 | [Configure user delegation for tools](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/configure-user-delegation) | n/a |
| S10 | [User delegation concepts](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/user-delegation) | n/a |
| S11 | [Agent Service quotas, limits, and regions](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/limits-quotas-regions) | n/a |
| S12 | [Recover or purge deleted Foundry resources](https://learn.microsoft.com/en-us/azure/ai-services/recover-purge-resources) | 2026-11-24 |
| S13 | [A2A tool](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/agent-to-agent) | n/a |
| S14 | [RBAC for Foundry](https://learn.microsoft.com/en-us/azure/foundry/concepts/rbac-foundry) and [built-in roles: AI + ML](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/ai-machine-learning) | n/a |
| R1 | [Toolbox REST routes, `routes.tsp`](https://github.com/Azure/azure-rest-api-specs/blob/main/specification/ai-foundry/data-plane/Foundry/src/toolboxes/routes.tsp) (last commit 2026-09-16) | |
| R2 | [Toolbox models, `models.tsp`](https://github.com/Azure/azure-rest-api-specs/blob/main/specification/ai-foundry/data-plane/Foundry/src/toolboxes/models.tsp) | |
| R3 | [Foundry data-plane `service.tsp`](https://github.com/Azure/azure-rest-api-specs/blob/main/specification/ai-foundry/data-plane/Foundry/src/common/service.tsp) | |
| R4 | [`azure-ai-projects` CHANGELOG](https://github.com/Azure/azure-sdk-for-python/blob/main/sdk/ai/azure-ai-projects/CHANGELOG.md) (latest 2.12.0, 2026-12-11) | |
| R5 | [Bicep types: Microsoft.CognitiveServices 2026-11-15-preview](https://github.com/Azure/bicep-types-az/blob/main/generated/cognitiveservices/microsoft.cognitiveservices/2026-11-15-preview/types.md) | |
| R6 | [foundry-samples `04-foundry-toolbox/azure.yaml`](https://github.com/microsoft-foundry/foundry-samples/blob/main/samples/python/hosted-agents/agent-framework/responses/04-foundry-toolbox/azure.yaml) | |
| C1 | `az provider show -n Microsoft.CognitiveServices` (azure-cli 2.90.0) | |
| C2 | `azd ai toolbox --help` / `create --help` / `show --help` (azd 1.40.1, extension `azure.ai.toolboxes` 1.1.1) | |
| C3 | `az role definition list --name "<role>"` | |
| C4 | `az cognitiveservices account purge --help` / `list-deleted --help` | |

## 1. Endpoint formats, versions, and promotion

**Two MCP endpoint shapes [DOC S1, S6]:**

| S1 calls it | Path | Behavior |
| --- | --- | --- |
| Toolbox **developer** endpoint (version-specific) | `{project_endpoint}/toolboxes/{toolbox_name}/versions/{version}/mcp?api-version=v1` | Serves one immutable version. The docs say to use it to "test or validate a specific version before promoting it to default." |
| Toolbox **consumer** endpoint (default) | `{project_endpoint}/toolboxes/{toolbox_name}/mcp?api-version=v1` | "Always serves the `default_version`." This is the endpoint to connect agents to. |

`{project_endpoint}` is `https://<account>.services.ai.azure.com/api/projects/<project>` [DOC S1].

> ⚠️ **Terminology conflict with the brief.** `docs/brief.md` uses the phrase "version-specific MCP consumer endpoint". In S1, *consumer* means the **unversioned** default endpoint, and the version-specific one is the *developer* endpoint. The P08d Variant should name both explicitly ("pinned/versioned" vs "default/consumer") so results are unambiguous.

**Versioning model [DOC S1]:**

- Versions are immutable snapshots. Every create call makes a new `ToolboxVersionObject`. The parent `ToolboxObject` has a `default_version` pointer.
- The first version becomes the default automatically. **Later versions are not auto-promoted.**
- Promote with `PATCH {project_endpoint}/toolboxes/{name}?api-version=v1` and body `{"default_version": "<v>"}`, or with `azd ai toolbox publish <name> <version>`. `default_version` can't be empty.
- You can't delete the default version while other versions exist. Deleting the last version with `--force` deletes the toolbox [DOC S1 azd tab].
- azd mutating verbs (`connection add/remove`, `skill add/remove`) create a new version branched from the **latest** version, not the default, and don't promote it [DOC S1; CLI C2].
- `azd ai toolbox show` returns an `endpoint` that "identifies the selected version". For default-following agents, you have to build the unversioned consumer URL yourself [DOC S1, S6].

**Spec and SDK discrepancies to test (not docs):**

- [SPEC R1] The REST spec defines no `/toolboxes/{name}/mcp` or `/versions/{v}/mcp` route. It defines `POST /toolboxes/{name}:invoke_mcp` (`invokeLatestToolboxMcp`), summarized as "Invoke the **latest** toolbox version through MCP". The Python SDK added `invoke_latest_toolbox_mcp()` in 2.7.0 [SPEC R4]. **[UNKNOWN]** Whether `:invoke_mcp` serves *latest* or *default*, and how it relates to the documented `/mcp` paths.
- [SPEC R2] `ToolboxObject.default_version` is documented as "Defaults to the latest version. Can be changed via updateToolbox." S1 says new versions are *not* auto-promoted. These most likely agree if "defaults" means "at creation", but P08d should check it.

## 2. Approval metadata (`require_approval`)

- Set per MCP tool at version creation: `"require_approval": "always" | "never"` (.NET: `McpToolCallApprovalPolicy`) [DOC S1].
- `tools/list` returns `_meta.tool_configuration.require_approval` on each MCP tool entry [DOC S1, S6].
- **Enforcement:** "The MCP endpoint doesn't block `tools/call`. Enforcement is entirely the agent runtime's responsibility." [DOC S1]. S6 says the same thing: "The toolbox MCP endpoint doesn't block `tools/call` when `require_approval` is `always`... A system-prompt instruction alone doesn't enforce approval." S6 also recommends `never` unless the runtime can pause, collect a decision, and resume or reject that exact call.
- **[UNKNOWN]** When Toolbox A wraps Toolbox B as an MCP tool, whether A copies B's per-tool `_meta.tool_configuration` through to its own `tools/list`, or replaces it with A's own `require_approval` for the wrapping MCP entry. Nothing documents metadata propagation across a Nested Toolbox.

## 3. Authentication

### 3a. Client-to-Toolbox (caller to MCP endpoint)

- Token scope: `https://ai.azure.com/.default` [DOC S1, S6]. The data-plane spec declares the same OAuth2 scope [SPEC R3]. A `401` on MCP calls is documented as "Expired token or wrong scope" [DOC S1 Troubleshoot].
- **RBAC [DOC S1 Prerequisites]:** grant **Foundry User** on the project to (a) the developer, (b) the agent identity if a prompt agent is used, and (c) end users, but only for OAuth or `UserEntraToken` flows. Roles were renamed from "Azure AI User" etc. The docs say role IDs are unchanged.
  - Foundry User role ID `53ca6127-db72-4b80-b1b0-d745d6d5456d`, data actions `Microsoft.CognitiveServices/*` [CLI C3; DOC S14].
  - Foundry Agent Consumer role ID `eed3b665-ab3a-47b6-8f48-c9382fb1dad6`, data action `.../AIServices/endpoints/interact/action` only [CLI C3; DOC S14]. Docs require it for consumers of an agent that uses OAuth passthrough [DOC S2, S7].
  - **[UNKNOWN]** Whether Foundry Agent Consumer alone is enough to call a Toolbox MCP endpoint directly. The Toolbox docs only name Foundry User.
- Cross-project or cross-resource callers [DOC S1]: "If an agent in another project or Foundry resource calls this toolbox through a `UserEntraToken` connection, the calling user's identity reaches the toolbox. Assign each end user the role on the project that hosts the toolbox... Without it, the agent's response fails with `tool_user_error`."
- Direct (non-agent) clients can't use agent blueprint sign-in or `AgentOnBehalfOfUser`. For downstream user delegation they can use only per-tool `OAuth2` sign-in, and the client has to handle the interactive authorization request [DOC S2, S10].
- The Toolbox doesn't forward `x-client-*` headers to downstream services [DOC S6]. However, SDK 2.11.0 added `MCPToolboxTool.request_header_bindings` (`source: client_headers`, `required`) "for forwarding client-supplied headers to an MCP server" [SPEC R2, R4]. **[UNKNOWN]** This isn't in the learn.microsoft.com docs we checked, and its preview status and runtime behavior aren't documented.
- Hosted-agent per-user context relies on the hosting integration forwarding `x-agent-foundry-call-id` (`FoundryToolbox`, `AddFoundryToolboxes`, `AzureAIProjectToolbox`) [DOC S2].
- Tenancy: "The user's Microsoft Entra tenant must match the tenant of your Foundry project; cross-tenant token exchange isn't supported" (OAuth passthrough) [DOC S2, S7].

### 3b. Toolbox-to-downstream (MCP connection auth types)

Auth is set on the **project connection**, not in agent code [DOC S2]. CLI values are from `azd ai connection create --auth-type` [DOC S1, S2, S8].

| `--auth-type` | Whose identity reaches the tool | Notes |
| --- | --- | --- |
| `none` | Anonymous | |
| `custom-keys` | Stored header(s) | Anyone with project access can read the key. The credential cache is about 120 s [DOC S7]. |
| `api-key` | Stored key | Listed in the S1 command shape only. |
| `project-managed-identity` | Project system-assigned MI | `--audience` is optional. Grant the MI a role on the target [DOC S2, S8]. |
| `agentic-identity` | The agent's own identity | `--audience` is required. "The system intentionally rejects a user token" [DOC S2]. |
| `oauth2` | User who completed OAuth | Managed connector (`--connector-name`, fixed catalog list) or bring-your-own app. Consent error `-32006` (`CONSENT_REQUIRED`). Managed Entra OAuth refuses to send Microsoft-audience tokens to custom servers ("Cannot pass Microsoft token to untrusted MCP endpoint") [DOC S7, S8]. |
| `user-entra-token` | Signed-in Entra user (audience-specific token) | **Only for listed supported endpoints**, not arbitrary custom MCP URLs [DOC S1, S7]. |
| `AgentOnBehalfOfUser` (**preview**) | Agent identity on behalf of user | Connection API only (no azd flag). Requires the `AgentBlueprint` endpoint scheme. This is the documented path for Entra OBO to a custom MCP server [DOC S1, S2, S9]. |

- OpenAPI tools don't support `oauth2`, even inside a toolbox [DOC S1, S2].
- [SPEC R5] In the ARM/Bicep type definitions (`2026-11-15-preview`), `accounts/projects/connections` has categories `RemoteTool` and `RemoteA2A`. The `authType` discriminator lists `AAD`, `AccessKey`, `AccountKey`, `ApiKey`, `CustomKeys`, `ManagedIdentity`, `None`, `OAuth2`, `PAT`, `SAS`, `ServicePrincipal`, and `UsernamePassword`. It does **not** list `UserEntraToken`, `ProjectManagedIdentity`, `AgenticIdentity`, or `AgentOnBehalfOfUser`. **[UNKNOWN]** Whether ARM accepts those values anyway. The sample in R6 creates them through azd `azure.ai.connection` services (`authType: UserEntraToken`, `ProjectManagedIdentity`) [SPEC R6].

## 4. Tool Search

All of this section is [DOC S3] unless noted.

- Turn it on with `{"type": "toolbox_search"}` in the version's tools. SDK: `ToolSearchToolboxTool`, which became stable in Python 2.4.0 and replaced `toolbox_search_preview` [SPEC R4]. The entry itself doesn't appear in `tools/list` and doesn't use the unnamed-tool slot.
- With it on, `tools/list` hides **all** toolbox tools and exposes only `tool_search`, `call_tool`, and pinned tools.
- `tool_search(query, limit)`: `limit` defaults to 5, **max 10**. It can be called multiple times per turn. Returned tools stay callable for the rest of the turn.
- Ranking is **BM25** over tool name, description, and parameter information. That's lexical matching, not semantic or vector search.
- Pinning: `tool_configs: {"<tool_name>": {"pin": true}}` or `"*"` for every tool in an entry. `additional_search_text` affects ranking only and is never shown to the model. The spec caps it at 1000 chars, an exact name beats `*`, and unknown names are silently ignored [SPEC R2].
- **Auto-pinning is documented:** "Foundry automatically tracks which tools each user calls most frequently and surfaces them directly in `tools/list`... After a short warmup period... per-user." **[UNKNOWN]** The warmup length, the hot-set size, and any way to turn it off. This makes `tools/list` nondeterministic per user over time, which matters for P03 and P08c assertions.
- Recommended above about 10–15 tools. Tool Search isn't available as a direct (non-toolbox) agent tool [DOC S1, S5]. Network isolation is "N/A" [DOC S4].
- **[UNKNOWN]** How Tool Search behaves for a child Toolbox's tools when the child is wrapped as one MCP entry in a parent, for example whether the parent indexes the child's `tool_search` and `call_tool` meta-tools or the child's real tools.

## 5. Regions, API versions, SDK/CLI/REST surface

- **Regions [DOC S11]:** Toolbox prerequisites point at the Agent Service "supported regions" table. That table lists 30 public regions with Agents = Yes: Australia East, Brazil South, Canada Central, Canada East, Central US, East US, East US 2, France Central, Germany West Central, Italy North, Japan East, Japan West, Korea Central, North Central US, Norway East, Poland Central, South Africa North, South Central US, Southeast Asia, South India, Spain Central, Sweden Central, Switzerland North, Switzerland West, UAE North, UK South, West Central US, West Europe, West US, and West US 3. All 30 show MCP = yes and A2A = yes in the tool-by-region table. **[UNKNOWN]** No Toolbox-specific region list exists. S1 says "a region that supports the toolbox endpoint might not support all built-in tool types", which suggests Toolbox availability could differ from Agents availability, but no list is published.
- Hosted-agent concurrent sessions default to 5,000 in East US 2, 2,000 in several regions including Sweden Central, West US 3, and Canada Central, and 1,000 elsewhere [DOC S11]. Max 120 connections per project [DOC S11].
- **Data-plane API version:** `api-version=v1` [DOC S1]. The spec's `Versions` enum has `v1` plus a "virtual-public-preview" compatibility version [SPEC R3].
- **SDKs:** Python `azure-ai-projects`. Toolboxes moved from `.beta.toolboxes` to stable `.toolboxes` in 2.3.0 (2026-07-01), and the latest is 2.12.0 [SPEC R4]. .NET uses a **preview** package set (`Azure.AI.Projects` 2.1.0-beta.4) [DOC S1]. JavaScript is `@azure/ai-projects` [DOC S1].
- **CLI:** azd extension. The docs say `azd ext install microsoft.foundry` and azd ≥1.27.1 [DOC S1]. This machine has `azure.ai.toolboxes` 1.1.1 with `create`, `show`, `list`, `delete`, `publish`, `versions`, `connection`, `skill`, and `add` [CLI C2]. `azd ai toolbox create` "may assign project-scoped Foundry User" unless `AZD_AGENT_SKIP_ROLE_ASSIGNMENTS=true` [CLI C2]. S1 has a contradiction: the azd tab under "Create a new version" says "This operation isn't supported with the Azure Developer CLI", but the feature table marks version create as ✔️ for azd, and the azd verbs create versions.
- Toolbox management is also exposed through **Foundry MCP Server (preview)**: `toolbox_get`, `toolbox_version_create`, `toolbox_update`, and others [DOC S1].
- MCP protocol notes [DOC S1, S8]: tool names are `{server_label}.{tool_name}`. `prompts/list` returns `-32601`. Unsupported protocol versions return `-32022`. Non-streaming `tools/call` returns `500`, so use streaming. The MCP-tool timeout is 100 s for non-streaming calls. MCP **tasks** for long-running work are **preview**. The docs show `protocolVersion: 2025-03-26` in examples.
- **Preview status summary:** The Toolbox pages and Tool Search aren't marked preview, and the Python SDK is stable. Marked preview: .NET packages, Skills (S5 says preview, though SDK 2.12.0 says Skills are GA [SPEC R4]), Work IQ, `AgentOnBehalfOfUser`, MCP tasks, and Foundry MCP Server.

## 6. Bicep/ARM vs SDK/REST: can `azd up` provision Toolboxes?

- **[CLI C1]** `Microsoft.CognitiveServices` resource types on this subscription include `accounts`, `accounts/projects`, `accounts/projects/connections`, `accounts/projects/capabilityhosts`, `accounts/projects/applications`, and others, with API versions up to `2026-11-15-preview` / `2026-11-01`. **No type contains "toolbox".**
- **[SPEC R5]** The Bicep type definitions for `2026-11-15-preview` have no toolbox resource. The only "toolbox" string is the `toolbox_search_preview` tool-type enum.
- **[SPEC R1]** Toolboxes exist only in the **data-plane** spec (`specification/ai-foundry/data-plane/...`), under the project endpoint.
- **Conclusion: Toolboxes and their versions can't be declared in Bicep/ARM.** They're created through REST, the SDKs, the azd extension, the Foundry Toolkit, the portal, or Foundry MCP Server.
- **The azd path exists without hooks:** S1 says "For repeatable deployment, declare the definition inline in an `azure.ai.toolbox` service in `azure.yaml` and run `azd deploy <service>`" [DOC S1]. The Microsoft sample R6 uses `host: azure.ai.project`, `host: azure.ai.connection`, and `host: azure.ai.toolbox` services [SPEC R6]. So `azd up` (provision + deploy) can create a Toolbox as a **deploy-time service**, not a Bicep resource. **[UNKNOWN]** Whether an `azure.ai.toolbox` service can promote a version other than the first, set `require_approval` and `tool_configs`, or reference a connection in another project.

## 7. Foundry account soft-delete and purge

All of this section is [DOC S12] unless noted.

- A deleted Foundry (Cognitive Services) resource is soft-deleted. It can be recovered for **48 hours**, and the name can't be reused for 48 hours unless you purge it.
- Recover with a `PUT` on the account with `"properties": {"restore": true}`. The resource group must exist.
- Purge: `DELETE .../locations/{location}/resourceGroups/{rg}/deletedAccounts/{name}`. It needs `Microsoft.CognitiveServices/locations/resourceGroups/deletedAccounts/delete` permission, for example Cognitive Services Contributor, or Contributor **at subscription scope**. Purge is irreversible. Charges for provisioned deployments continue until purge.
- CLI equivalents exist: `az cognitiveservices account list-deleted` and `az cognitiveservices account purge -l -g -n` [CLI C4]. Resource types `deletedAccounts` and `locations/resourceGroups/deletedAccounts` are present [CLI C1].
- **[UNKNOWN]** Whether projects, connections, Toolboxes, or Toolbox versions come back when an account is restored. There's also no project-level soft-delete in these sources.

## 8. A Toolbox registering another Toolbox's MCP endpoint (Nested Toolbox)

**Documented (indirect):**

- Toolbox endpoints are MCP-compatible. "Any runtime that can consume an MCP server can also consume a Toolbox", and agents point at them with the standard `mcp` tool config (`server_url`, `server_label`) [DOC S8].
- Both Toolbox endpoint patterns are on the **`UserEntraToken` supported MCP endpoints** list: `https://*.services.ai.azure.com/api/projects/*/toolboxes/*/mcp` and `.../toolboxes/*/versions/*/mcp` [DOC S7]. This is the strongest documented signal that a Foundry-side MCP connection (and so a Toolbox MCP tool) may target another Toolbox with delegated user identity.
- S1 describes an agent in **another project or Foundry resource** calling a toolbox through a `UserEntraToken` connection. The calling user's identity reaches the toolbox and needs Foundry User there, otherwise the call fails with `tool_user_error` or `403` [DOC S1].
- For the analogous Foundry-to-Foundry **A2A** target, the documented audience is `https://ai.azure.com`. App-only calls use `agentic-identity` with that audience [DOC S13].

**Not documented ([UNKNOWN]):**

- That a *Toolbox* (as opposed to an agent) may contain an MCP tool whose `server_url` is another Toolbox. Nothing explicitly supports or forbids it.
- The `--audience` value for a `user-entra-token`, `project-managed-identity`, or `agentic-identity` connection whose target is a Toolbox MCP endpoint. It's absent from the S9 scopes table. `https://ai.azure.com` is plausible by analogy with S1 and S13 but **isn't documented for Toolbox targets**.
- Whether the "Cannot pass Microsoft token to untrusted MCP endpoint" guard treats Toolbox endpoints as trusted for `project-managed-identity` or `agentic-identity`.
- Tool-name shape through two hops (for example `{labelA}.{labelB}.{tool}`), and whether dotted names survive MCP name rules.
- Whether caller context (`x-agent-foundry-call-id`) propagates A to B for per-user resolution, and whether OAuth consent (`-32006`) from B surfaces through A.
- Guardrail (RAI policy) application at each hop, and telemetry correlation across hops.

## Implications for the map

**Open questions to settle empirically:**

1. Does a Toolbox accept an MCP tool whose `server_url` is another Toolbox's `/mcp` endpoint, and with which connection auth types? Try `user-entra-token` first because it's documented for Toolbox targets, then `project-managed-identity` and `agentic-identity` as app-only controls.
2. What audience does the Toolbox endpoint accept? Test `https://ai.azure.com` and record the exact error for each failure. Don't hard-code it as fact.
3. Does `_meta.tool_configuration.require_approval` from B survive in A's `tools/list`? Enforcement is client-side either way (§2).
4. What do `:invoke_mcp` ("latest") vs `/mcp` ("default") actually serve after publishing v2 without promoting it?
5. Does `request_header_bindings` change the "no `x-client-*` forwarding" behavior, and is it usable for the P08f Variant?
6. Can Foundry Agent Consumer (instead of Foundry User) call a Toolbox endpoint directly?

**Risks for the P08a Nested Toolbox spike:**

- **No documentation says Toolbox-in-Toolbox works.** UNSUPPORTED is a realistic Outcome. Record the First failing layer (connection registration, auth, `tools/list`, or `tools/call`).
- Auth-mode mismatch: `UserEntraToken` needs a user-bearing incoming token. Direct protocol clients and app-only identities may not provide one, which could make P08a pass for agent-mediated calls and fail for direct MCP clients.
- RBAC: every end user needs Foundry User on project B, as well as A. Role propagation can take minutes, so retest with `tools/call`, not only `tools/list` [DOC S1].
- Auto-pinning and BM25 make Tool Search results usage-dependent and lexical, so assertions should allow for per-user drift (P08c).
- Versioning: wording in the brief conflicts with the docs (§1). Some azd verbs branch from *latest*, not *default*.
- Provisioning: Toolboxes aren't ARM resources. Use azd `azure.ai.toolbox` services or SDK scripts, and plan teardown outside `azd down` resource-group deletion semantics if Toolboxes outlive the account. Account deletion triggers a 48 h soft-delete that blocks name reuse unless purged, so use unique names per run.

**Recommended region candidates** (Agents, MCP, A2A, and private VNet all "Yes" per S11; Toolbox-specific availability is **unverified**):

- **East US 2**: every tool column = yes, and the highest hosted-agent session default (5,000).
- **Sweden Central**: every tool column = yes, and a 2,000 session default.
- **Canada Central** (every tool column = yes) or **West US 3** (Computer Use = no) as fallbacks. Both have a 2,000 session default.
- Confirm with a live `create_version` call in preflight. Also cross-check against standalone AI Gateway region availability (a separate research item) before fixing the region.
