# Publishing the Erlang SDK

The package is `permitio` on [Hex][hex], and its docs are on <https://permitio.hexdocs.pm>. The
[release workflow](.github/workflows/release.yml) publishes both. A push, a merge and a pull request
publish nothing. The package belongs to the organization `permitio` on Hex, and not to a person.

Hex trusts this workflow without a token of ours ([Workload Identity][identity]). Two approvals come before each
version: one on GitHub, before the workflow can ask Hex, and one on hex.pm, before the version is
there for everyone. A version can be reverted for one hour only. After that, the fix of a bad
version is a new version.

## Prepare a release

1. Set the version in `src/permitio.app.src` and in `src/permitio_config.erl`, such as `1.1.0`. A
   release candidate has its whole version there, such as `1.1.0-rc.1`, because Hex takes the
   version from the first file.
2. Write the notes in the changelog under a heading with this version, such as `## 1.1.0`. A
   candidate has the notes of its final version. Use whole addresses for links, because the page of
   the release shows the same text.
3. Merge to `main` and wait until `CI` is green.
4. [Rehearse](#rehearse-a-release), then release.

rebar3 and Mix do not take a candidate for a requirement such as `~> 1.0`, so only those who name it
get it.

## Rehearse a release

```sh
gh workflow run release.yml --repo permitio/permit-erlang --ref main -f version=1.1.0
```

This checks the version, the changelog, `CI` and the environment. Then it builds the package and its
docs, compares the files with the list in `tools/rehearse.sh`, and uses the package in the two
projects in `tools/consumer`, one for rebar3 and one for Mix. Each makes three calls against a local
server. A rehearsal publishes nothing, needs no approval and posts nothing to Slack. The summary of
the run has the SHA-256 of the package.

The check of the package runs on your machine too. It needs rebar3, Python 3.11 or later and `jq`,
and it leaves out the Mix project if Elixir is not there:

```sh
bash tools/rehearse.sh
```

## Release

```sh
gh workflow run release.yml --repo permitio/permit-erlang --ref main -f version=1.1.0 -f publish=true
```

1. Open the run and look at the results of `validate` and `package`.
2. Choose **Review deployments** and approve the environment `hex`. Whoever starts a release may
   approve it.
3. The log of the job `publish` shows the address of the version on hex.pm and the SHA-256 of the
   package. Compare it with the one in the summary of the run, and approve the version there. You
   need to be an administrator of the organization `permitio` on Hex, with two-factor
   authentication. The job waits three hours, and Hex keeps the version for [seven days][staged].
   Reject it there if you do not want to release it.

| Job | What it does |
| --- | --- |
| `validate` | Checks the version, the changelog, `CI` of this commit and the environment |
| `package` | Builds the package and its docs, uses the package in two projects, and keeps both |
| Approval | A person allows the release on GitHub |
| `publish` | Repeats the checks, builds the package again, compares its SHA-256 with the tested one, and sends it to Hex with the tested docs. Then it waits for the approval on hex.pm |
| `verify` | Installs the version from Hex in both projects, compares its SHA-256 and opens its docs |
| `tag` | Signs where the package comes from, and creates the tag and the GitHub release with the notes and the package |
| `reference` | Publishes the docs of a final version on [GitHub Pages](#the-docs-on-github-pages) too |
| `notify` | Posts the result to Slack |

The tag comes after the approval on hex.pm, because that can be refused or expire. Until the tag is
there, do not merge a change of `.github/workflows`, or you have to [create the release
yourself](#create-the-release-yourself).

## If a release fails

Use **Re-run failed jobs** in the same run. GitHub allows it for 30 days. A second run of `publish`
asks for the approval on GitHub again. It publishes only what Hex does not have yet, and it never
replaces a package.

| What failed | What to do |
| --- | --- |
| `publish`, before the approval on hex.pm | Repair what the log names, and run the failed jobs again. |
| `publish`, because nobody approved in time | Hex keeps the version for seven days, and an administrator of the organization can still approve it. To release it, run the failed jobs again. They send it once more, and it needs a new approval. After a late approval run them too, because `verify` and `tag` have not run. If you do not want to release it, reject it on hex.pm. |
| `publish`, because someone refused the version on hex.pm | Find the reason, and start a new run with a new commit. |
| `verify` does not find the version or its docs | Look at the [package][hex]. If they are there, run the failed jobs again. |
| `verify` finds another package | Do not announce the version. Find the reason, and release a new version. |
| `tag` | The version is out and good. Run the failed jobs again. If a workflow on `main` has changed since the released commit, [create the release yourself](#create-the-release-yourself) first. |
| `reference` | The version is out and good. Run the failed jobs again, or [publish the site again](#the-docs-on-github-pages). |

### Create the release yourself

GitHub does not let a workflow create the release of a commit whose files in `.github/workflows`
differ from those on `main`. A maintainer can create it. In a clean checkout of the released commit,
get the package of the run, and compare its SHA-256 with the one in the summary of the run:

```sh
gh run download <number of the run> --repo permitio/permit-erlang --name release --dir release
sha256sum release/permitio-1.1.0.tar
```

Then create the tag and the release as the workflow does:

```sh
gh auth refresh --scopes workflow
export VERSION=1.1.0 GITHUB_REPOSITORY=permitio/permit-erlang
export GITHUB_SHA="$(git rev-parse HEAD)"
bash .github/scripts/tag-release.sh
```

Run the failed jobs again after that. `tag` signs the package, and finds the release.

### Withdraw a version

This needs an administrator of the organization, who signs in first. Hex asks for a two-factor code
for each change:

```sh
rebar3 hex user auth
```

Within one hour after its publication, a version can be taken back:

```sh
rebar3 hex publish --revert 1.1.0
```

Later, release a fixed version first. Then mark the bad one, so that rebar3 and Mix warn everyone
who has it:

```sh
rebar3 hex retire permitio 1.1.0 invalid --message "Use 1.1.1"
```

The reason is `security` for a vulnerability. Publish a [security advisory][advisories] for it too.

Sign out afterwards with `rebar3 hex user deauth`.

## The docs on GitHub Pages

<https://permitio.github.io/permit-erlang/> has the same pages as <https://permitio.hexdocs.pm>, for
the newest final version only. The [reference workflow](.github/workflows/reference.yml) builds them
from the tag that GitHub marks as "Latest". To publish them again:

```sh
gh workflow run reference.yml --repo permitio/permit-erlang --ref main
```

`bash tools/docs.sh` builds the same pages in `doc`. `CI` runs it too.

## Maintainer setup

A release needs these settings. The first three are on GitHub, and an administrator of the
repository can change them. The others are on Hex, and need an administrator of the organization
with two-factor authentication.

1. **Environment `hex`.** In **Settings**, **Environments**. `validate` stops without the reviewers,
   the list of branches or the ban on a bypass:
   - Required reviewers: the team of the maintainers. Leave **Prevent self-review** off, because the
     team is small.
   - **Allow administrators to bypass** is off.
   - Deployment branches: **Selected branches**, with `main` only.
2. **GitHub Pages.** In **Settings**, **Pages**, the source is **GitHub Actions**. The environment
   `github-pages` allows `main` only.
3. **Immutable releases.** Leave them on in the general settings, because the site is built only
   from a release that GitHub signed.
4. **Organization `permitio`.** It owns the package, on the free plan for public packages. Keep at
   least two people with the role `admin` in [its dashboard][organizations], so that the package
   never depends on one account. Both are named people with two-factor authentication. [Require
   it][tfa] for all members, on the page **Members** of the organization.
5. **Workload Identity.** In the dashboard of the organization, **Workload identities** has [one for
   the release workflow][identity], with the role `write`, for the public package `permitio` and no
   private packages. It has the repository owner `permitio`, the repository `permit-erlang`, the
   workflow `release.yml` and the environment `hex`. A transfer of the package to another owner
   removes it, and then the workflow cannot publish until you add it again.
6. **Approval on hex.pm.** [Staged publishing][staged] is on in **Settings**, **Staged publishing**
   of the package. Without it, a version is there for everyone as soon as the workflow sends it.

The rule for `main` requires the check `CI`, the last job of the [CI
workflow](.github/workflows/ci.yml), which waits for the others. A new job needs no change of the
rule.

[advisories]: https://github.com/permitio/permit-erlang/security/advisories
[hex]: https://hex.pm/packages/permitio
[identity]: https://hex.pm/docs/workload-identity
[organizations]: https://hex.pm/dashboard/orgs
[staged]: https://hex.pm/docs/publish#staged-publishing
[tfa]: https://hex.pm/docs/organization-tfa
