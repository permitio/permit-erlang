#!/usr/bin/env bash
set -euo pipefail

# Checks that Hex has the tested package and its docs as $VERSION, and uses the package from there.
# It waits up to 20 minutes for Hex.
fail() {
  echo "::error::$1"
  exit 1
}
scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
published=
for _ in {1..80}; do
  published=$(bash "$scripts/published.sh") || published=
  if [[ $published == *' true' ]]; then break; fi
  sleep 15
done
case $published in
"$DIGEST true") ;;
"$DIGEST false") fail "Hex has no docs of $VERSION. Run the job that publishes again." ;;
'') fail "Hex does not have $VERSION yet. Look at https://hex.pm/packages/permitio." ;;
*) fail "Hex has another package as $VERSION. Do not announce it, and find the reason." ;;
esac
bash tools/consumer.sh "$VERSION" "$DIGEST"
curl --fail --silent --show-error --location --proto '=https' --output /dev/null --max-time 30 \
  --retry 20 --retry-delay 15 --retry-all-errors "https://permitio.hexdocs.pm/$VERSION/"
echo "Hex has permitio $VERSION and its docs."
