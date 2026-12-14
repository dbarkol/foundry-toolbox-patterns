# GitHub Copilot implementation brief: Foundry Toolbox architecture validation lab

## Mission

Build a deployable, repeatable, evidence-producing **collection of samples** that tests the eight enterprise design patterns for Microsoft Foundry Toolbox, with particular emphasis on whether **Toolbox A can consume Toolbox B** and whether discovery, identity, approval, and versioning survive that boundary.

**Gateway requirement (non-negotiable):** Use the **standalone Azure AI Gateway** resource type `Microsoft.ApiManagement/aigateways` (the current dedicated product), **not** Azure API Management service (`Microsoft.ApiManagement/service`), the retired/legacy `AIGateway` SKU on that service, APIM products/subscriptions/policy XML, or APIM-specific ARM resources. The new AI Gateway has its own model/MCP management concepts and runtime endpoints. Consult current official documentation and the `az aigateway` CLI extension before coding; do not guess the schema or commands.

The repo is a **validation harness**, not a showcase that assumes every architecture works. A reproducible `UNSUPPORTED` or `BLOCKED` finding with evidence is a valid result. Never fabricate successful deployment or test output.

## Primary sources to read before implementation

1. [Foundry Toolbox creation, endpoint, versions, and approvals](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/toolbox)
2. [Toolbox authentication and caller/downstream identity](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/tool-authentication)
3. [Tool Search](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/tool-search)
4. [Toolbox network isolation](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/tools/toolbox-network-isolation)
5. [Azure AI Gateway overview](https://learn.microsoft.com/en-us/azure/ai-gateway/overview)
6. [Azure AI Gateway concepts and federated MCP tools](https://learn.microsoft.com/en-us/azure/ai-gateway/concepts)
7. [Create standalone AI Gateway](https://learn.microsoft.com/en-us/azure/ai-gateway/quickstart-create-ai-gateway)
8. [Azure AI Gateway CLI extension](https://learn.microsoft.com/en-us/azure/ai-gateway/get-started-cli)
9. [Standalone resource type and migration distinction](https://learn.microsoft.com/en-us/azure/ai-gateway/ai-gateway-resource)
10. [Product distinction](https://learn.microsoft.com/en-us/azure/ai-gateway/compare-api-management-service)

Before generating infrastructure, verify the target subscription, region availability, supported gateway features, supported Foundry tools, current API versions, and authentication methods. Record doc URLs and retrieval dates in `docs/source-matrix.md`. If the AI Gateway CLI or provider does not expose an operation needed for MCP federation, implement the supported portal/manual step as an explicit documented gate and do not pretend it was automated.

## Architecture and design principles

- Use two Foundry projects (A and B), ideally separate project scopes in the same tenant; a separate-resource variant is optional.
- Create **Toolbox B** with a deterministic, read-only MCP fixture and an optional approval-required harmless write fixture.
- Create **Toolbox A** and attempt to register Toolbox B's **actual version-specific MCP consumer endpoint** as an MCP tool. Do not assume this works; capture the exact failure if not.
- Use a minimal Python MCP test client for `initialize`, `tools/list`, and `tools/call` with Entra authentication. Include raw protocol-level assertions as well as an agent integration test.
- Use a minimal hosted agent or local Agent Framework client as a consumer only after protocol tests pass. Keep local mode useful without Azure.
- Use the standalone **Azure AI Gateway** only for gateway scenarios, MCP tool publishing/federation, runtime access control, governance, and telemetry. Do not make gateway deployment a prerequisite for basic nesting.
- Explicitly distinguish **client-to-Toolbox authorization**, **Toolbox-to-downstream connection identity**, and **user-delegated downstream authorization**. No user impersonation through arbitrary headers.
- Separate **tool selection/discovery** from **authorization**; search results never grant access.
- Prefer least privilege, disposable test data, pinned versions, cost-aware deployments, and cleanup by default.

## Repository deliverables

Suggested layout (adapt to supported SDKs):

- `README.md`: purpose, verified/unverified matrix, quickstart, estimated costs and cleanup.
- `AGENTS.md`: Copilot execution contract, source-of-truth rules, safety, definition of done.
- `docs/architecture.md`: diagram descriptions and boundaries for all eight patterns.
- `docs/source-matrix.md`: docs, exact supported operations, API versions, caveats, checked date.
- `docs/scenario-matrix.md`: prerequisites, execution, expected outcomes, evidence links.
- `docs/identity-matrix.md`: caller, gateway, project, agent, user, backend identities and audiences.
- `docs/limitations.md`: known unsupported and unverified combinations.
- `infra/`: Bicep or Terraform modules for resource group, Foundry resources/projects, test backend, observability, **standalone AI Gateway**; make all resources opt-in and idempotent.
- `src/mcp-fixture/`: deterministic MCP server exposing `echo`, `get_record`, and `update_disposable_record`; seed user-scoped test data.
- `src/client/`: protocol test client and optional Agent Framework consumer.
- `src/router/`: optional simple external domain router with explicit tool registry; **do not** claim it is native Tool Search.
- `samples/p01-shared-toolbox/` through `samples/p08-toolbox-federation/`: each has README, deploy/run/cleanup instructions, expected results, and tests.
- `tests/unit/`, `tests/integration/`, `tests/security/`, `tests/e2e/`.
- `scripts/preflight`, `scripts/deploy`, `scripts/test`, `scripts/collect-evidence`, `scripts/destroy`: cross-platform Python wrappers or shell/PowerShell equivalents.
- `.github/workflows/`: lint/unit/validate on PR; cloud integration only via manual dispatch with protected environment and OIDC; never require live cloud credentials for PR checks.
- `results/<run-id>/`: machine-readable JSON, sanitized request/response excerpts, environment manifest, timestamps, correlation IDs, test statuses, and human-readable report. Keep results ignored by default; provide sanitized example reports in docs.

## Sample catalog and acceptance criteria

Each sample must contain **positive and negative tests**, prerequisites, deployment instructions, teardown, estimated cost drivers, and a clear status: `PASS`, `FAIL`, `BLOCKED`, `UNSUPPORTED`, or `NOT_RUN`.

### P01: Shared Toolbox

Deploy one Toolbox containing two distinct deterministic MCP capabilities, consumed by two independent clients/agents.

**Success:** Both clients can list and call the expected tools; connection/identity configuration is shared without sharing client credentials; an unauthorized client is denied; a Toolbox update is versioned, not silently mutating a pinned version. Capture endpoints and tool schemas.

### P02: Domain Toolboxes and external discovery

Deploy independent `orders` and `knowledge` domain Toolboxes. Implement a **clearly labeled custom** top-level router that chooses a Toolbox based on explicit metadata, not a claimed built-in federated Tool Search.

**Success:** Correct domain routing for at least six deterministic queries; ambiguous query has defined behavior; unauthorized domains are not invoked; tool namespace collisions are handled. Measure wrong-route count and extra hops. Optional experimental variant attempts parent-Toolbox discovery and records actual behavior.

### P03: Tool Search and explicit pinning

Create a Toolbox with more than 15 discoverable fixture tools (using generated, distinct descriptions and schemas). Enable Tool Search; compare full inventory, Tool Search, and explicit pinning.

**Success:** Observe documented `tool_search` / `call_tool` behavior; verify a relevant tool is discovered and called for at least ten deterministic prompts; pin a tool explicitly and verify its visibility. Record top-k results, misses, latency, and approximate client-visible tool-schema footprint. **Do not assert automatic usage-based pinning or native semantic/vector search.**

### P04: Coding agent / direct MCP client

Consume the Toolbox endpoint from a local VS Code-compatible MCP client or small Python MCP client. Optional GitHub Copilot integration only when supported by the current client.

**Success:** `initialize`, `tools/list`, `tools/call` work with correct auth; expired/invalid token and wrong-audience token fail; an approval-required tool is not invoked without explicit client approval. If a specific coding client cannot honor metadata, document limitation rather than claiming protection.

### P05: Delegated-user identity

Create two test users (or equivalent approved test identities) with different permissions to fixture records. Test `oauth2` and/or `user-entra-token` **only where the downstream service supports that mode**. Test managed identity separately as a control.

**Success:** User A reads only A's records, user B only B's; missing consent and missing Foundry project RBAC produce expected denials; token audience is correct; no cross-user cache leakage under concurrent calls. Record identity at each hop without logging tokens. **If test identities or consent are unavailable, mark BLOCKED, not PASS.**

### P06: Standalone Azure AI Gateway in front of Toolbox

Deploy `Microsoft.ApiManagement/aigateways`. Attempt to publish the Toolbox MCP consumer endpoint as an existing remote MCP source behind the gateway using **AI Gateway's supported MCP publishing/federation** features. Configure runtime access and gateway-to-backend authentication as documented.

**Success:** Client -> AI Gateway -> Toolbox performs `tools/list` and `tools/call`; unauthenticated/unauthorized client is denied; gateway logs show request and correlation ID; backend auth uses a documented identity/audience. Distinguish application identity from user delegation. If direct Toolbox backend auth is incompatible, record exact reason and test a supported ordinary MCP fixture as the gateway baseline.

### P07: Standalone Azure AI Gateway behind Toolbox

Publish fixture MCP server tools through standalone Azure AI Gateway, then configure a Foundry Toolbox MCP connection to the gateway's published runtime MCP endpoint.

**Success:** Toolbox lists and calls the gateway-published tool; gateway policies for access/consumption are exercised with an authorized and unauthorized caller; telemetry correlates both layers. Use a supported gateway policy or limit and document its precise semantics. **Do not reuse APIM policy XML or assume legacy rate-limit syntax works.**

### P08: Nested Toolbox and gateway federation (priority investigation)

Execute variants independently:

1. **P08a direct same-project:** Toolbox A -> Toolbox B MCP endpoint.
2. **P08b direct cross-project:** A in Project A -> B in Project B.
3. **P08c child Tool Search:** B enables Tool Search; A sees and executes an actual child tool, not merely meta-tools.
4. **P08d versioning:** A points to B's version-specific endpoint; publish B v2 and promote default; test pinned versus default endpoint behavior.
5. **P08e approvals:** B advertises `require_approval=always`; test an unapproved disposable write through A and determine where enforcement occurs. Do not treat metadata as a server-side block.
6. **P08f delegation:** two users, different downstream permissions, concurrent requests through A -> B.
7. **P08g gateway:** A -> standalone Azure AI Gateway -> B; inspect tool schemas, auth, gateway observability, and invocation.
8. **P08h alternative:** agent/router -> multiple domain Toolboxes directly, as the fallback when nesting is unsupported.

**Success criteria for declaring nested Toolbox functional:** The exact topology can initialize, enumerate, and invoke the intended child tool; the correct identity/audience is accepted; unauthorized access is denied; schemas and tool names are usable; version behavior is deterministic; approval is enforced by a responsible runtime; logs correlate across hops. **A successful `tools/list` alone is insufficient.**

For each variant, report the first failing layer: provisioning, connection registration, network/TLS, authentication/RBAC, MCP initialize, tools/list, tool_search, tools/call, approval, downstream auth, or telemetry. Preserve sanitized HTTP status, MCP error, request ID, and reproduction steps.

## Test framework requirements

- Use `pytest` for Python tests, typed configuration via environment variables or `.env.example`, and deterministic seeded fixture data.
- Unit tests must run offline with mocked Foundry/Gateway APIs; integration tests require explicit opt-in.
- Assertions must verify behavior, not only HTTP 200. For example, compare returned record owner to expected user, verify writes did not happen without approval, and verify gateway telemetry has matching correlation IDs.
- Add test IDs `P01-*` through `P08-*`, clear skip reasons, JSON and JUnit output, and a Markdown summary table with `expected`, `observed`, `status`, `evidence`, `documentation reference`.
- Record SDK, CLI extension, API versions, Azure region, resource IDs (redacted as needed), Toolbox version, gateway resource type, test time, and commit SHA.
- Add latency measures (p50/p95, 20+ calls after warmup where practical) for direct versus gateway versus nested paths, but never claim a benchmark from insufficient samples.
- For denial tests, require explicit 401/403 or documented equivalent and verify backend state unchanged. A failure due to misconfiguration is not a successful security test.
- Avoid secrets in stdout, artifacts, and CI logs. Use GitHub Actions OIDC/workload identity federation and Azure Key Vault or secure environment secrets when needed.
- Tag deployed resources for cleanup and cost attribution. Destructive cleanup requires explicit environment selection and confirmation; never delete existing shared Foundry projects.

## Deployment and environment contract

Use environment variables for subscription ID, tenant ID, region, resource group prefix, Foundry account/project IDs, AI Gateway name, test identities, and optional existing resources. Support `--dry-run`, `--use-existing`, `--scenario`, and `--destroy-created-only`. Validate role assignments and provider registration before deployment. Do not invent role IDs, token audiences, or endpoint formats.

Deploy in stages:

1. Offline unit tests and MCP fixture locally.
2. Foundry project and Toolbox B; validate direct client consumption.
3. Toolbox A; attempt direct nested connection and record actual result.
4. Cross-project RBAC, Tool Search, versioning, approval, and delegation variants.
5. Standalone Azure AI Gateway provisioning and standalone MCP fixture baseline.
6. Gateway in front, gateway behind, then gateway-mediated nesting.
7. Produce evidence report and cleanup only resources created by this run.

If a prerequisite is not available (permissions, region, SKU, feature support, consent), fail fast with a clear `BLOCKED` outcome and documented manual action; do not silently switch to Azure API Management service.

## Copilot execution instructions

1. Inspect the repository, then create `AGENTS.md`, a task plan, and `docs/source-matrix.md` before implementation.
2. Check current official Azure AI Gateway and Foundry docs and CLI help; **verify** `Microsoft.ApiManagement/aigateways` and the supported gateway MCP configuration surface. Record exact CLI commands from installed help or docs rather than hallucinating.
3. Implement the local MCP fixture, client, offline tests, and P01 first. Then P08a (direct nesting) before building the other cloud samples.
4. Build reusable infrastructure modules and scenario-specific adapters, not eight copied projects.
5. Implement P02-P07 and P08 variants incrementally. If a pattern is unsupported, preserve the failed test and implement the fallback as a separate sample.
6. Run linters, offline tests, deployment validation, and cloud tests only where credentials are actually available.
7. End with a `VALIDATION_REPORT.md` that distinguishes **documented**, **observed PASS**, **observed FAIL**, **BLOCKED**, and **not tested**. Never label a hypothesis supported based solely on docs or mocked tests.

## Definition of done

- Eight independently runnable samples, with P08's eight variants.
- Working local mode, infrastructure definitions, scripts, automated assertions, and CI.
- Standalone AI Gateway used in all gateway samples; resource type asserted in preflight and post-deployment checks.
- Explicit security negative tests, reproducible results, sanitized evidence, and cost-safe teardown.
- A clear empirical answer to: **Can Foundry Toolbox A consume Foundry Toolbox B, directly and through the new standalone Azure AI Gateway, and under what identity/discovery/approval constraints?**

**Do not declare completion until artifacts exist and tests actually run. If cloud execution is unavailable, deliver a functioning local harness and mark cloud scenarios NOT_RUN/BLOCKED with exact instructions.**
