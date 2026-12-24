# Contributing to the Erlang client

Start from `main` and work on a feature branch. Read the [code of conduct](CODE_OF_CONDUCT.md).
Report security problems [privately](SECURITY.md).

## Build and test

Use Erlang/OTP 29.2 with rebar3 3.28.1. Run these commands from the repository root.

```sh
rebar3 compile
rebar3 fmt --check
rebar3 xref
rebar3 dialyzer
rebar3 eunit --cover
rebar3 cover --min_coverage 80
```

Apply formatting with `rebar3 fmt --write`. Test request paths, JSON, query parameters and failure
responses against a local stub. Use fake credentials throughout. Test changes to a shared
request function on more than one API module.

## Change the client

- The application name is `openapi`. API modules build requests, model modules describe wire
  values and [openapi_utils](src/openapi_utils.erl) handles the HTTP exchange.
- Preserve exported function names and arities. Document changes to request options, return
  tuples and decoded JSON keys in [the README](README.md).
- The `.openapi-generator` directory records the original generator output. Check any regenerated
  code against the maintained client, especially authentication, paths and JSON decoding.
- Review `rebar.config` and `rebar.lock` together. Check direct and transitive changes, including
  the package versions and checksums. Explain why a new dependency is necessary.

## Verify the workflow tools

Use the Node.js and pnpm versions pinned in [package.json](package.json).
The scripts also use Git, Bash, jq and OpenSSL. The first hook run fetches pinned tools.

```sh
pnpm audit --audit-level=moderate
pnpm install --frozen-lockfile --ignore-scripts
node_modules/.bin/prek install
node_modules/.bin/prek run --all-files
pnpm test
```

The [weekly security workflow](.github/workflows/security.yml) checks Hex packages, audits
workflow dependencies and scans Git history with redaction. For the Hex audit, the workflow
builds a temporary CycloneDX inventory from `rebar.lock` and checks that OSV-Scanner reports
every package and version. Reproduce the scan on Linux x86-64 or macOS arm64 with these commands.

```sh
export RUNNER_TEMP="$(mktemp -d)"
bash .github/scripts/install-osv.sh
bash .github/scripts/audit.sh "$RUNNER_TEMP/osv.json"
```

The audit exits with 0 for a complete clean scan, 1 for findings and 2 for an incomplete scan.

The workflows post to Slack with the shared action `slack-notify` of
[permitio/actions](https://github.com/permitio/actions). The `config` of the step says what
the message reports. With `dry-run: true` the action posts nothing and has the message in
its output `payload`. Do not print the message of the security scan in a public log.

## Open a pull request

Explain the behavior change, compatibility impact and how you tested it. Include a small
reproducer for a bug fix. Remove credentials and private response data from logs or examples.
The repository has no automated package publication workflow.
