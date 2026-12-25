#!/usr/bin/env bash
set -euo pipefail

# Publishes $VERSION and its docs on Hex, and waits until a person approves it there. This cannot be
# undone. rebar3 builds the package itself, so it has to have the SHA-256 of the tested one. A second
# run publishes only what is missing.
fail() {
  echo "::error::$1"
  exit 1
}
scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
rebar3 hex build package
package=$(rebar3 path --lib)/permitio/hex/permitio-$VERSION.tar
if [[ $(sha256sum "$package" | cut -d ' ' -f 1) != "$DIGEST" ]]; then
  fail 'This build differs from the tested package.'
fi

published=$(bash "$scripts/published.sh")
case $published in
'') rebar3 hex publish --wait --yes --doc-dir release/doc ;;
"$DIGEST false") rebar3 hex publish docs --wait --yes --doc-dir release/doc ;;
"$DIGEST true") echo "Hex has permitio $VERSION and its docs already." ;;
*) fail "Hex has another package as $VERSION. A version never changes, so release a new one." ;;
esac
