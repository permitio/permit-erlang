# Contributing to the Permit.io Erlang SDK

Open a pull request against `main`. Describe the change, what it means for an application that uses
the SDK, and how you tested it. Add a test for each fix. Follow the [code of
conduct](CODE_OF_CONDUCT.md), and report vulnerabilities [privately](SECURITY.md).

## Set up a checkout

You need:

- Erlang/OTP 27.3.4 or later, 28 or 29, and rebar3 3.28.1. The snapshot of the public API needs OTP
  29, and the docs need OTP 26 to 28.
- Python 3.11 or later for the [spec kit](api-specs/README.md) and the tests that use it
- Git, Bash, curl and `jq`
- Node.js and pnpm in the versions of [package.json](package.json), only for the workflow scripts in
  [.github/scripts](.github/scripts/) and for the Git hooks
- Elixir 1.18 or later, only to try the package in a Mix project

Run these commands from the root of the repository:

```sh
rebar3 compile
pnpm install --frozen-lockfile --ignore-scripts
pnpm exec prek install
```

## Check a change

```sh
rebar3 fmt --write
rebar3 as strict compile
rebar3 xref
rebar3 dialyzer
rebar3 eunit --module=permitio_users_tests
rebar3 eunit
pnpm exec prek run --all-files
```

`rebar3 eunit` runs all tests, which takes some minutes. They need no API key and no network,
because a server on your machine answers them. Never print an API key, a whole reply or an error
that is not cleaned, and use synthetic users in tests.

| Folder | Contents |
| --- | --- |
| `src` | The SDK. A module with `-moduledoc false` is internal, and can change in any version. |
| `src/generated` | Written by `python3 api-specs/kit.py models` from the spec. Do not edit it. |
| `api-specs` | The pinned API specs, the list of operations, and the wire cases that other SDKs have too |
| `test` | The tests. `permitio_conformance_tests` plays the wire cases against the SDK. |
| `examples` | One small program for each service |
| `docs` | Guides |
| `tools` | Tools for the build and for CI |
| `tools/consumer` | Two small projects that use the package, one for rebar3 and one for Mix |

- To add a function for an operation of the API, follow [Add an API
  operation](docs/adding-operations.md).
- A change of the public API changes `api/permitio.txt`. After an intended one, run `escript
  tools/api_snapshot.escript write` with OTP 29, and review the difference. Within a major version,
  a public function, a type and the key of a map stay as they are.
- The package has all files of `src` and the few others that [rehearse.sh](tools/rehearse.sh) lists.
  `bash tools/rehearse.sh` builds it and uses it in the two projects of `tools/consumer`.
- `bash tools/docs.sh` builds the pages of `permitio.hexdocs.pm` in `doc`. It fails if ExDoc warns.
  [reference.yml](.github/workflows/reference.yml) publishes the same pages on GitHub Pages. A page
  can link a file of the repository only by its whole address on GitHub, unless the file is a page
  itself. `rebar.config` lists the pages.
- Leave an empty line between a `-type` and a comment below it. EDoc, which ExDoc runs first, takes
  such a comment as the text of that type and cannot read a backtick in it.
- `rebar.config` also applies when the package is compiled in the project of a user. An option for
  our builds only belongs into the profile `test`, `ci` or `strict`.

`CI` runs the tests on OTP 27.3.4 and on the newest patch of OTP 27, 28 and 29. The tests have to
cover 95% of the code that is not generated. `FEWEST_TESTS` in [ci.yml](.github/workflows/ci.yml) is
the number of tests that must run, because EUnit also succeeds without any. Raise it when you add
many.

## Dependencies

The SDK needs no other package, so `rebar.lock` is empty. A scan in `CI` and each week checks it,
together with the plugins of rebar3, the workflow tools and the Git history. To run the scan of the
Hex packages on Linux x86-64 or macOS arm64:

```sh
export RUNNER_TEMP="$(mktemp -d)"
bash .github/scripts/install-osv.sh
bash .github/scripts/audit.sh "$RUNNER_TEMP/osv.json"
```

It exits with 0 without an advisory, 1 with one, and 2 if the scan is not complete.

Dependabot opens pull requests for npm, GitHub Actions and the Git hooks. It does not know these
versions, so update them by hand, and take none that is less than a week old:

- Erlang/OTP, Elixir and rebar3 in the workflows. All jobs use versions that the job `test` has.
  When a release candidate of the next OTP is there, add it to `test` with `continue-on-error`.
- the plugins `erlfmt`, `rebar3_ex_doc` and `rebar3_hex` in `rebar.config`
- Gitleaks in [install-gitleaks.sh](.github/scripts/install-gitleaks.sh), OSV-Scanner in
  [install-osv.sh](.github/scripts/install-osv.sh), and zizmor in `ci.yml`

## Workflows

The rule for `main` requires the check `CI` alone, which waits for every other job of its workflow.
The first test that fails ends its job, and the first job that fails stops the others. The log of
`CI` names it. Each week, `security.yml` scans the dependencies and the history, and
`spec-drift.yml` compares the published API specs with the pinned ones.

The workflows post to Slack with the shared action `slack-notify` of
[permitio/actions](https://github.com/permitio/actions). The `config` of the step says what the
message reports. With `dry-run: true` the action posts nothing and has the message in its output
`payload`. Do not print the message of the security scan in a public log.

A merge into `main` publishes nothing. See [Publishing](PUBLISHING.md) for the maintainers' steps.
