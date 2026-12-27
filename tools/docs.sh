#!/usr/bin/env bash
set -euo pipefail

# Builds the pages of permitio.hexdocs.pm, which are on GitHub Pages too, in the folder doc. It
# fails if ExDoc has a warning, such as one about a link to a function that is not there.
cd "$(dirname "${BASH_SOURCE[0]}")/.."
log=$(mktemp)
rebar3 ex_doc 2>&1 | tee "$log"
if grep -q 'warning:' "$log"; then
  echo '::error::ExDoc has a warning, see above.'
  exit 1
fi
if [[ ! -s doc/index.html ]]; then
  echo '::error::ExDoc wrote no pages.'
  exit 1
fi
