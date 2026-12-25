# Working on the Permit.io Erlang SDK

The application and the Hex package are `permitio`. A module with `-moduledoc false` is internal and
can change in any version. [Contributing](CONTRIBUTING.md) has the tools and their versions. Run the
checks from the root of the repository:

```sh
rebar3 fmt --write
rebar3 as strict compile
rebar3 xref
rebar3 dialyzer
rebar3 eunit --module=permitio_users_tests,permitio_source_tests
CASES=users rebar3 eunit --module=permitio_conformance_tests
pnpm test
pnpm exec prek run --all-files
```

- The SDK needs OTP 27.3.4 and no other package. Do not use a function that only a later OTP has.
- No public function throws for a problem with a request or a reply. It returns `{error, Error}`.
  Never turn a failure or an unclear reply into a decision. See [Decisions](docs/decisions.md).
- Follow [Add an API operation](docs/adding-operations.md) to add a function. The [spec
  kit](api-specs/README.md) lists the operations. Other SDKs have the same copy, so change a shared
  file in all of them.
- Never edit `src/generated`. Change the spec kit, run `python3 api-specs/kit.py models`, and commit
  both together.
- Within a major version, keep every public function, type and key of a map. After an intended
  change, run `escript tools/api_snapshot.escript write` with OTP 29 and commit `api/permitio.txt`.
- Never make an atom from text of a reply or of a caller.
- Test calls against the local stub server: allowed and denied decisions, bad bodies and failed
  requests. Use synthetic users. Never log an API key, a whole reply or an error that is not
  cleaned.
- Do not call a real PDP or the Permit API, and do not post to Slack.
- Never publish a version on Hex, and never start or approve a release without the word of a
  maintainer. See [Publishing](PUBLISHING.md).
- To move an application to version 1.0.0, follow [MIGRATION.md](MIGRATION.md).
