#!/usr/bin/env bash
set -euo pipefail

# OSV-Scanner understands Hex package URLs in CycloneDX but lacks a rebar.lock extractor.
report=${1:?Usage: audit.sh OUTPUT.json}
inventory=$(mktemp -d "$RUNNER_TEMP/osv.XXXXXXXX")/rebar.cdx.json
rebar3 plugins list
escript tools/dev_packages.escript _build/default/plugins >"$inventory"

status=0
"$RUNNER_TEMP/osv-scanner" scan source --no-ignore --all-packages \
  --format json "$(dirname "$inventory")" >"$report" || status=$?
node .github/scripts/osv-audit.ts "$report" "$status" "$inventory"
