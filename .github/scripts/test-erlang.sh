#!/usr/bin/env bash
set -euo pipefail

# EUnit exits successfully with zero discovered tests. Strip terminal colors from its summary.
log="$RUNNER_TEMP/eunit.log"
rebar3 eunit --cover | sed -E $'s/\033\\[[0-9;]*m//g' | tee "$log"
if ! grep -Eq '^[1-9][0-9]* tests, 0 failures$' "$log"; then
  echo "::error::Expected a nonempty EUnit run with no failed or skipped tests." >&2
  exit 1
fi
rebar3 cover --min_coverage 80
if [[ ! -s _build/test/cover/index.html ]]; then
  echo "::error::Missing EUnit coverage report." >&2
  exit 1
fi
