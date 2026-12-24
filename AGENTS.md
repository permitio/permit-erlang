# Erlang client development

Use Erlang/OTP 29.2 and rebar3 3.28.1. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup.

- Build with `rebar3 compile`. Check formatting with `rebar3 fmt --check` and apply it with
  `rebar3 fmt --write`. Run `rebar3 xref`, `rebar3 dialyzer`, `rebar3 eunit --cover` and
  `rebar3 cover --min_coverage 80` before review.
- Preserve public arities, paths and serialized field names across changes to generated code.
  Exercise success and failure cases using loopback HTTP fixtures and synthetic credentials.
- Review package versions and checksums in `rebar.lock` when changing `rebar.config`.
- Keep authorization headers, API keys and raw response bodies out of logs and examples.
  Never turn untrusted JSON keys into new atoms.
- Keep GitHub Actions pinned to verified commits with version comments. Test Slack messages
  with `dry-run: true` of the shared action, without a post. Run `pnpm test` and
  `node_modules/.bin/prek run --all-files` for workflow changes.
- Keep local build products, IDE files and tooling caches out of Git.
