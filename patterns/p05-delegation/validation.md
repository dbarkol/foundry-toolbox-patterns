# P05 live validation

The protocol probe in [#25](https://github.com/dbarkol/foundry-toolbox-patterns/issues/25) is prior evidence, not a coding-client pass. On the tested endpoint, MCP `2025-11-25` negotiated; `2025-03-26` and `2025-06-18` returned `-32022`. Its unauthenticated `initialize` returned `401` without protected-resource metadata in the challenge. This is a discovery risk, not proof that either client fails to connect today.

| Case | Client and provider | Direct | APIM |
| --- | --- | --- | --- |
| T1 | VS Code Copilot + Entra fixture | NOT_RUN | NOT_RUN |
| T2 | VS Code Copilot + managed GitHub MCP | NOT_RUN | NOT_RUN |
| T3 | Claude Code + Entra fixture | NOT_RUN | NOT_RUN |
| T4 | Claude Code + managed GitHub MCP | NOT_RUN | NOT_RUN |

Local fixture tests exercise signed A/B tokens, permission denial, identity isolation, and invalid token rejection. They are not evidence of deployed OAuth, client behavior, or grant isolation inside Foundry. Live A/B validation requires a second approved identity (see [#11](https://github.com/dbarkol/foundry-toolbox-patterns/issues/11)).

## Connect without a static token

- **VS Code Copilot:** Put [`clients/vscode.mcp.json`](clients/vscode.mcp.json) at `.vscode/mcp.json` in a disposable workspace. Use **MCP: List Servers** to start the HTTP server and enter the pinned Toolbox URL when prompted. In Copilot Chat use agent mode and enable only this Sample's tools. Use separate client profiles and OS/browser sessions for A and B. See [VS Code MCP configuration](https://code.visualstudio.com/docs/copilot/customization/mcp-servers).
- **Claude Code:** Put [`clients/claude.mcp.json`](clients/claude.mcp.json) at `.mcp.json` in a disposable project and set `P05_MCP_ENDPOINT` to the URL before starting Claude Code. Approve only the Sample server. Use `/mcp` to inspect its connection and any offered sign-in. Use separate client and browser identities for A and B. If default discovery fails, check the installed client's [native OAuth options](https://code.claude.com/docs/en/mcp#override-oauth-discovery): an operator-approved public app with `oauth.clientId` and a pre-registered localhost callback, the tenant's `oauth.authServerMetadataUrl`, and `oauth.scopes` pinned to the operator-approved **front-Hop** delegated scope. Record this as a separate direct configuration. If the required registration or consent is unavailable, mark that configuration `BLOCKED`, rather than concluding the client is incompatible from a URL-only test.
- Start with the direct version-specific URL. If native sign-in or MCP negotiation is unavailable, record the exact first failing layer and version rather than injecting a bearer token.

## APIM front door (optional Variant)

Use an approved, isolated APIM deployment that implements the [public Employee Toolbox OAuth front-door reference](https://github.com/lindazqli/foundry-employee-toolbox-e2e/tree/840903c6e93ab099d2bb3d6210d6d1930e49fcbe). This Sample does not provision the gateway, its federated credentials, or its public-client registrations. If no reference-compatible gateway is available, mark APIM checks `BLOCKED`; don't substitute a shared upstream credential.

1. Create a dedicated test route for the pinned P05 Toolbox endpoint. Configure the protected API's delegated `user_impersonate` scope and approved public clients with their actual redirect URIs and PKCE. Check that a browserless `initialize` receives `401` with RFC 9728 metadata pointing to this route and the intended Entra authorization server.
2. For that route, confirm the gateway policy validates tenant, audience, expiry and delegated scope before exchange, and uses its federated middle-tier identity to exchange the user's token for `https://ai.azure.com/.default`. Verify both test users have Foundry User access and the policy forwards the negotiated MCP protocol to the pinned Toolbox. Check that the invalid front-door audience is denied before the exchange.
3. Connect each coding client to the APIM route with its approved public app. Repeat the same downstream consent and A/B test. Record the gateway policy revision and first failing layer; don't count successful gateway authentication as downstream authorization. When done, remove the route and revoke any test-only gateway registrations before tearing down the Lab.

## Run per client, provider, and front door

1. **Initial access:** Record installed client and extension versions, negotiated MCP version, pinned Toolbox version/API, issuer/audience/scope of each Hop, redirect type, and preview or tenant prerequisites. Confirm the intended A account signs in at the front door and can discover the Sample server. If eager tool discovery requires downstream consent, record that ordering.
2. **First use:** Use a new per-user grant (an unused connection or an approved revocation plus propagation). Ask the client to invoke the Entra fixture's `whoami` or GitHub's `get_me`; use the exact tool name surfaced by the Toolbox. Record how the client presents authorization, whether it resumes or requires a retry, and the first failing layer if it cannot do either. Complete sign-in only through the authorized operator. If the client cannot surface consent, an out-of-band sign-in can be a diagnostic, but it **cannot pass** the native consent test.
3. **Positive control and denial:** In A's session, call `get_protected_resource` (Entra) or `get_file_contents` on the private marker file (GitHub). Check that the response contains the known marker. Then sign in and consent independently as B and call the same tool with the same arguments on the same Toolbox. For Entra, both `whoami` calls must match the approved users' expected pseudonyms (below); B's protected call must return an MCP error without the marker. Match the fixture's `tool`, `subject`, and `outcome` log events to both calls. For GitHub, confirm `get_me` reflects A and B respectively, then record the downstream denial (including a masked 404 if applicable). Verify that B's missing repository access, not consent or an outer Hop, explains the denial. Repeat the read as A without consenting again; it should still succeed. If possible, interleave the sessions to check isolation.
4. **Grant lifecycle:** Repeat a call in each session while the grant is valid, then after documented access-token expiry, without refreshing manually. Record whether the client resumes automatically or requires reauthorization. Revoke A's grant through approved controls; note time, propagation and access-token lifetime, then repeat until it either requires new authorization or denies access as expected. Do not infer refresh/revocation merely from a successful call; record unobservable checks as `NOT_RUN` or `BLOCKED`, with why.
5. **Enforcement controls:** Check invalid audience and insufficient scope with approved, separate negative-test configuration. For the scope control, use a token issued to the fixture's configured OAuth client with the correct audience and an alternate delegated scope but without `Fixture.Access`; otherwise the fixture may reject it at the client or audience check first. Label fixture-level controls separately from client-auth evidence. Do not alter live grants or log tokens. For APIM, also verify the gateway rejects an invalid front-door audience without a downstream call.

For the expected Entra pseudonym, run this **locally** for each approved identity using its object ID in the test tenant, not the home tenant:

```sh
python3 -c 'from getpass import getpass; from hashlib import sha256; from uuid import UUID; tenant = UUID(getpass("Test tenant ID: ")); oid = UUID(getpass("Approved user object ID: ")); print(sha256(f"{tenant}:{oid}".encode()).hexdigest()[:24])'
```

## Score and report

Before running, record an expected Outcome for each check above. The default for a supported configuration is `PASS`: sign-in and consent work, A's read succeeds **and** B's read is denied, grant handling matches the provider behavior, and each negative token check is rejected at the intended Hop. A denial in a negative control is a passing assertion, not Outcome `FAIL`. If a previously established limitation predicts `UNSUPPORTED`, name that expectation and evidence before the retest. Compare observed versus expected and mark a mismatch as drift; skip `BLOCKED` and `NOT_RUN` checks, but keep their reason in the matrix.

Record one row per check: case and Variant, UTC time, expected Outcome, observed Outcome, whether they matched, first failing layer, exact client behavior, and sanitized evidence (correlation IDs where safe, pseudonyms, scope names, and denial shape). Never capture full tokens, consent URLs, identifiers of real users, private repo names, or raw tool/browser logs. If a non-Entra fixture is used to diagnose incompatibility, report that independently of GitHub. Publish only the subset actually validated.
