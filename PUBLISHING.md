# Publishing the Erlang SDK

The package is `permitio` on [Hex][hex], and its docs are on <https://permitio.hexdocs.pm>. The
[release workflow](.github/workflows/release.yml) publishes both. A push, a merge and a pull request
publish nothing.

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
   need to be an owner of the package, with two-factor authentication. The job waits three hours, and
   Hex keeps the version for [seven days][staged]. Reject it there if you do not want to release it.

| Job | What it does |
| --- | --- |
| `validate` | Checks the version, the changelog, `CI` of this commit and the environment |
| `package` | Builds the package and its docs, uses the package in two projects, and keeps both |
| Approval | A person allows the release on GitHub |
| `publish` | Repeats the checks, builds the package again, compares its SHA-256 with the tested one, and sends it to Hex with the tested docs. Then it waits for the approval on hex.pm |
| `verify` | Installs the version from Hex in both projects, compares its SHA-256 and opens its docs |
| `tag` | Signs where the package comes from, and creates the tag and the GitHub release with the notes and the package |
| `notify` | Posts the result to Slack |

The tag comes last, because the approval on hex.pm can be refused or expire. Until then, do not merge
a change of `.github/workflows`, or you have to [create the release
yourself](#create-the-release-yourself).

## If a release fails

Use **Re-run failed jobs** in the same run. GitHub allows it for 30 days. A second run of `publish`
asks for the approval on GitHub again. It publishes only what Hex does not have yet, and it never
replaces a package.

| What failed | What to do |
| --- | --- |
| `publish`, before the approval on hex.pm | Repair what the log names, and run the failed jobs again. |
| `publish`, because nobody approved in time | Hex keeps the version for seven days, and an owner can still approve it. To release it, run the failed jobs again. They send it once more, and it needs a new approval. After a late approval run them too, because `verify` and `tag` have not run. If you do not want to release it, reject it on hex.pm. |
| `publish`, because someone refused the version on hex.pm | Find the reason, and start a new run with a new commit. |
| `verify` does not find the version or its docs | Look at the [package][hex]. If they are there, run the failed jobs again. |
| `verify` finds another package | Do not announce the version. Find the reason, and release a new version. |
| `tag` | The version is out and good. Run the failed jobs again. If a workflow on `main` has changed since the released commit, [create the release yourself](#create-the-release-yourself) first. |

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

To withdraw a version within one hour after its publication, or within 24 hours after the first
version of all:

```sh
rebar3 hex publish --revert 1.1.0
```

Later, release a fixed version first. Then mark the bad one, so that rebar3 and Mix warn everyone
who has it:

```sh
rebar3 hex retire permitio 1.1.0 invalid --message "Use 1.1.1"
```

The reason is `security` for a vulnerability. Publish a [security advisory][advisories] for it too.

## Maintainer setup

An administrator of the repository and a future owner of the package do these steps once, in this
order. `validate` stops until step 1 is done.

1. **Environment `hex`.** In **Settings**, **Environments**, create `hex`:
   - Required reviewers: the team of the maintainers. Leave **Prevent self-review** off, because the
     team is small.
   - Turn **Allow administrators to bypass** off.
   - Deployment branches: **Selected branches**, with `main` only.
2. **The first version.** Hex creates a package only for a person. Set the version `1.0.0-rc.1`,
   merge it and rehearse it. Then publish it from a clean checkout of this commit, with OTP 28:

   ```sh
   rebar3 hex user auth
   rebar3 hex publish --dry-run
   rebar3 hex publish
   rebar3 hex user deauth
   ```

   The account belongs to a named person and has two-factor authentication. Afterwards create the
   tag:

   ```sh
   gh release create 1.0.0-rc.1 --repo permitio/permit-erlang --target <commit> --prerelease \
     --title 1.0.0-rc.1 --notes "The first release candidate."
   ```

3. **Second owner.** Add one, so that the package never depends on one account:
   `rebar3 hex owner add permitio <user name on Hex> --level full`.
4. **Workload Identity.** On the page of the package, open **Settings**, **Workload identities**, and
   add one with the repository owner `permitio`, the repository `permit-erlang`, the workflow
   `release.yml` and the environment `hex`. Only a full owner with two-factor authentication can do
   this. A transfer of the package removes the entry.
5. **Approval on hex.pm.** Check that [staged publishing][staged] is on for the package, as it is for
   each new one. Without it, a version is there for everyone as soon as the workflow sends it.
6. **1.0.0.** Set the version `1.0.0`, merge it, rehearse it and release it with the workflow.

The rule for `main` requires the check `CI`, the last job of the [CI
workflow](.github/workflows/ci.yml), which waits for the others. A new job needs no change of the
rule.

[advisories]: https://github.com/permitio/permit-erlang/security/advisories
[hex]: https://hex.pm/packages/permitio
[identity]: https://hex.pm/docs/workload-identity
[staged]: https://hex.pm/docs/publish#staged-publishing
