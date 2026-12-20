#!/bin/sh
# postprovision: give the Toolbox OAuth client a short-lived secret and store it only in the
# gitignored azd environment. Bicep's Graph extension can't create password credentials.
set -eu
client_id=${P05_FIXTURE_OAUTH_CLIENT_ID:?run azd provision first}
expires=${P05_FIXTURE_OAUTH_CLIENT_SECRET_EXPIRES:-}
now=$(date -u +%s)
week=$((7 * 24 * 3600))

if [ -n "${P05_FIXTURE_OAUTH_CLIENT_SECRET:-}" ] && [ -n "$expires" ] && [ "$expires" -gt $((now + week)) ]; then
  echo "OAuth client secret is valid for more than 7 days; not rotating."
  exit 0
fi

# Tenant policy in the Lab caps secret lifetime; 29 days stays under the observed 30-day limit.
end_epoch=$((now + 29 * 24 * 3600))
end_date=$(date -u -r "$end_epoch" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$end_epoch" +%Y-%m-%dT%H:%M:%SZ)
umask 077
file=$(mktemp)
trap 'rm -f "$file"' EXIT
secret=$(az ad app credential reset --id "$client_id" --append --display-name p05-toolbox-connection \
  --end-date "$end_date" --query password --output tsv --only-show-errors)
printf 'P05_FIXTURE_OAUTH_CLIENT_SECRET="%s"\nP05_FIXTURE_OAUTH_CLIENT_SECRET_EXPIRES="%s"\n' "$secret" "$end_epoch" > "$file"
unset secret
azd env set --file "$file" >/dev/null
echo "Stored a new OAuth client secret (expires $end_date). Redeploy p05-entra-oauth to use it."
