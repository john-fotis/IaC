#!/usr/bin/env bash
# Detects docker compose profiles affected by a change and splits them into
# a priority tier and a rest tier, emitted as JSON arrays for matrix use.
#
# Inputs (env):
#   BEFORE_SHA        base commit to diff against (default: HEAD~1)
#   AFTER_SHA         head commit (default: HEAD)
#   FORCE_DEPLOY      "true" to scan every compose file (default: false)
#   PRIORITY_PATTERN  ERE matching priority profiles (default: ^prod)
#   GITHUB_OUTPUT     output file (default: stdout, for local runs)
set -euo pipefail

BEFORE_SHA="${BEFORE_SHA:-HEAD~1}"
AFTER_SHA="${AFTER_SHA:-HEAD}"
FORCE_DEPLOY="${FORCE_DEPLOY:-false}"
PRIORITY_PATTERN="${PRIORITY_PATTERN:-^prod}"
OUT="${GITHUB_OUTPUT:-/dev/stdout}"

to_json() { jq -R . | jq -s -c .; }

emit() {
  echo "priority_matrix=$1" >> "$OUT"
  echo "rest_matrix=$2" >> "$OUT"
}

# A brand-new branch push has an all-zero "before" SHA: scan everything
if [[ "$BEFORE_SHA" =~ ^0+$ ]]; then
  FORCE_DEPLOY=true
fi

CHANGED_FILES=""
if [ "$FORCE_DEPLOY" != "true" ]; then
  CHANGED_FILES=$(git diff --name-only --diff-filter=d "$BEFORE_SHA" "$AFTER_SHA" \
  | grep -E 'compose\.(yml|yaml)$' || true)
fiq

if [ -n "$CHANGED_FILES" ]; then
  FILES_TO_SCAN=$CHANGED_FILES
else
  FILES_TO_SCAN=$(find docker -type f \( -name '*compose.yml' -o -name '*compose.yaml' \))
fi

if [ -z "$FILES_TO_SCAN" ]; then
  emit '[]' '[]'
  exit 0
fi

# No "|| true": a yq failure must fail the plan, not silently skip deploys
# shellcheck disable=SC2086
PROFILES=$(yq eval -N '.services[].profiles | select(. != null) | .[]' $FILES_TO_SCAN | sort -u)

if [ -z "$PROFILES" ]; then
  emit '[]' '[]'
  exit 0
fi

PRIORITY_PROFILES=$(grep -E  "$PRIORITY_PATTERN" <<< "$PROFILES" || true)
REST_PROFILES=$(grep -vE "$PRIORITY_PATTERN" <<< "$PROFILES" || true)

PRIORITY_JSON='[]'; REST_JSON='[]'
[ -n "$PRIORITY_PROFILES" ] && PRIORITY_JSON=$(to_json <<< "$PRIORITY_PROFILES")
[ -n "$REST_PROFILES" ]     && REST_JSON=$(to_json <<< "$REST_PROFILES")

echo "Priority tier: $PRIORITY_JSON" >&2
echo "Rest tier:     $REST_JSON" >&2
emit "$PRIORITY_JSON" "$REST_JSON"
