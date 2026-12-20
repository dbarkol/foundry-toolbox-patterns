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

## Entra Variant setup

Use a fresh, disposable checkout and **dedicated** Lab azd environment. Do not add these services to a shared deployment or borrow production identities. Commands below use Bash and run from the repository root. Azure access is needed to provision the Lab, build an ACR image, assign roles, and deploy into the group. An authorized Entra operator must register applications and assign two approved test users.

1. Create a single-tenant Entra **resource app** for the fixture. Configure `api.requestedAccessTokenVersion` as `2`. Expose a delegated scope named `Fixture.Access`; record its fully qualified scope (`<Application ID URI>/Fixture.Access`). Define the user app roles `Fixture.Reader` and `Fixture.Visitor`; set assignment required on the resource's enterprise application. Assign A Reader and B Visitor. Both users need the delegated scope; `Fixture.Visitor` gives B a valid token but does not grant access to the synthetic resource.
2. Create a separate single-tenant **confidential client** for Toolbox OAuth. Add the resource app's `Fixture.Access` delegated API permission and arrange consent according to tenant policy. Use a short-lived secret. Register the Web redirect URI **after** creating the Foundry connection. The resource app and this OAuth client are separate from any public coding-client app used for the front Hop.
3. Create and provision a fresh Lab with `azd env new` and `azd provision` from the root. Give both A and B **Foundry User** access to `proj-a` (the provisioning user may already have it). Confirm the active Azure CLI subscription and the Lab are in the same tenant as the two app registrations.
4. From the provisioned Lab, set `LAB_RG` to `AZURE_RESOURCE_GROUP` and `HOST_LOCATION` to the selected Container Apps region (normally the Lab region). Set `API_APP_ID` and `OAUTH_APP_ID` to the two app registrations' **application (client) IDs**, not object IDs. Provision and deploy the fixture:

   ```bash
   set -euo pipefail
   SAMPLE=patterns/p05-delegation
   read -r registry apps_environment <<< "$(az deployment group create \
     --resource-group "$LAB_RG" --name p05-hosting \
     --template-file "$SAMPLE/infra/hosting.bicep" --parameters location="$HOST_LOCATION" \
     --query '[properties.outputs.registryName.value, properties.outputs.appsEnvironmentName.value]' \
     --output tsv | tr '\n' ' ')"
   fixture_repo=p05-fixture
   az acr build --registry "$registry" --image "$fixture_repo:sample" "$SAMPLE/fixture"
   digest=$(az acr repository show --name "$registry" --image "$fixture_repo:sample" \
     --query digest --output tsv)
   fixture_url=$(az deployment group create --resource-group "$LAB_RG" --name p05-fixture \
     --template-file "$SAMPLE/infra/fixture.bicep" \
     --parameters registryName="$registry" appsEnvironmentName="$apps_environment" \
                  location="$HOST_LOCATION" imageReference="$fixture_repo@$digest" \
                  fixtureApiClientId="$API_APP_ID" fixtureOAuthClientId="$OAUTH_APP_ID" \
     --query properties.outputs.fixtureMcpUrl.value --output tsv)
   azd env set P05_FIXTURE_MCP_URL "$fixture_url"
   ```

   The deployed ingress is HTTPS. The application verifies Entra signature, issuer, audience, expiry, client app and scope; Container Apps managed identity is used only for image pulls. Verify that an unauthenticated POST to the fixture's `/mcp` returns 401, not an ingress or startup error.
5. The root [`azure.yaml`](../../azure.yaml) declares P05 as opt-in services: `azd up` boots the Lab but does not deploy P05. Set `PROJECT_ID` to the Lab's `AZURE_AI_PROJECT_A_ID` and run `azd env set AZURE_AI_PROJECT_ID "$PROJECT_ID"` so the connection extension can find the project's ARM resource. Set `P05_TENANT_ID`, `P05_FIXTURE_OAUTH_CLIENT_ID`, and `P05_FIXTURE_SCOPE` in the selected azd environment. Put `P05_FIXTURE_OAUTH_CLIENT_SECRET` in its gitignored, locally protected `.azure/<environment>/.env` using a secure local editor; do not pass the value as a CLI argument or print environment values. Deploy only the selected connection with `azd deploy p05-entra-oauth`.
6. Read the generated redirect URI:

   ```bash
   az resource show --ids "$PROJECT_ID/connections/p05-entra-oauth" \
     --api-version 2025-10-01-preview --query properties.redirectUrl --output tsv
   ```

   Add exactly the returned URI as a Web redirect URI on the confidential client in Entra. If the URI isn't returned, inspect the connection in the Foundry portal before proceeding. Keep the secret and consent URLs out of all results. Then run `azd deploy p05-entra` and `azd ai toolbox show p05-entra` to get the version-specific URL.

## GitHub Variant setup

The `p05-github-oauth` and `p05-github` services use the [documented managed GitHub OAuth connector and catalog metadata](https://learn.microsoft.com/azure/foundry/agents/how-to/tools/model-context-protocol#toolbox-mcp-authentication-and-configuration), not a PAT or custom GitHub app. Use the dedicated Lab and set `AZURE_AI_PROJECT_ID` as shown above. Run `azd deploy p05-github-oauth` then `azd deploy p05-github`. Get the pinned endpoint with `azd ai toolbox show p05-github`.

Use two approved GitHub identities and an isolated private repository containing only a synthetic marker file. Give A read access and ensure B has none, including through inherited grants. Verify that only the allow-listed read tools (`get_me`, `get_file_contents`) are discoverable before handing the endpoint to a coding agent; stop if the restriction is not honored. Use `get_me` only to confirm the intended account; do not save its personal fields.

## Cleanup

Revoke the test users' grants through approved Entra/GitHub controls, remove test repository access and delete the disposable GitHub repository. Delete the Pattern Toolboxes and the connections or tear down the dedicated Lab with `azd down` (verify the target environment before running). Remove tenant-level test app registrations, secrets and role assignments separately; they are not owned by the Lab deployment. Remove local secret values, client MCP entries, test profiles, and any unsanitized traces. Never use these cleanup steps against shared or production resources.
