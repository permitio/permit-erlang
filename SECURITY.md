# Security policy

## Supported code

Maintainers address security fixes on `main`. This repository has no published release line.
Include the exact commit, Erlang/OTP version and relevant dependency versions in a report.

## Report a vulnerability

Use [GitHub private vulnerability reporting][report]. If private reporting is unavailable,
contact <support@permit.io> to arrange a confidential conversation. Keep details out of public
pull requests and issues.

Describe the expected behavior, what happened, the security impact and a minimal way to
reproduce the issue. Use synthetic test data. Remove API keys, authorization headers,
customer identifiers and private response bodies from your examples and logs.

## Disclosure process

Maintainers review the report privately and agree on a disclosure timeline with the reporter
during triage. After confirmation, maintainers work on a fix or mitigation. Please coordinate
publication of technical details so users can apply the fix first. Include the affected and
corrected revisions in the advisory.

[report]: https://github.com/permitio/permit-erlang/security/advisories/new
