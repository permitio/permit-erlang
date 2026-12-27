#!/usr/bin/env bash
set -euo pipefail

# Prints the SHA-256 of the package that Hex has as $VERSION, and true or false for its docs. It
# prints nothing for a version that is not there, and fails if it cannot know.
reply=$(curl --silent --show-error --proto '=https' --retry 3 --max-time 30 \
  --write-out '\n%{http_code}' "https://hex.pm/api/packages/permitio/releases/$VERSION")
case ${reply##*$'\n'} in
200) jq -er '"\(.checksum | select(test("^[0-9a-f]{64}$"))) \(.has_docs | booleans)"' \
  <<<"${reply%$'\n'*}" ;;
404) ;;
*)
  echo "::error::Hex answered ${reply##*$'\n'} for permitio $VERSION." >&2
  exit 1
  ;;
esac
