# P05: Coding-client user delegation

This Sample tests two separate Hops: the coding client signs in to a Foundry Toolbox as the developer; the Toolbox uses a separate, per-user OAuth2 connection to the downstream MCP server. For direct Toolbox clients, `AgentOnBehalfOfUser` is not supported. An APIM token exchange on the front Hop does not authenticate the user to the downstream service.

Start with VS Code + Entra (T1), then VS Code + GitHub (T2), then repeat in Claude Code (T3 and T4). Use the [live runbook and results matrix](validation.md). See [Foundry Toolbox authentication](https://learn.microsoft.com/azure/foundry/agents/how-to/tools/tool-authentication#direct-toolbox-clients-and-agent-mediated-access).

## Local test

From `patterns/p05-delegation/fixture`, with Python 3.13 and `uv`:

```sh
uv run --no-project --python 3.13 --with-requirements requirements.txt \
  --with pytest --with httpx2 python -m pytest -q
```

Tests send MCP requests through the fixture's HTTP application with signed synthetic tokens and a loopback signing-key endpoint. They do not contact Entra, Foundry, or GitHub.

## Deploy

P05 is a [separate azd project](../../docs/adr/0001-one-root-azd-project-with-toolbox-services.md) in this folder. It deploys into an existing Lab's resource group and `proj-a`, so the root `azd up` and `azd deploy` never depend on its identity prerequisites. Use a dedicated, disposable Lab; never point it at shared or production resources.

**Prerequisites:** a provisioned Lab, Azure access to its resource group, and permission in the Lab's tenant to create app registrations (Bicep's [Microsoft Graph extension](https://learn.microsoft.com/graph/templates/bicep/overview-bicep-templates-for-graph)). The deploying user becomes test user A.

From `patterns/p05-delegation`:

```sh
azd env new p05
./hooks/link-lab.sh            # copies the Lab's subscription, region, resource group and proj-a from the root env
azd env set P05_HOST_LOCATION eastus2   # optional: Container Apps region when the Lab region has no capacity
azd provision                  # Entra apps, registry, Container Apps environment, placeholder container
azd deploy                     # builds the fixture in ACR, then the connections and Toolboxes
azd ai toolbox show p05-entra  # version-specific Toolbox URL for the client
```

What this creates:

- **Fixture API app:** a single-tenant app with the delegated scope `Fixture.Access` and the user roles `Fixture.Reader` (release notes), `Fixture.Auditor` (audit report) and `Fixture.Visitor` (sign-in only). Assignment is required. User A gets `Fixture.Reader` only, so A is allowed the release notes and denied the audit report. To add an approved user B, set `P05_VISITOR_PRINCIPAL_ID` to B's object ID and re-provision; B gets `Fixture.Visitor`.
- **Toolbox OAuth client:** a confidential client pre-authorized for `Fixture.Access`. The `postprovision` hook gives it a 29-day secret (the Lab tenant caps secret lifetime at 30 days) and stores it only in the gitignored `.azure/p05/.env`. It rotates when fewer than 7 days remain; redeploy `p05-entra-oauth` afterwards.
- **Redirect URI:** Foundry generates the connection's redirect URI only after the connection exists. The `postdeploy` hook registers it on the OAuth client and records it in `P05_OAUTH_REDIRECT_URI`, so later provisions keep it.
- **Fixture:** a Container App built by azd from `fixture/`. It validates the Entra signature, issuer, audience, expiry, OAuth client and scope itself; its managed identity only pulls the image. An unauthenticated `POST` to its `/mcp` must return `401`.

Both test users also need **Foundry User** on `proj-a`. The Lab grants it to the deploying user.

## GitHub Variant setup

The `p05-github-oauth` and `p05-github` services use the [documented managed GitHub OAuth connector and catalog metadata](https://learn.microsoft.com/azure/foundry/agents/how-to/tools/model-context-protocol#toolbox-mcp-authentication-and-configuration), not a PAT or custom GitHub app. `azd deploy` creates them with the rest of P05; nothing is authorized until a user consents. Get the pinned endpoint with `azd ai toolbox show p05-github`.

Use two approved GitHub identities and an isolated private repository containing only a synthetic marker file. Give A read access and ensure B has none, including through inherited grants. Verify that only the allow-listed read tools (`get_me`, `get_file_contents`) are discoverable before handing the endpoint to a coding agent; stop if the restriction is not honored. Use `get_me` only to confirm the intended account; do not save its personal fields.

## Cleanup

Revoke the test users' grants through approved Entra/GitHub controls, remove test repository access and delete the disposable GitHub repository. Delete the P05 Toolboxes and connections with `azd ai toolbox delete` and `azd ai connection delete`, then delete the P05 Container App, Container Apps environment, registry and pull identity (all tagged `pattern: p05-delegation`) from the Lab resource group. Don't run `azd down` from this folder: it targets the shared Lab resource group. Remove the two app registrations (`app-p05-fixture-api-*`, `app-p05-toolbox-oauth-*`) in Entra; deleting Azure resources doesn't remove them. Remove local secret values, client MCP entries, test profiles, and any unsanitized traces. Never use these cleanup steps against shared or production resources.
