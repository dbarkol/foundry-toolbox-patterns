#!/bin/sh
# postdeploy: Foundry generates the OAuth connection's redirect URI only after the connection
# exists. Record it for Bicep (infra/main.parameters.json) and register it on the OAuth client
# now, so consent works without a second provision. The next azd provision keeps the same value.
set -eu
project_id=${AZURE_AI_PROJECT_ID:?run hooks/link-lab.sh first}
client_id=${P05_FIXTURE_OAUTH_CLIENT_ID:?run azd provision first}

redirect=$(az resource show --ids "$project_id/connections/p05-entra-oauth" --api-version 2025-10-01-preview \
  --query properties.redirectUrl --output tsv --only-show-errors 2>/dev/null || true)
if [ -z "$redirect" ]; then
  echo "p05-entra-oauth has no redirect URI yet; skipping."
  exit 0
fi

current=$(az ad app show --id "$client_id" --query 'web.redirectUris' --output tsv --only-show-errors)
if [ "$current" = "$redirect" ] && [ "${P05_OAUTH_REDIRECT_URI:-}" = "$redirect" ]; then
  echo "OAuth redirect URI already registered."
  exit 0
fi
az ad app update --id "$client_id" --web-redirect-uris "$redirect" --only-show-errors
azd env set P05_OAUTH_REDIRECT_URI "$redirect" >/dev/null
echo "Registered the Foundry OAuth redirect URI on the Toolbox OAuth client."
