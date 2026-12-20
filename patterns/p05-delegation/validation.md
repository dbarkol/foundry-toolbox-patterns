# P05 live validation

Two completion levels are tracked separately. **Single-user** (one approved identity, A) can establish native client compatibility, delegated token acquisition, first-use consent, A's allowed and denied downstream permissions, grant reuse and lifecycle behavior. **Cross-user** isolation needs a second approved identity ([#11](https://github.com/dbarkol/foundry-toolbox-patterns/issues/11)); local synthetic A/B tests and permission changes on one account don't substitute for it. Until a live check runs, its Outcome is `NOT_RUN`. Until it is unblocked, the cross-user Outcome is `BLOCKED`. Claude Code (T3, T4) is optional. Standalone AI Gateway is out of scope for this pass.

| Case | Client and provider | Direct | APIM |
| --- | --- | --- | --- |
| T1 | VS Code Copilot + Entra fixture | BLOCKED at the inbound Hop ([T1a observed](#t1a-observed-2026-12-20)) | NOT_RUN (conditional) |
| T2 | VS Code Copilot + managed GitHub MCP | NOT_RUN (required after T1) | NOT_RUN (conditional) |
| T3 | Claude Code + Entra fixture | NOT_RUN (optional) | NOT_RUN (optional) |
| T4 | Claude Code + managed GitHub MCP | NOT_RUN (optional) | NOT_RUN (optional) |

## Evidence before any coding-client run

Captured on 2026-12-20 (UTC) against the deployed P05 Toolboxes (version 1, `api-version=v1`), with a direct protocol script as user A. These are protocol observations, not coding-client results.

| Observation | Result | Correlation |
| --- | --- | --- |
| Toolbox `initialize` (MCP `2025-11-25`) | `200`; server capabilities `extensions`, `resources`, `tasks`, `tools`. An earlier Toolbox rejected `2025-03-26` and `2025-06-18` with `-32022`. | `77e780e9cd02deb6213bc13030cd83cf` |
| Unauthenticated Toolbox request | `401` with `realm`, `authorization_uri` and `resource`, but no `resource_metadata`. | n/a |
| Path-specific protected-resource metadata | `404` | n/a |
| Root `/.well-known/oauth-protected-resource` | `200`: resource = account origin; authorization server `login.microsoftonline.com/organizations/v2.0`; scope `https://ai.azure.com/.default`. Authorization server metadata: PKCE `S256`, public clients only (`none`), no dynamic client registration. | n/a |
| Entra Toolbox `tools/list` before downstream consent, client advertising URL elicitation | JSON-RPC `-32006`: "tools/list failed for 1 tool source(s), succeeded for 0"; per source `CONSENT_REQUIRED` with the consent URL as the message. No tools are listed. | `1c46389812a05d98d8ad14b4979f637a` |
| Entra Toolbox `tools/call fixture___whoami` before consent | JSON-RPC `-32006`, message = consent URL, `data.grpcStatus` `FailedPrecondition`. Not URL-mode elicitation (`-32042`). | `cc1904ca103e67e986566ff5004fc062` |
| GitHub Toolbox `tools/list` before consent | Same `-32006` / `CONSENT_REQUIRED` shape. | `9441601299a08b6c80a726eae49fd3ce` |
| Deployed fixture, unauthenticated | `401` with `resource_metadata`; its metadata advertises `Fixture.Access`. | n/a |

**Expected VS Code behavior** (from [VS Code 1.151 source](https://github.com/microsoft/vscode/tree/1.151.0), to be confirmed live):

- **Discovery:** VS Code tries the path-specific metadata, then the root document, and accepts a root document whose resource is the origin.
- **Sign-in:** it uses its built-in Microsoft provider with VS Code's own client and requests `https://ai.azure.com/.default`. Whether Entra issues that token in this tenant is the first open question.
- **Downstream consent:** VS Code supports URL elicitation (`-32042`), but Toolbox sends a plain `-32006` error. The expected observation is that the server shows an error and no tools, with the consent URL visible only in the error or the MCP output log. That is out-of-band consent, which **can't pass** the native consent check. Record the exact behavior.

## Connect without a static token

- **VS Code Copilot:** See the [T1a operator script](#t1a-operator-script-vs-code--entra-direct-single-user). Use separate client profiles and OS/browser sessions for A and B.
- **Claude Code:** Put [`clients/claude.mcp.json`](clients/claude.mcp.json) at `.mcp.json` in a disposable project and set `P05_MCP_ENDPOINT` to the URL before starting Claude Code. Approve only the Sample server. Use `/mcp` to inspect its connection and any offered sign-in. Use separate client and browser identities for A and B. If default discovery fails, check the installed client's [native OAuth options](https://code.claude.com/docs/en/mcp#override-oauth-discovery): an operator-approved public app with `oauth.clientId` and a pre-registered localhost callback, the tenant's `oauth.authServerMetadataUrl`, and `oauth.scopes` pinned to the operator-approved **front-Hop** delegated scope. Record this as a separate direct configuration. If the required registration or consent is unavailable, mark that configuration `BLOCKED`, rather than concluding the client is incompatible from a URL-only test.
- Start with the direct version-specific URL. If native sign-in or MCP negotiation is unavailable, record the exact first failing layer and version rather than injecting a bearer token.

## APIM front door (optional Variant)

Use an approved, isolated APIM deployment that implements the [public Employee Toolbox OAuth front-door reference](https://github.com/lindazqli/foundry-employee-toolbox-e2e/tree/840903c6e93ab099d2bb3d6210d6d1930e49fcbe). This Sample does not provision the gateway, its federated credentials, or its public-client registrations. If no reference-compatible gateway is available, mark APIM checks `BLOCKED`; don't substitute a shared upstream credential.

1. Create a dedicated test route for the pinned P05 Toolbox endpoint. Configure the protected API's delegated `user_impersonate` scope and approved public clients with their actual redirect URIs and PKCE. Check that a browserless `initialize` receives `401` with RFC 9728 metadata pointing to this route and the intended Entra authorization server.
2. For that route, confirm the gateway policy validates tenant, audience, expiry and delegated scope before exchange, and uses its federated middle-tier identity to exchange the user's token for `https://ai.azure.com/.default`. Verify both test users have Foundry User access and the policy forwards the negotiated MCP protocol to the pinned Toolbox. Check that the invalid front-door audience is denied before the exchange.
3. Connect each coding client to the APIM route with its approved public app. Repeat the same downstream consent and A/B test. Record the gateway policy revision and first failing layer; don't count successful gateway authentication as downstream authorization. When done, remove the route and revoke any test-only gateway registrations before tearing down the Lab.

## T1a operator script (VS Code + Entra, direct, single user)

Run as user A in a **new VS Code profile** (so no cached MCP sign-in exists), in a disposable folder that contains only [`clients/vscode.mcp.json`](clients/vscode.mcp.json) copied to `.vscode/mcp.json`. Disable other MCP servers and built-in tools that could answer instead (terminal, fetch), so every answer comes from this Toolbox. Get the URL with `azd ai toolbox show p05-entra` from `patterns/p05-delegation`.

1. Record `code --version` and the Copilot Chat extension version.
2. Run **MCP: List Servers**, start `p05-delegation`, and paste the URL. Record the sign-in prompt: which account, whether it succeeds, and any Entra error code. If Entra refuses, stop: record `BLOCKED` at the inbound Hop, with the error code.
3. Record what VS Code shows when the server starts: tool count, error, and any consent URL in **MCP: Show Output**. Don't open the URL yet.
4. In agent mode, ask "Call the whoami tool from p05-delegation." Record whether VS Code surfaces an authorization prompt, an error, or no tool.
5. Only now open the consent URL (from the error or output) in A's browser, complete sign-in, then record whether VS Code continues by itself, needs **Restart server**, or needs a new prompt. This counts as out-of-band consent, not native consent.
6. Ask for `whoami`, `get_protected_resource` (expect the marker `synthetic-release-notes`), and `get_audit_report` (expect "Permission denied: Fixture.Auditor is required"). Then repeat `whoami` (no new sign-in), and repeat once after closing and reopening VS Code.
7. Note the UTC time of each step. The operator then matches the fixture's `tool=… subject=… outcome=…` log lines to each call, and checks the `whoami` subject equals A's expected pseudonym (below).

## T1a observed (2026-12-20)

VS Code 1.151.0, a fresh profile, the direct pinned `p05-entra` endpoint, and a B2B guest Lab account. Downstream consent was **not reached** on either VS Code runtime, so nothing below says anything about consent handling.

| Runtime | What happened | First failing layer |
| --- | --- | --- |
| Editor (LocalProcess extension host) | Discovery worked as expected: the path-specific metadata returned `404` ("Use host-level PRM discovery"), then VS Code used the root document and Entra's OpenID configuration. VS Code signed in through the advertised `organizations` authority and got a token for the account's **home tenant** identity, which doesn't exist in the Lab tenant. A retry with a fresh sign-in (2026-12-20) returned the same `403` for the same identity, and an Azure CLI token check matched that object ID to the account's home tenant. A user lookup in the Lab tenant found no object with that ID; the Lab knows the same person only as a B2B guest with a different object ID. Foundry returned `403` (no permission for `Microsoft.CognitiveServices/accounts/AIServices/agents/write`). VS Code's retry failed with "Cannot force new registration for a non-dynamic authentication provider." | Inbound Hop: tenant selection. The Toolbox metadata advertises `organizations`, and VS Code derives the tenant from that authority path. `mcp.json` has no tenant setting (`oauth` accepts only `clientId` and `enterpriseManaged`), so a guest can't natively target the Lab tenant. |
| Agent Host (Copilot session) | Every `initialize` returned `400` "Missing required query parameter: api-version", and this runtime offers no sign-out or restart. A direct request **without** the query, or with `=` encoded as `%3D`, returns the identical error. The same URL with `?api-version=v1` returns `200`. | Inbound Hop: the Agent Host MCP transport doesn't deliver the `api-version` query. |

Outcome: **T1 direct `BLOCKED`** for a guest identity. Open hypotheses: (a) a *member* account native to the Lab tenant would get past the editor-runtime `403` (needs an approved identity, [#11](https://github.com/dbarkol/foundry-toolbox-patterns/issues/11)); (b) the APIM Variant could advertise a tenant-specific authority; (c) the Agent Host query handling is a client defect to report separately. Don't count a static bearer token in `headers` as a workaround.

## Run per client, provider, and front door

1. **Initial access:** Record installed client and extension versions, negotiated MCP version, pinned Toolbox version/API, issuer/audience/scope of each Hop, redirect type, and preview or tenant prerequisites. Confirm the intended A account signs in at the front door and can discover the Sample server. If eager tool discovery requires downstream consent, record that ordering.
2. **First use:** Use a new per-user grant (an unused connection or an approved revocation plus propagation). Ask the client to invoke the Entra fixture's `whoami` or GitHub's `get_me`; use the exact tool name surfaced by the Toolbox. Record how the client presents authorization, whether it resumes or requires a retry, and the first failing layer if it cannot do either. Complete sign-in only through the authorized operator. If the client cannot surface consent, an out-of-band sign-in can be a diagnostic, but it **cannot pass** the native consent test.
3. **Positive control and denial:** In A's session, call `get_protected_resource` (Entra; then `get_audit_report`, which A must be denied) or `get_file_contents` on the private marker file (GitHub). Check that the response contains the known marker. Then sign in and consent independently as B and call the same tool with the same arguments on the same Toolbox. For Entra, both `whoami` calls must match the approved users' expected pseudonyms (below); B's protected call must return an MCP error without the marker. Match the fixture's `tool`, `subject`, and `outcome` log events to both calls. For GitHub, confirm `get_me` reflects A and B respectively, then record the downstream denial (including a masked 404 if applicable). Verify that B's missing repository access, not consent or an outer Hop, explains the denial. Repeat the read as A without consenting again; it should still succeed. If possible, interleave the sessions to check isolation.
4. **Grant lifecycle:** Repeat a call in each session while the grant is valid, then after documented access-token expiry, without refreshing manually. Record whether the client resumes automatically or requires reauthorization. Revoke A's grant through approved controls; note time, propagation and access-token lifetime, then repeat until it either requires new authorization or denies access as expected. Do not infer refresh/revocation merely from a successful call; record unobservable checks as `NOT_RUN` or `BLOCKED`, with why.
5. **Enforcement controls:** Check invalid audience and insufficient scope with approved, separate negative-test configuration. For the scope control, use a token issued to the fixture's configured OAuth client with the correct audience and an alternate delegated scope but without `Fixture.Access`; otherwise the fixture may reject it at the client or audience check first. Label fixture-level controls separately from client-auth evidence. Do not alter live grants or log tokens. For APIM, also verify the gateway rejects an invalid front-door audience without a downstream call.

For the expected Entra pseudonym, run this **locally** for each approved identity using its object ID in the test tenant, not the home tenant:

```sh
python3 -c 'from getpass import getpass; from hashlib import sha256; from uuid import UUID; tenant = UUID(getpass("Test tenant ID: ")); oid = UUID(getpass("Approved user object ID: ")); print(sha256(f"{tenant}:{oid}".encode()).hexdigest()[:24])'
```

## Score and report

Before running, record an expected Outcome for each check above. The default for a supported configuration is `PASS`: sign-in and consent work, A's read succeeds **and** B's read is denied, grant handling matches the provider behavior, and each negative token check is rejected at the intended Hop. A denial in a negative control is a passing assertion, not Outcome `FAIL`. If a previously established limitation predicts `UNSUPPORTED`, name that expectation and evidence before the retest. Compare observed versus expected and mark a mismatch as drift; skip `BLOCKED` and `NOT_RUN` checks, but keep their reason in the matrix.

Record one row per check: case and Variant, UTC time, expected Outcome, observed Outcome, whether they matched, first failing layer, exact client behavior, and sanitized evidence (correlation IDs where safe, pseudonyms, scope names, and denial shape). Never capture full tokens, consent URLs, identifiers of real users, private repo names, or raw tool/browser logs. If a non-Entra fixture is used to diagnose incompatibility, report that independently of GitHub. Publish only the subset actually validated.
