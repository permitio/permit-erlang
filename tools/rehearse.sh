#!/usr/bin/env bash
set -euo pipefail

# Builds the package as a release does, looks at its files and uses it in two small projects. The
# last line has the SHA-256 and the path of the package. It publishes nothing.
cd "$(dirname "${BASH_SOURCE[0]}")/.."
fail() {
  echo "::error::$1"
  exit 1
}
work=$(mktemp -d)
rebar3 hex build package
version=$(sed -nE 's/^ *\{vsn, "([^"]+)"\},$/\1/p' src/permitio.app.src)
package=$(rebar3 path --lib)/permitio/hex/permitio-$version.tar
mkdir "$work/outer" "$work/permitio"
tar -xf "$package" -C "$work/outer"
tar -xzf "$work/outer/contents.tar.gz" -C "$work/permitio"

# Each file of src belongs to the package. A new file elsewhere has to be added here.
{
  git ls-files src
  cat <<'END'
CHANGELOG.md
LICENSE
MIGRATION.md
README.md
rebar.config
rebar.lock
END
} | LC_ALL=C sort >"$work/expected"
(cd "$work/permitio" && find . ! -type d | cut -c 3- | LC_ALL=C sort) >"$work/files"
if ! diff "$work/expected" "$work/files"; then
  fail 'The package has other files than src and the list in tools/rehearse.sh.'
fi

# These options also count when the package is compiled in the project of a user.
if ! erl -noinput -eval '
  {ok, Config} = file:consult(hd(init:get_plain_arguments())),
  Strict = lists:member(warnings_as_errors, proplists:get_value(erl_opts, Config, [])),
  halt(case Strict of true -> 1; false -> 0 end).' -extra "$work/permitio/rebar.config"; then
  fail 'A warning of a later OTP would stop the build of a user. See erl_opts in rebar.config.'
fi

bash tools/consumer.sh "$work/permitio"
sha256sum "$package"
