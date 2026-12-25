#!/usr/bin/env bash
set -euo pipefail

# Creates the tag and the GitHub release of $VERSION at this commit, with the notes of the changelog
# and the published package. A second run finds them and changes nothing.
fail() {
  echo "::error::$1"
  exit 1
}
scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
commit=$(bash "$scripts/release-tag.sh")
if [[ -n $commit && $commit != "$GITHUB_SHA" ]]; then
  fail "The tag $VERSION is at the commit $commit, and not at the released one."
fi
if ! gh release view "$VERSION" --repo "$GITHUB_REPOSITORY" >/dev/null; then
  notes=$(bash "$scripts/release-notes.sh" "$VERSION")
  marks=()
  if [[ $VERSION == *-* ]]; then marks=(--prerelease); fi
  gh release create "$VERSION" "release/permitio-$VERSION.tar" --repo "$GITHUB_REPOSITORY" \
    --target "$GITHUB_SHA" --title "$VERSION" --notes-file - ${marks[@]+"${marks[@]}"} <<<"$notes"
fi
if [[ $(bash "$scripts/release-tag.sh") != "$GITHUB_SHA" ]]; then
  fail "The tag $VERSION is not at the commit $GITHUB_SHA."
fi
echo "Created the release $VERSION"
