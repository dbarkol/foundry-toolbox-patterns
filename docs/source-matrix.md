# Source matrix

The facts this lab builds on, how each one is known, and where the evidence lives. Checked **2026-12-13**. Full citations are in the research files:

- [Foundry Toolbox](research/foundry-toolbox.md)
- [AI Gateway](research/ai-gateway.md)

Evidence labels: **DOC** (learn.microsoft.com), **SPEC** (REST spec, SDK source, or Microsoft sample), **CLI** (installed CLI help or provider output), **UNKNOWN** (not documented; needs an observed Outcome).

## Foundry Toolbox

| Area | Fact | Evidence | Detail |
| --- | --- | --- | --- |
| Consumer endpoint | `{project}/toolboxes/{name}/mcp?api-version=v1` serves the Toolbox's `default_version` | DOC | [§1](research/foundry-toolbox.md#1-endpoint-formats-versions-and-promotion) |
| Developer endpoint | `/toolboxes/{name}/versions/{v}/mcp` targets a specific version; the brief's "version-specific consumer endpoint" is this developer endpoint | DOC | [§1](research/foundry-toolbox.md#1-endpoint-formats-versions-and-promotion) |
| `:invoke_mcp` route | REST spec exposes `POST /toolboxes/{name}:invoke_mcp` described as "latest"; whether that equals `default_version` | SPEC / UNKNOWN | [§1](research/foundry-toolbox.md#1-endpoint-formats-versions-and-promotion) |
| Versioning | Versions are immutable; first version becomes default; later ones need explicit promotion | DOC | [§1](research/foundry-toolbox.md#1-endpoint-formats-versions-and-promotion) |
| Approval | `require_approval` surfaces as `_meta` in `tools/list`; the endpoint does not block `tools/call`, so enforcement is the agent runtime's job | DOC | [§2](research/foundry-toolbox.md#2-approval-metadata-require_approval) |
| Caller auth | Token scope `https://ai.azure.com/.default` plus Foundry User on the project | DOC | [§3a](research/foundry-toolbox.md#3a-client-to-toolbox-caller-to-mcp-endpoint) |
| Caller auth | Whether Foundry Agent Consumer alone suffices | UNKNOWN | [§3a](research/foundry-toolbox.md#3a-client-to-toolbox-caller-to-mcp-endpoint) |
| Downstream auth | none, custom-keys, api-key, project-managed-identity, agentic-identity, oauth2, user-entra-token; AgentOnBehalfOfUser (preview) | DOC | [§3b](research/foundry-toolbox.md#3b-toolbox-to-downstream-mcp-connection-auth-types) |
| Header forwarding | `x-client-*` headers aren't forwarded; interaction with SDK `request_header_bindings` | DOC / UNKNOWN | [§3b](research/foundry-toolbox.md#3b-toolbox-to-downstream-mcp-connection-auth-types) |
| Tool Search | BM25 lexical ranking, max 10 results, explicit pinning, `additional_search_text`, per-user auto-pinning | DOC | [§4](research/foundry-toolbox.md#4-tool-search) |
| Deployment | Toolboxes aren't ARM resources (not Bicep-deployable); project connections are; azd deploys Toolboxes via an `azure.ai.toolbox` service | CLI / SPEC | [§6](research/foundry-toolbox.md#6-biceparm-vs-sdkrest-can-azd-up-provision-toolboxes) |
| Regions | No Toolbox-specific list; follows Agent Service regions | DOC | [§5](research/foundry-toolbox.md#5-regions-api-versions-sdkclirest-surface) |
| Teardown | Deleted Foundry account is soft-deleted for 48 h; name blocked until purged | DOC | [§7](research/foundry-toolbox.md#7-foundry-account-soft-delete-and-purge) |
| Nested Toolbox | Toolbox URLs are on the documented user-entra-token endpoint list; Toolbox registering another Toolbox is not documented; connection audience for a Toolbox target is not documented | DOC / UNKNOWN | [§8](research/foundry-toolbox.md#8-a-toolbox-registering-another-toolboxs-mcp-endpoint-nested-toolbox) |

## AI Gateway

| Area | Fact | Evidence | Detail |
| --- | --- | --- | --- |
| Resource | `Microsoft.ApiManagement/aigateways`, API versions 2026-11-01, 2026-09-01-preview, 2026-05-01, 2025-09-01-preview | CLI | [§1.1](research/ai-gateway.md#11-resource-types-at-2026-11-01) |
| Bicep coverage | Gateway, keys, MCP server registrations (`toolServers`), telemetry exporters, private endpoints, per-MCP-server role assignments are Bicep-deployable at 2026-11-01 | SPEC | [§1.3](research/ai-gateway.md#13-deployability-matrix-for-the-mcp-surface) |
| Bicep gaps | Gateway-wide policies (read-only `default` workspace in Bicep), OAuth consent, governance are CLI/REST/interactive only | SPEC / CLI | [Implications](research/ai-gateway.md#what-bicep-cant-do-keep-as-scripted-or-manual-gates) |
| CLI | `az aigateway` extension 1.0.0b36 (Preview), defaults to 2026-11-01 | CLI | [§2](research/ai-gateway.md#2-az-aigateway-commands-relevant-to-mcp) |
| Gateway federation | One MCP server can aggregate multiple remote MCP/OpenAPI sources with namespaces and tool lists | DOC / SPEC | [§1.2](research/ai-gateway.md#12-toolservers-schema-at-2026-11-01-mcp-server-registration) |
| Caller auth | Entra with AI Gateway Tools User scoped to one MCP server, or a gateway-wide API key | DOC | [§3](research/ai-gateway.md#3-runtime-access-control-caller--gateway) |
| Caller audience | `https://ai.gateway.azure.com` | SPEC (sample only) | [§3](research/ai-gateway.md#3-runtime-access-control-caller--gateway) |
| Backend auth | Static headers, gateway managed identity (any audience), OAuth2, Entra on-behalf-of | DOC / SPEC | [§4](research/ai-gateway.md#4-gateway--backend-auth-including-an-entra-protected-mcp-backend) |
| Toolbox as backend | Audience, required Foundry role, and `api-version` forwarding | UNKNOWN | [§4](research/ai-gateway.md#4-gateway--backend-auth-including-an-entra-protected-mcp-backend) |
| Denials | Tool-protection denials return HTTP 200 with `isError` and a correlation ID; post-call denials don't undo side effects | DOC | [§5.3](research/ai-gateway.md#53-documented-tool-protection-and-blocking-behavior) |
| Policies | Field semantics are specified; which policies apply to MCP traffic and the over-limit MCP response | SPEC / UNKNOWN | [§5](research/ai-gateway.md#5-policies-and-limits-exact-semantics) |
| Telemetry | Exporters to App Insights or OTel; payload capture has no PII redaction; `x-correlation-id` documented on denials only | DOC / UNKNOWN | [§6](research/ai-gateway.md#6-telemetry-and-correlation-ids) |
| Teardown | Delete is permanent; no soft-delete or purge | DOC | [§7](research/ai-gateway.md#7-soft-delete--purge) |
| Regions | 16 regions, including East US 2 and Sweden Central | DOC / CLI | [§8](research/ai-gateway.md#8-regions) |
| SKU and cost | SKU naming conflicts across sources; pricing not documented | UNKNOWN | [§9](research/ai-gateway.md#9-sku-and-cost-drivers) |
