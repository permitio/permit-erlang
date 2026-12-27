#!/usr/bin/env bash
set -euo pipefail

# Tests what a release of $VERSION would publish, and puts the package and its docs in the folder
# release. The output `digest` has the SHA-256 of the package. It publishes nothing.
scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bash tools/rehearse.sh
bash tools/docs.sh
rebar3 hex publish --dry-run --yes --doc-dir doc

mkdir release
cp "$(rebar3 path --lib)/permitio/hex/permitio-$VERSION.tar" release
cp -R doc release/doc
digest=$(sha256sum "release/permitio-$VERSION.tar" | cut -d ' ' -f 1)
published=$(bash "$scripts/published.sh")
if [[ -n $published && $published != "$digest "* ]]; then
  echo "::error::Hex has another package as $VERSION. A version never changes, so release a new one."
  exit 1
fi
echo "digest=$digest" >>"$GITHUB_OUTPUT"
echo "The SHA-256 of permitio $VERSION is \`$digest\`." >>"$GITHUB_STEP_SUMMARY"
