#!/usr/bin/env bash
set -euo pipefail

# Uses the package in copies of the projects in tools/consumer, one for rebar3 and one for Mix. Each
# makes three calls against the stub server of the spec kit. CI also needs Mix. It changes nothing
# here.
if [[ $# -lt 1 || $# -gt 2 || (-d $1 && $# -ne 1) || (! -d $1 && $# -ne 2) ]]; then
  echo 'Usage: bash tools/consumer.sh <folder with an unpacked package>' >&2
  echo '       bash tools/consumer.sh <version on Hex> <SHA-256 of that package>' >&2
  exit 2
fi
fail() {
  echo "::error::$1"
  exit 1
}
if [[ -d $1 ]]; then
  package=$(cd "$1" && pwd)
else
  package=
  version=$1
  digest=$2
fi
cd "$(dirname "${BASH_SOURCE[0]}")/.."
work=$(mktemp -d)
cp -R tools/consumer/. "$work"

# Replaces the requirement of the package in a copied file.
requirement='"~> 1.0"'
require() {
  text=$(<"$work/$1")
  if [[ $text != *"$requirement"* ]]; then fail "tools/consumer/$1 does not have $requirement."; fi
  printf '%s\n' "${text/"$requirement"/$2}" >"$work/$1"
}

# Checks that a lock file has the package that was tested.
locked() {
  if ! grep -qiF "\"$digest\"" "$work/$1"; then
    fail "Hex serves another package as $version. Do not announce it, and find the reason."
  fi
}

# Any value works, because the key goes only to the processes below.
export PERMIT_API_KEY=example ERL_CRASH_DUMP_BYTES=0
python3 -B api-specs/kit.py stub >"$work/urls" &
stub=$!
trap 'kill "$stub"' EXIT
for _ in {1..100}; do
  if [[ -s $work/urls ]]; then break; fi
  sleep 0.1
done
control=$(jq -er .control "$work/urls")
PERMIT_API_URL=$(jq -er .api "$work/urls")
PERMIT_PDP_URL=$(jq -er .pdp "$work/urls")
export PERMIT_API_URL PERMIT_PDP_URL

# Runs a command with each call, and compares what it prints and what the server got.
use() {
  while read -r call case; do
    curl --fail --silent --show-error --output /dev/null \
      --data "{\"id\": \"$case\"}" "$control/case"
    "$@" "$call" </dev/null
    curl --fail --silent --show-error "$control/requests" |
      jq -r '.requests[] | "\(.method) \(.target)"'
  done >"$work/output" <<'END'
check permit.check/required
sync users.sync/all
list users.list/required
END
  diff - "$work/output" <<'END'
john may read the budget: true
POST /allowed
ann@example.com is new: true
PUT /v2/facts/p/e/users/item-1
the address of item-1: none
GET /v2/facts/p/e/users?page=1
END
}

with_rebar3() {
  ERL_LIBS=$work/rebar3/_build/default/checkouts:$work/rebar3/_build/default/lib \
    erl -noinput -s consumer main "$1" -s init stop
}
if [[ -n $package ]]; then
  mkdir "$work/rebar3/_checkouts"
  cp -R "$package" "$work/rebar3/_checkouts/permitio"
else
  require rebar3/rebar.config "\"$version\""
fi
(cd "$work/rebar3" && REBAR_BASE_DIR=_build rebar3 compile)
if [[ -z $package ]]; then locked rebar3/rebar.lock; fi
use with_rebar3
echo 'Used the package in the rebar3 project.'

if ! command -v mix >/dev/null; then
  if [[ ${CI:-} == true ]]; then fail 'Mix is not installed.'; fi
  echo 'Mix is not installed, so the Mix project was not used.'
  exit 0
fi
with_mix() {
  (cd "$work/mix" && mix run --no-deps-check --no-compile -e "Consumer.main(\"$1\")")
}
if [[ -n $package ]]; then
  require mix/mix.exs "path: \"$package\""
else
  require mix/mix.exs "\"$version\""
fi
export MIX_ENV=prod
(cd "$work/mix" && mix deps.get && mix deps.compile && mix compile --warnings-as-errors)
if [[ -z $package ]]; then locked mix/mix.lock; fi
use with_mix
echo 'Used the package in the Mix project.'
