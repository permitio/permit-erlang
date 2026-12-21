#!/usr/bin/env bash
set -euo pipefail

# OSV-Scanner understands Hex package URLs in CycloneDX but lacks a rebar.lock extractor.
report=${1:?Usage: audit.sh OUTPUT.json}
inventory=$(mktemp -d "$RUNNER_TEMP/osv.XXXXXXXX")
node .github/scripts/rebar-lock.ts >"$inventory/rebar.cdx.json"

status=0
"$RUNNER_TEMP/osv-scanner" scan source --no-ignore --all-packages \
  --format json "$inventory" >"$report" || status=$?
node .github/scripts/osv-audit.ts "$report" "$status"
