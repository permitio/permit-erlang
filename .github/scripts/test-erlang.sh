#!/usr/bin/env bash
set -euo pipefail

# Runs all tests. EUnit also succeeds if it finds none, so it needs at least $FEWEST_TESTS here, and
# none may be skipped or cancelled. The profile `ci` ends the run at the first failure. With
# $COVERAGE, the tests cover this many percent of the code.
log=$RUNNER_TEMP/eunit.log
commands=(as ci eunit)
if [[ -n $COVERAGE ]]; then
  commands=(as ci 'do' eunit '--cover,' cover --verbose "--min_coverage=$COVERAGE")
fi
# The terminal colors would hide the summary.
rebar3 "${commands[@]}" | sed -E $'s/\033\\[[0-9;]*m//g' | tee "$log"
passed=$(sed -nE 's/^([0-9]+) tests, 0 failures$/\1/p' "$log")
if [[ -z $passed ]]; then
  echo '::error::Expected a summary of EUnit without failed, skipped or cancelled tests.'
  exit 1
fi
if ((passed < FEWEST_TESTS)); then
  echo "::error::Only $passed tests ran, and not $FEWEST_TESTS. See FEWEST_TESTS in ci.yml."
  exit 1
fi
