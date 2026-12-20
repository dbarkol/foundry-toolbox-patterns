#!/bin/sh
# Copy the Lab's deployment context from the root azd environment into the P05 environment.
# Usage, from patterns/p05-delegation: ./hooks/link-lab.sh [lab-environment]
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
lab_env=${1:-}
values=$(cd "$here/../.." && azd env get-values ${lab_env:+-e "$lab_env"})

get() {
  printf '%s\n' "$values" | sed -n "s/^$1=\"\(.*\)\"\$/\1/p"
}

link() {
  value=$(get "$2")
  [ -n "$value" ] || { echo "Lab environment has no $2; provision the Lab first." >&2; exit 1; }
  (cd "$here" && azd env set "$1" "$value" >/dev/null)
  echo "Linked $1 from Lab $2"
}

link AZURE_SUBSCRIPTION_ID AZURE_SUBSCRIPTION_ID
link AZURE_LOCATION AZURE_LOCATION
link AZURE_RESOURCE_GROUP AZURE_RESOURCE_GROUP
link FOUNDRY_PROJECT_ENDPOINT AZURE_AI_PROJECT_A_ENDPOINT
link AZURE_AI_PROJECT_ID AZURE_AI_PROJECT_A_ID
