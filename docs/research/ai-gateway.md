# Research: what the standalone AI Gateway supports for MCP

Resolves issue #3. Scope is the standalone **AI Gateway** (`Microsoft.ApiManagement/aigateways`) only. API Management service docs and policy XML are not used as evidence.

All sources were retrieved on **2026-12-13**.

## Evidence labels

| Label | Meaning |
| --- | --- |
| **[DOC]** | Documented on learn.microsoft.com AI Gateway pages. |
| **[SPEC]** | ARM contract: Azure/azure-rest-api-specs TypeSpec/examples or Azure/bicep-types-az generated types. |
| **[CLI]** | Observed in the installed `az aigateway` extension help (and, where noted, its installed source). |
| **[ARM]** | Observed with `az provider show -n Microsoft.ApiManagement` or `az role definition list` (read-only). |
| **[SAMPLE]** | Microsoft sample linked from the AI Gateway Learn TOC as the "Azure Resource Manager" reference. Useful, but it's sample code, not a product contract. |
| **[UNKNOWN]** | Not documented in any source listed here. |

## Sources

| ID | Source |
| --- | --- |
| L-overview | https://learn.microsoft.com/en-us/azure/ai-gateway/overview |
| L-concepts | https://learn.microsoft.com/en-us/azure/ai-gateway/concepts |
| L-quickstart | https://learn.microsoft.com/en-us/azure/ai-gateway/quickstart-create-ai-gateway |
| L-cli | https://learn.microsoft.com/en-us/azure/ai-gateway/get-started-cli |
| L-resource | https://learn.microsoft.com/en-us/azure/ai-gateway/ai-gateway-resource |
| L-compare | https://learn.microsoft.com/en-us/azure/ai-gateway/compare-api-management-service |
| L-regions | https://learn.microsoft.com/en-us/azure/ai-gateway/region-availability |
| L-threat | https://learn.microsoft.com/en-us/azure/ai-gateway/policy-tool-threat |
| L-a365 | https://learn.microsoft.com/en-us/azure/ai-gateway/agent-365 |
| L-migrate | https://learn.microsoft.com/en-us/azure/ai-gateway/migrate-api-management |
| L-rest | https://learn.microsoft.com/en-us/rest/api/aigateway/ (landing page only; no operation pages were listed in the TOC) |
| L-toc | https://learn.microsoft.com/en-us/azure/ai-gateway/toc.json |
| S-tsp | https://github.com/Azure/azure-rest-api-specs/tree/main/specification/apimanagement/resource-manager/Microsoft.ApiManagement/AIGateway (`AIGatewayToolServer.tsp`, `AIGateway.tsp`, `examples/2026-11-01/*`; latest folder commit 2026-11-16) |
| S-bicep | https://github.com/Azure/bicep-types-az/blob/main/generated/apimanagement_0/microsoft.apimanagement/2026-11-01/types.md (latest file commit 2026-12-03), plus `.../2026-09-01-preview/types.md` |
| C-help | `az aigateway -h` and subgroup/command `-h`, plus `az aigateway <cmd> --<arg> "??"` for argument schemas. Installed extension is **1.0.0b36** (`az aigateway version`), not b22 as the issue says. Default API version is `2026-11-01`. |
| A-provider | `az provider show -n Microsoft.ApiManagement` (registration state `Registered`) |
| A-roles | `az role definition list` filtered to AI Gateway role names |
| X-sample | https://github.com/Azure-Samples/simple-foundry-hosted-agent-python-aigateway/tree/main/infra/ai-gateway |
| F-toolbox | https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/toolbox (Toolbox side only, for audience) |

**Not retrievable:** the in-product docs at `https://ai.gateway.azure.com/docs`, which several Learn pages link to for MCP, access, policy, and observability details. That page is a sign-in single-page app, and fetching it returned an empty HTML shell. Wherever Learn defers to it, the detail is marked **[UNKNOWN]**.

---

## 1. Resource schema and the Bicep / CLI / portal split

### 1.1 Resource types at `2026-11-01`

**[SPEC: S-bicep]** These types exist. "Writable" is the Bicep writable scope.

| Type | Writable in Bicep | Notes |
| --- | --- | --- |
| `Microsoft.ApiManagement/aigateways` | Yes (ResourceGroup) | Name pattern `^[a-z0-9][a-z0-9-]{1,22}[a-z0-9]$`. Properties: `identity`, `sku`, `tags`, `properties.publicNetworkAccess`, `properties.backend.subnet.id`. Read-only: `frontend.defaultHostname`, `privateEndpointConnections`, `provisioningState`. |
| `.../aigateways/apiKeys` | Yes | `listSecrets`, `regeneratePrimaryKey`, and `regenerateSecondaryKey` are functions. |
| `.../aigateways/privateEndpointConnections` | Yes | |
| `.../aigateways/privateLinkResources` | No (read-only) | |
| `.../aigateways/workspaces` | **No** (read-only, `existing` only) | Name must be `default`. Carries `properties.policies` (gateway-wide policies), but Bicep cannot write it. |
| `.../workspaces/aliases`, `.../modelProviders`, `.../modelProviders/models` | Yes | Model side; out of MCP scope. |
| `.../workspaces/telemetryExporters` | Yes | |
| `.../workspaces/toolServers` | **Yes** | This is the MCP server registration. See §1.2. |

Other observations:

- **[SPEC: S-bicep]** `2026-09-01-preview` defines only the top-level `aigateways` type: identity, sku, and `backend.subnet`. It has no `toolServers` or other child types. MCP configuration in Bicep therefore requires `2026-11-01`.
- **[ARM: A-provider]** The `aigateways` resource type lists API versions `2026-11-01`, `2026-09-01-preview`, `2026-05-01`, and `2025-09-01-preview`, with capabilities `SystemAssignedResourceIdentity, SupportsTags, SupportsLocation`. Child types such as `aigateways/workspaces/toolServers` aren't listed as separate provider resource types.
- **[ARM: A-provider]** `2026-05-01` is registered, but no Bicep types or specs were found for it. **[UNKNOWN]** What it contains.
- **[SAMPLE: X-sample]** The README says `aigateways` "is a hidden resource type in the Azure Portal until the portal extension rollout completes."

### 1.2 `toolServers` schema at `2026-11-01` (MCP server registration)

**[SPEC: S-tsp `AIGatewayToolServer.tsp`, S-bicep]**

- **Top-level properties**
  - `toolServerType` (required): `mcp`, `openApi`, or `connector`. The union is extensible.
  - `displayName`, `description`.
  - `accessState`: `active` or `blocked`.
  - `versions[]`: "Runtime API versions exposed". The example response returns `["v1"]`.
  - `allowList[]` and `blockList[]`: tool names or patterns.
  - `endpoints[]`, `policies[]` (type `AiGatewayPolicy`), `path` ("Runtime path for the tool server"), and `subscriptionRequired` (bool).
  - Read-only `gatewayEndpoints[]` (`url`, `baseUrl`, `api`) and `provisioningState`.
- **Each `endpoints[]` entry**
  - `id` (optional; generated when omitted), `namespace` ("prefix tool names"), and `kind`: `mcp` or `openApi`.
  - `mcp.endpoint.url` (required for `mcp`) and `mcp.transport`. The only defined value is `streamableHttp`.
  - `openApi.specSource`: `{type: inline|url, contentBase64 | url}`.
  - `tools[]`: upstream names or globs.
  - `mode`: `failClosed` or `failOpen`. The default is `failOpen`.
  - `authentication`: see §4.
- **Example runtime URL shape** from `AiGatewayToolServerGet.json`: `https://<host>/default/toolServers/<name>/mcp`. The example uses a placeholder host. **[DOC: L-resource]** Don't construct the host; read `properties.frontend.defaultHostname`.

**[SPEC vs CLI differences]**

- **Endpoint kinds:** The CLI allows `--kind http|mcp|openApi`, but the spec defines only `mcp` and `openApi`. `http` is undocumented in the ARM contract.
- **Transport:** The CLI allows `--transport sse|streamableHttp`, but the spec defines only `streamableHttp`. **[UNKNOWN]** Whether `sse` is accepted at `2026-11-01`.
- **Tool server type:** The CLI `--type` allows only `mcp`. The spec also has `openApi` and `connector`. **[UNKNOWN]** How `connector` is configured; the schema has no connector-specific properties.
- **Create-only gaps in the CLI:** `mcp create` doesn't expose `path`, `subscriptionRequired`, or `accessState`. `mcp update` exposes `--access-state`. In Bicep, all of these are settable on PUT.

### 1.3 Deployability matrix for the MCP surface

| Capability | Bicep (`2026-11-01`) | CLI (`az aigateway`) | Portal / manual | Evidence |
| --- | --- | --- | --- | --- |
| Create gateway, identity, SKU, tags, public network access, outbound subnet | Yes | `create`, `update`, `identity`, `network` | Yes (AI Gateway portal) | S-bicep, C-help, L-quickstart |
| Publish an existing remote MCP server (`toolServers` with `kind: mcp`) | **Yes** | `mcp create --url ...`, `mcp source add` | Not described on Learn | S-bicep, C-help, X-sample (`toolServers` deployed from Bicep) |
| Gateway federation: several sources behind one MCP endpoint (multiple `endpoints[]` with namespaces) | **Yes** | `mcp create --endpoints`, `mcp source add/remove` | Not described on Learn | L-concepts, S-tsp example (two MCP endpoints), C-help |
| OpenAPI-backed tools in the same server | Yes (`kind: openApi`) | `--open-api` | Not described on Learn | S-bicep, C-help |
| Tool allow/block lists, per-source `tools[]` | Yes | `--allow-list`, `--blocked`, `--tools` | Agent 365 admin center can block tools (§5.3) | S-bicep, C-help, L-a365 |
| Static-header or managed-identity backend auth | Yes | `--credentials` | Not described on Learn | S-bicep, C-help |
| OAuth2 `clientCredentials` backend auth | Yes (but `clientSecret` must be passed into the template) | Yes | Not described on Learn | S-bicep, C-help |
| OAuth2 `authorizationCode` backend auth | Configuration only | `mcp authorize` returns a login link | **Interactive consent in a browser is required** | S-bicep (`getOauth2LoginLinks`, read-only `loginLink`/`status`), C-help, L-migrate ("OAuth authorization for an MCP backend" is outside the RP) |
| Entra OBO token exchange (`tokenExchange.profile: entraOnBehalfOf`) | Yes (schema) | Yes | Not described on Learn | S-tsp, C-help. **[UNKNOWN]** End-to-end runtime behavior. |
| Tool-server inline policies (`requestRateLimit`, `ipFilter`, `toolThreatProtection`, ...) | Yes (`properties.policies`) | `mcp create/update --policies` (raw JSON) | Threat protection is described as a portal flow | S-bicep, C-help, L-threat |
| **Gateway-wide policies** (workspace `default`) | **No.** Workspace is read-only in Bicep. | `az aigateway policy set-*` (CLI PATCHes `/workspaces/default`) | Portal "Policies" | S-bicep, C-help + installed source `_rp.py` |
| Runtime API keys | Yes (`apiKeys`) | `api-key create`, `list-secrets` | Portal "Access > Keys" | S-bicep, C-help, L-quickstart |
| Caller RBAC on a tool server | Yes (`Microsoft.Authorization/roleAssignments` scoped to the `toolServer`) | Generic `az role assignment` | IAM | X-sample `tools-user-role.bicep`, A-roles |
| Telemetry exporter | Yes (`telemetryExporters`) | `telemetry-exporter create` | Not described on Learn | S-bicep, C-help |
| Agent 365 governance (inventory, block server or tool) | No | No | **Microsoft 365 admin center** plus tenant-admin consent | L-a365 |

---

## 2. `az aigateway` commands relevant to MCP

**[CLI: C-help, v1.0.0b36]**

- **Groups**
  - `api-key`, `identity`, `mcp` (with subgroup `mcp source`), `model`, `model-alias`, `model-provider`, `network` (with `private-endpoint-connection` and `private-link-resource`), `policy`, `telemetry-exporter`.
  - Top-level commands: `create`, `delete`, `list`, `show`, `update`, `version`, `wait`.
- **`az aigateway mcp`**: `create`, `update`, `show`, `list`, `delete`, `authorize`.
  - `mcp create` does a best-effort GET before PUT and refuses to replace an existing registration. Help says "APIM does not yet enforce atomic If-None-Match creation."
  - Single-source flags: `--url`, `--transport`, `--namespace` (defaults to `--name`), `--tools`, `--credentials`, `--required`, `--failure-mode`.
  - Multi-source flag: `--endpoints` (JSON or `@file`).
  - Filters: `--allow-list` and `--blocked` match **namespace-prefixed** names `<namespace>_<toolName>`. `--allow-list null` clears the list (all tools exposed). `"[]"` exposes **zero** tools.
  - `mcp update` is a PATCH.
    - `--endpoints` replaces the whole collection.
    - `--policies` merges by type/id unless you add `--replace-policies`.
    - `--access-state Active|Blocked`.
    - Help: "The current service rejects failureMode in partial updates, so --failure-mode is not supported."
  - `mcp source add` / `list` / `remove` changes one source using an ETag with `If-Match`.
  - `mcp authorize` starts the authorization-code flow for a persisted endpoint. It returns a login link, redirect URI, and expiry. The login link is treated as secret.
- **`az aigateway policy`**: `list`, `remove`, `set`, `set-cost-limit`, `set-ip-filter`, `set-rate-limit`, `set-token-limit`.
  - These are gateway-wide.
  - Help: "The service contract does not guarantee conditional-write support, so concurrent changes may still be overwritten."
- **Argument schemas** (`az aigateway mcp create --<arg> "??"`)
  - `--credentials.type`: `header`, `managedIdentity`, `none`, or `oauth2`.
  - `managed-identity`: `{client-id, resource}`.
  - `oauth2`: `{grant-type: authorizationCode|clientCredentials|tokenExchange, authorization-url, token-url, client-id, client-secret, scopes, token-exchange}`.
  - `--policies` is an untyped `List<Dict<String,Any>>`. The CLI doesn't validate MCP policy shapes.

**[CLI/SPEC mismatch]** The CLI offers `grant-type: tokenExchange`. The spec's `grantType` union is only `authorizationCode | clientCredentials` (extensible string), and token exchange is modeled as a separate `oauth2.tokenExchange` object with `profile: entraOnBehalfOf`. **[UNKNOWN]** Exactly what wire payload the service accepts. Use the spec shape in Bicep and verify it live.

---

## 3. Runtime access control (caller → gateway)

- **[DOC: L-concepts]** Runtime access and management access are separate. "Permission to configure a gateway doesn't automatically grant permission to call its models or tools."
- **[DOC: L-concepts]** Callers authenticate with "Microsoft Entra runtime access or a gateway runtime API key." Runtime API keys grant **gateway-wide** access.
- **[DOC: L-resource, L-cli]** Key callers send `Authorization: Bearer <key>`, not the `api-key` header.
- **[CLI: C-help]** Help on the root group and `api-key` says to use Entra ID, granting **AI Gateway Tools User at MCP-server scope** for least privilege. Keys "grant broad access to models and tools in the gateway's `default` workspace, not per-asset RBAC."
- **[ARM: A-roles]** Built-in roles. The descriptions still say "AI Gateway tier of Azure API Management… in preview".

| Role | Grants |
| --- | --- |
| AI Gateway Tools User | dataActions `Microsoft.ApiManagement/aigateways/tools/*` |
| AI Gateway Models User | dataActions `.../aigateways/models/*` |
| AI Gateway User | dataActions `.../aigateways/*` |
| AI Gateway Developer | Read-only control plane; no runtime access |
| AI Gateway Contributor | Manage tool servers, aliases, and providers; no runtime access |
| A365 Gateway Policy Operator | Read/write `aigateways/workspaces/toolServers` |

- **[SAMPLE: X-sample]** The Tools User role is assigned at `.../workspaces/default/toolServers/<name>` scope. A Foundry project connection to the gateway uses `ProjectManagedIdentity` with **audience `https://ai.gateway.azure.com`**.
  - **[UNKNOWN]** No Learn page states the Entra runtime token audience/scope for AI Gateway. Treat `https://ai.gateway.azure.com` as sample-sourced until confirmed.
- **[DOC: L-threat]** Tool threat protection requires a **delegated user** token "issued for AI Gateway". App-only callers aren't supported for that policy.
- **[SPEC]** `subscriptionRequired` (bool) exists on `toolServers`. **[UNKNOWN]** Its exact semantics relative to API keys and RBAC.
- **[UNKNOWN]** Whether a caller can use both Entra and an API key on the same tool server, or whether key access can be disabled per tool server.
- **[UNKNOWN]** The 401/403 response shape for an unauthenticated or unauthorized MCP caller. Only the blocked-server 403 is documented (§5.3).

## 4. Gateway → backend auth (including an Entra-protected MCP backend)

- **[DOC: L-concepts]**
  - "A managed identity or backend credential authorizes the gateway at the upstream service."
  - Backend auth is separate from caller access: "With a shared backend connection, authorized callers use the permissions of that connection."
- **[SPEC: S-bicep `AiGatewayToolServerAuthentication`]** Per-endpoint options:
  - `headers[]`: secret static headers.
  - `managedIdentity {clientId?, resource}`.
    - `resource` is the "Token audience".
    - Omit `clientId` to use the system-assigned identity.
    - Set `clientId` to the client ID of a user-assigned identity attached to the gateway.
  - `oauth2`:
    - Basic fields: `issuer`, `authorizationEndpoint`, `tokenEndpoint`, `clientId`, `clientSecret` (write-only), `scopes`, and `grantType` (`authorizationCode` or `clientCredentials`).
    - Extra endpoint parameters: `authorizationParameters`, `tokenParameters`.
    - Read-only status: `status`, `loginLink`, `statusUpdatedUtc`.
    - `tokenExchange {profile: entraOnBehalfOf, federatedClientApplication {applicationId, appCredential {type: userAssignedManagedIdentity, clientId}}, scopes}`.
- **Foundry Toolbox as the backend (P06, P08g)**
  - **[DOC: F-toolbox]** The Toolbox MCP endpoint is `https://<account>.services.ai.azure.com/api/projects/<proj>/toolboxes/<name>[/versions/<v>]/mcp?api-version=v1`, and callers use token scope `https://ai.azure.com/.default`.
  - The schema supports `managedIdentity.resource` set to an arbitrary audience, so an *application-identity* configuration is expressible: gateway MI → `resource: https://ai.azure.com`.
  - **[UNKNOWN]** No AI Gateway doc covers a Toolbox backend or shows a `resource` value for one.
  - **[UNKNOWN]** Whether the `?api-version=v1` query string is preserved when forwarding. Spec `url` is a plain URL. CLI 1.0.0b35 history says it hides "source URL user info, queries, and fragments from CLI output and request logs", which implies queries are stored, but forwarding isn't documented.
  - **[UNKNOWN]** What Foundry RBAC the gateway identity needs on the project to call a Toolbox. The Toolbox docs cover callers generally, not AI Gateway.
- **User delegation**
  - `tokenExchange.profile: entraOnBehalfOf` is the only documented delegated path. It's defined in the spec, and help mentions `entraOnBehalfOf`.
  - **[UNKNOWN]** Required app-registration setup, the incoming token audience it accepts, consent requirements, and whether `scopes` should be `https://ai.azure.com/.default` for a Toolbox backend. Learn pages don't describe it.

## 5. Policies and limits: exact semantics

### 5.1 Policy object (`AiGatewayPolicy`) **[SPEC: S-bicep]**

- **`type`**: `agentHooks`, `contentSafety`, `cors`, `costLimit`, `fallback`, `ipFilter`, `requestRateLimit`, `tokenLimit`, or `toolThreatProtection`.
- **Where policies attach:**
  - `toolServers.properties.policies`: Bicep-writable.
  - `models`, `aliases`: Bicep-writable.
  - `workspaces/default.properties.policies`: PATCH only; no Bicep.
- **Field semantics, as written in the spec descriptions:**
  - `count` (min 1): "Token or request count allowed during a tokenLimit or requestRateLimit period."
  - `period`:
    - Token limits support `minute`, `hour`, or `day`.
    - Request rate limits support `minute`, `hour`, `day`, "or whole-second ISO 8601 durations (e.g., PT37S)".
    - Cost limits support `hour`, `day`, `week`, `month`, or `year`.
  - `counterKey`: an array of `identity` or `ipAddress`. "Unique public dimensions used to partition a token, cost, or request counter."
  - `scope`: `resource` or `workspace`. "Workspace counter policies use workspace; other policies use resource."
  - `ipFilter`: `action` (`Allow` or `Deny`) plus `cidrRanges[]`.
  - `toolThreatProtection`: `preInvocation` and `postInvocation` booleans.
  - `costLimit`: `amount` (USD), a required `id`, and `overrides[]`. Overrides match on `claims[]` or `apiKeyResourceId`; "first match wins"; supported only for `counterKey [identity]`.
  - `agentHooks`: `hooks.preToolCall/postToolCall/preModelCall/postModelCall`, each with an endpoint, auth, and `mode`. The spec says it "requires agent-hook authoring to be enabled on the gateway." **[UNKNOWN]** How to enable it.
- **[CLI: C-help]** `set-token-limit` defaults `period: minute` and `counterKey: Identity` on create.

### 5.2 What applies to MCP traffic

- **[DOC: L-concepts]** Policies "apply shared controls to model and tool traffic, such as consumption limits and tool protection."
- **[DOC: L-compare]** Governance covers "access, consumption, estimated model spend, and tool protection."
- **[UNKNOWN]** Which policy `type` values the service accepts on a `toolServer`. The schema is shared across models and tools, and no doc lists the valid set per attachment point. `tokenLimit` and `costLimit` are model-oriented.
- **[UNKNOWN]** For `requestRateLimit` on MCP, which messages count (`initialize`, `tools/list`, `tools/call`, notifications), the over-limit response, and whether a `Retry-After` header is sent.
- **[UNKNOWN]** Counter window behavior (fixed or sliding) and the meaning of `ipAddress` behind proxies.
- **Conflicts on content safety for tool servers:**
  - **[DOC: L-resource]** Lists "Content safety policy isn't supported" as a migration limitation.
  - **[SAMPLE: X-sample]** Says its post-provision script adds `contentSafety` to a tool server.
  - Status: **unresolved**.

### 5.3 Documented tool-protection and blocking behavior

- **Tool threat protection** **[DOC: L-threat]**
  - **Scope**
    - One `toolThreatProtection` policy per MCP server.
    - It applies to all tools and callers on that server and can't be set at gateway or per-tool scope.
    - `initialize`, `tools/list`, and notifications are **not** evaluated.
  - **Evaluation and failure**
    - A denial, timeout, token-exchange failure, or malformed verdict all fail closed.
    - The MCP client receives HTTP **200** with `result.isError: true` and `_meta["com.microsoft.azure.ai.gateway/denial"] = {code, correlationId}`.
    - Error codes: `ToolEvaluationIdentityRequired`, `ToolEvaluationDenied`, `ToolEvaluationInvalidRequest`, `ToolEvaluationRequestTooLarge`, `ToolEvaluationUnavailable`.
    - A post-invocation denial withholds the result but **can't undo side effects**.
  - **Prerequisites**
    - Requires a delegated user token (OBO); Defender sets the mode (Disabled, Audit, Block).
  - **Doc inconsistency:** the page's ARM example PATCHes `.../Microsoft.ApiManagement/gateways/{serviceName}/workspaces/{workspaceName}/toolServers/...?api-version=2025-09-01-preview`, which is **not** the `aigateways` path. Use the `aigateways` `2026-11-01` `toolServers.properties.policies` shape from S-bicep instead.
- **Agent 365** **[DOC: L-a365]**
  - **Blocked tool:** HTTP 200 JSON-RPC `isError: true`, denial code `ToolNotAvailable`, with an `x-correlation-id` header.
  - **Blocked server:** HTTP **403**, `error.code: AccessBlockedByGateway`, with `x-correlation-id`.
  - **Prerequisite:** tool-level control needs a **static allow-list** on the MCP server.
  - **Not routing:** Agent 365 doesn't route agents through the gateway.
- **Allow-list semantics** **[CLI]**
  - Patterns match `<namespace>_<toolName>`.
  - `allowList: []` exposes zero tools.
- **[SPEC]** `accessState: blocked` exists. **[UNKNOWN]** Its runtime response; L-a365 documents only the Agent 365 block path.
- **[SPEC]** The endpoint `mode` `failOpen` (default) or `failClosed` decides what happens when a source is unavailable. **[UNKNOWN]** The exact effect on `tools/list` output, for example whether failOpen silently omits the source's tools.

## 6. Telemetry and correlation IDs

- **[DOC]** Correlation IDs are documented in two places:
  - the `x-correlation-id` response header (L-a365 examples)
  - `correlationId` inside `_meta["com.microsoft.azure.ai.gateway/denial"]` or the `error` body (L-threat, L-a365)
- **[DOC: L-concepts]** "Configure a telemetry destination before relying on collected data."
- **[SPEC: S-bicep `telemetryExporters`]**
  - **Exporter type** (immutable): `telemetryExporterType` `ApplicationInsights` or `OpenTelemetry`.
    - App Insights uses `applicationInsights.connectionString` (write-only) and `resourceId`.
    - OTel uses full-URL `logsEndpoint`, `metricsEndpoint`, and `tracesEndpoint`, plus `authentication` (`headers` or `managedIdentity {clientId, resource}`).
  - **Payload capture:** `payloadCapture` captures prompts and tool input/output, with "no built-in PII redaction".
  - **Claim attributes:** `telemetry.attributes[]` maps authenticated-token **claims** into logs, metrics, or traces. It's supported on native OTel exporters.
- **[SAMPLE: X-sample]** Native OTel to App Insights setup:
  - The OTel exporter authenticates with MI audience `https://monitor.azure.com`.
  - The gateway MI needs the *Monitoring Metrics Publisher* role on the App Insights–managed DCR.
  - That role assignment **can't be made from ARM/Bicep** because of a deny assignment on the managed resource group. The sample does it through a direct ARM PUT in a hook.
- **[UNKNOWN]**
  - Whether `x-correlation-id` is returned on **every** response or only on denials.
  - Whether it propagates to the backend MCP server (needed to correlate the gateway hop with the Toolbox hop).
  - Whether W3C `traceparent` is honored or forwarded.
  - Log table or schema names, and which MCP fields (method, tool name) appear in telemetry.

## 7. Soft-delete / purge

- **[CLI: C-help `az aigateway delete -h`]** "`Microsoft.ApiManagement/aigateways` resources are deleted permanently without APIM soft-delete records." Legacy `service` gateways retain soft-delete records.
- **[ARM: A-provider]** No `locations/deleted*` type is registered with `aigateways` API versions. `locations/deletedServices` (up to `2025-09-01-preview`) and `locations/deletedGateways` (older preview versions only) exist, but neither lists `aigateways` API versions.
- **[DOC]** No Learn AI Gateway page documents soft-delete, purge, or **name reuse after delete**. **[UNKNOWN]** Whether the name is immediately reusable; `checkNameAvailability` exists at `2026-11-01`.
- **[DOC: L-resource]** Role assignments don't move between resource IDs, and a new system-assigned identity gets a new principal ID. Teardown and redeploy therefore needs RBAC re-granting.

## 8. Regions

- **[DOC: L-regions]** 16 regions: `australiaeast`, `canadaeast`, `centralus`, `eastus`, `eastus2`, `francecentral`, `japaneast`, `northcentralus`, `northeurope`, `southcentralus`, `southeastasia`, `swedencentral`, `uksouth`, `westeurope`, `westus`, `westus2`.
- **[ARM: A-provider]** The `aigateways` locations list in this subscription matches those 16 exactly.
- **[DOC: L-regions]** "Fully managed… scales automatically… You don't need to manage capacity."
- **[DOC: L-quickstart, L-resource]** Networking (VNet/subnet) is **read-only after creation**.
- **[SPEC]** The outbound subnet must be delegated to `Microsoft.App/environments` and be in the gateway's region.
- **[DOC: L-resource]** Private endpoints are in **public preview and require approval**.

## 9. SKU and cost drivers

- **SKU values conflict across sources:**
  - **[SPEC: S-bicep]** `sku` is the generic ARM `Sku` (`name` free-form).
  - **[SPEC: S-tsp example]** `AiGatewayCreate.json` uses `sku.name: "Standard"`.
  - **[DOC: L-cli]** The sample output shows `"sku": {"name": "Premium"}`.
  - **[CLI: C-help]** `--sku` allows only `Consumption`, described as "the live-validated SKU". Omitting it "lets the service select its default."
  - **[SAMPLE: X-sample]** Deploys `sku.name: 'Standard'`.
  - **[UNKNOWN]** The authoritative SKU list and default.
- **[DOC]** No AI Gateway Learn page documents pricing, billing meters, or a free tier.
  - **[UNKNOWN]** Per-request, per-gateway, or per-hour charges for the gateway itself.
  - What *is* documented:
    - Backend charges (model inference) remain with the provider. Cost-limit policies are **estimated** spend: "provider billing remains the source for actual charges" (L-concepts, L-migrate).
    - Model requests can incur inference charges (L-cli).
- **Likely cost drivers for this repo** (inferred from the schema, not priced):
  - the gateway resource
  - Application Insights / Log Analytics ingestion, especially with `payloadCapture: true`
  - Defender licensing for tool threat protection (inferred; not documented)
  - private endpoints

## 10. Other observations

- **[DOC: L-resource]**
  - The legacy `Microsoft.ApiManagement/service` `AIGateway` SKU can't be created and is removed after 2027-01-15. This repo must never fall back to it.
  - The runtime host domain is `*.ai.gateway.azure.com`.
  - The S-tsp examples show `*.aigateway.azure-api.net` and `*.azure-api.net` placeholders, so don't hard-code either.
- **[DOC: L-cli]** The prerequisite line says the resource must be "of type `Microsoft.ApiManagement/gateways`", which contradicts the rest of the page (`aigateways`). Treat it as a doc typo.
- **[CLI]** The extension describes itself as **Preview**. "The command surface and service behavior can change."

---

## Implications for the map

### Risks by pattern

- **P06 (gateway in front of Toolbox)**
  - **Expressible:** publishing the Toolbox as a `kind: mcp` source with gateway MI `resource: https://ai.azure.com` can be written in Bicep.
  - **Not documented:**
    - an AI Gateway → Foundry Toolbox backend
    - forwarding of `?api-version=v1`
    - the Foundry RBAC the gateway MI needs
  - **Plan:** expect the first failing layer at authentication/RBAC or MCP initialize. Keep the plain MCP fixture as the gateway baseline, as the brief requires.
- **P07 (gateway behind Toolbox)**
  - This is the best-evidenced path. X-sample does exactly this: a Foundry `RemoteTool` connection with `ProjectManagedIdentity` and audience `https://ai.gateway.azure.com`, plus AI Gateway Tools User scoped to the `toolServer`.
  - **Policy:** use a tool-server `requestRateLimit` or `ipFilter`. Their MCP-specific semantics (which messages count, the over-limit response) are **[UNKNOWN]** and must be observed.
  - **Don't use** `tokenLimit` or `costLimit` (model-oriented) or `contentSafety` (conflicting evidence).
- **P08g (Toolbox A → gateway → Toolbox B)**
  - Combines both risks: the A → gateway leg (P07, sample-backed) and the gateway → B leg (P06, undocumented).
  - Delegated identity through the gateway is possible only through `tokenExchange` `entraOnBehalfOf`, which has no Learn guide.
  - Tool threat protection requires a delegated user token, so an agent's app-only MI calls will fail with `ToolEvaluationIdentityRequired`. Use that as a negative test, not a blocker.
- **Telemetry**
  - Correlation is documented only as `x-correlation-id` and the denial `correlationId`.
  - Cross-hop correlation into Toolbox logs is **[UNKNOWN]**. Plan to capture both sides' IDs and join on time window plus tool name if they don't propagate.

### What Bicep can't do (keep as scripted or manual gates)

1. Gateway-wide policies on `workspaces/default`. The workspace is read-only in Bicep, so use `az aigateway policy ...` (PATCH).
2. OAuth2 `authorizationCode` consent for a backend. It's interactive; use `az aigateway mcp authorize` and open the login link.
3. The Monitoring Metrics Publisher grant on the App Insights–managed DCR for native OTel (deny assignment; X-sample).
4. Agent 365 inventory and blocking (Microsoft 365 admin center, tenant-admin consent).
5. Private endpoint access (preview; requires an approval request).
6. Bicep-tooling caveat: the `2026-11-01` types are recent (bicep-types-az commit 2026-12-03), so an older local Bicep may warn on unknown types (BCP081). Validate with `az deployment group what-if`.

### Region candidates

- These regions are both documented (L-regions) and registered in this subscription (A-provider): `eastus2`, `swedencentral`, `westus2`, `eastus`, `westeurope`, `francecentral`, `uksouth`, `australiaeast`, `japaneast`, `canadaeast`, `centralus`, `southcentralus`, `northeurope`, `southeastasia`, `westus`, `northcentralus`.
- **Preferred:** `eastus2` (used in L-cli) or `swedencentral`, provided Foundry Toolbox is available in the same region. Toolbox region support wasn't researched here.
