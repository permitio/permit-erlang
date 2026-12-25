# Security policy

## Report a vulnerability privately

Use [Report a vulnerability][report] in the **Security** tab of the repository. If the form is
unavailable, write to <support@permit.io>. Keep the details out of public issues and pull requests.

Include the version of the SDK from your `rebar.lock` or `mix.lock`, the version of Erlang/OTP, the
functions that you call, what you expected and what happened, and the shortest code that shows it.
Use synthetic users, resources and tenants. Remove API keys, authorization headers, whole replies,
customer data and private host names from logs.

If a credential was exposed, contact its owner at once, so that it can be revoked and replaced. The
report needs the file, the line and the commit, and never the credential.

## Supported versions and disclosure

| Version | Security fixes |
| --- | --- |
| 1.x | Yes, in a new version |
| A Git dependency on a commit from before 1.0.0 | No. The [migration guide](MIGRATION.md) describes the move to 1.x. |

The maintainers answer a report within 7 days. They confirm the impact privately, and release a fix
or publish an advisory within 90 days of the report. They agree on the date of the disclosure with
you. Keep the details private until then.

## Verify a release

GitHub signs which commit and which workflow each package comes from. With the [GitHub
CLI](https://cli.github.com) you can check this signature on the file that Hex serves:

```sh
curl --fail --remote-name https://repo.hex.pm/tarballs/permitio-1.0.0.tar
gh attestation verify permitio-1.0.0.tar --repo permitio/permit-erlang
```

The SHA-256 of this file is also under `pkg_hash_ext` in your `rebar.lock`, and at the end of the
entry in your `mix.lock`. Commit the lock file, so that every build takes the same package.

## Protect the client

- Keep API keys on the server, and use a separate environment of Permit for tests.
- Use `https:` for a PDP or an API that is not on the same machine.
- Take the user and the tenant from the session that your application authenticated.
- A check returns `{ok, true}` if the user may do it. Deny access for every other value. `{ok, _}`
  also matches a denial, and an error is no decision.
- Personal data and credentials in replies are functions, so that a print or a crash report does not
  show them. Do not log what they return.
- The cloud PDP does not evaluate attribute-based rules, and its reply does not say so. Use the PDP
  container if your policy has such rules.

[report]: https://github.com/permitio/permit-erlang/security/advisories/new
