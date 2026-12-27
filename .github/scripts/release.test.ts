import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test, type TestContext } from 'node:test';
import { parse } from 'yaml';

const HERE = 'a'.repeat(40);
const OTHER = 'b'.repeat(40);
const REPOSITORY = 'repos/example/erlang';
const PACKAGE = 'the package';
const DIGEST = createHash('sha256').update(PACKAGE).digest('hex');
const OTHER_DIGEST = 'd'.repeat(64);

/** What the stand-in for `gh` answers: the end of a request, and the JSON for it. */
type Answers = Record<string, unknown>;

/** Answers as GitHub does, writes down each command, and creates the tag of a new release. */
const GH = `#!/usr/bin/env bash
set -euo pipefail
echo "$*" >>"$FOLDER/commands"
case "$1 $2" in
'api '*) answer=$FOLDER/answers/\${2//[^a-z0-9]/_} ;;
'release create')
  cat >"$FOLDER/notes"
  if [[ -n \${REFUSED-} ]]; then exit 1; fi
  if [[ -n \${CREATED-} ]]; then
    printf '[{"ref": "refs/tags/%s", "object": {"sha": "%s"}}]' "$3" "$CREATED" >"$FOLDER/tags"
    cp "$FOLDER/tags" "$FOLDER/answers/"*matching_refs*
  fi
  exit ;;
*) answer=$FOLDER/answers/release ;;
esac
if [[ ! -e $answer ]]; then
  echo '{"message": "Not Found"}'
  exit 1
fi
cat "$answer"
`;

/** Builds the package as rebar3 does, and writes down each command. */
const REBAR3 = `#!/usr/bin/env bash
set -euo pipefail
echo "rebar3 $*" >>"$FOLDER/commands"
case "$*" in
'hex build package')
  mkdir -p lib/permitio/hex
  printf '%s' "\${BUILT-${PACKAGE}}" >"lib/permitio/hex/permitio-$VERSION.tar" ;;
'path --lib') printf lib ;;
esac
`;

/** Answers as Hex does. Each request for a version reads the next reply, and then the last one. */
const CURL = `#!/usr/bin/env bash
set -euo pipefail
echo "\${@: -1}" >>"$FOLDER/requests"
if [[ "$*" != *--write-out* ]]; then exit; fi
number=$(grep -c /releases/ "$FOLDER/requests")
while [[ ! -e $FOLDER/reply$number ]]; do number=$((number - 1)); done
cat "$FOLDER/reply$number"
`;

function project(context: TestContext, answers: Answers = {}) {
  const folder = mkdtempSync(join(tmpdir(), 'erlang-release-'));
  context.after(() => rmSync(folder, { recursive: true }));
  for (const name of ['answers', 'bin', 'src', 'tools', 'doc']) mkdirSync(join(folder, name));
  const write = (name: string, text: string) => writeFileSync(join(folder, name), text);
  const stub = (name: string, body: string) => {
    writeFileSync(join(folder, 'bin', name), body, { mode: 0o700 });
  };
  stub('gh', GH);
  stub('rebar3', REBAR3);
  stub('curl', CURL);
  stub('sleep', '#!/usr/bin/env bash\necho "$1" >>"$FOLDER/waits"\n');
  for (const [name, answer] of Object.entries(answers)) {
    const file = name === 'release' ? name : `${REPOSITORY}/${name}`.replaceAll(/[^a-z0-9]/gu, '_');
    write(join('answers', file), JSON.stringify(answer));
  }
  const declare = (app: string, client = app) => {
    write('src/permitio.app.src', `{application, permitio, [\n    {vsn, "${app}"},\n]}.\n`);
    write(
      'src/permitio_config.erl',
      `-module(permitio_config).\n-define(VERSION, ~"${client}").\n`,
    );
  };
  declare('1.2.0');
  write('tools/rehearse.sh', 'rebar3 hex build package\n');
  write('tools/docs.sh', 'echo page >doc/index.html\n');
  write('tools/consumer.sh', 'echo "consumer $*" >>"$FOLDER/commands"\n');
  const changes = '# Changelog\n\n## 1.2.0\n\n- New.\n  More.\n\n## 1.1.0\n\n- Old.\n\n## 1.0.0\n';
  write('CHANGELOG.md', changes);
  const read = (name: string) => {
    const file = join(folder, name);
    return existsSync(file) ? readFileSync(file, 'utf8') : '';
  };
  const run = (script: string, env: Record<string, string> = {}, ...args: string[]) =>
    spawnSync('bash', [join(import.meta.dirname, script), ...args], {
      cwd: folder,
      encoding: 'utf8',
      env: {
        PATH: `${join(folder, 'bin')}:${process.env['PATH']}`,
        DIGEST,
        FOLDER: folder,
        GITHUB_OUTPUT: join(folder, 'output'),
        GITHUB_REF: 'refs/heads/main',
        GITHUB_REPOSITORY: 'example/erlang',
        GITHUB_SHA: HERE,
        GITHUB_STEP_SUMMARY: join(folder, 'summary'),
        VERSION: '1.2.0',
        ...env,
      },
    });
  return { declare, read, run, write };
}

const tagged = (version: string, sha: string) => [
  { ref: `refs/tags/${version}`, object: { sha, type: 'commit' } },
];
const checks = (...conclusions: (string | null)[]) => ({
  check_runs: conclusions.map((conclusion) => ({ app: { slug: 'github-actions' }, conclusion })),
});
const ci = `commits/${HERE}/check-runs?check_name=CI&filter=latest`;

test('a commit with passed checks can be released as the version that it declares', (context) => {
  for (const version of ['1.2.0', '1.2.0-rc.1']) {
    for (const tags of [
      [],
      // GitHub finds each tag that starts with the name.
      tagged(`${version}0`, OTHER),
      // A second run of a release that failed halfway.
      tagged(version, HERE),
    ]) {
      const { declare, run } = project(context, {
        [`git/matching-refs/tags/${version}`]: tags,
        [ci]: checks('success'),
      });
      declare(version);
      const done = run('check-release.sh', { VERSION: version });
      assert.equal(done.status, 0, done.stdout + done.stderr);
    }
  }
});

test('every other commit and version is refused, with the reason', (context) => {
  const tags = 'git/matching-refs/tags/1.2.0';
  const good: Answers = { [tags]: [], [ci]: checks('success') };
  const cases: [string, RegExp, Answers, Record<string, string>][] = [
    ['another branch', /come from main/u, good, { GITHUB_REF: 'refs/heads/feature' }],
    ['a tag', /come from main/u, good, { GITHUB_REF: 'refs/tags/1.2.0' }],
    ['a leading v', /without a v/u, good, { VERSION: 'v1.2.0' }],
    ['two numbers', /without a v/u, good, { VERSION: '1.2' }],
    ['a leading zero', /without a v/u, good, { VERSION: '1.02.0' }],
    ['a beta', /without a v/u, good, { VERSION: '1.2.0-beta.1' }],
    ['a second line', /without a v/u, good, { VERSION: '1.2.0\n1.2.0' }],
    ['another number', /app\.src has 1\.2\.0/u, good, { VERSION: '1.2.1' }],
    ['a candidate of it', /app\.src has 1\.2\.0/u, good, { VERSION: '1.2.0-rc.1' }],
    ['a used version', /never changes/u, { ...good, [tags]: tagged('1.2.0', OTHER) }, {}],
    ['a failed check', /has not passed/u, { ...good, [ci]: checks('failure') }, {}],
    ['a running check', /has not passed/u, { ...good, [ci]: checks('success', null) }, {}],
    ['no check', /has not passed/u, { ...good, [ci]: checks() }, {}],
    [
      'a check of another app',
      /has not passed/u,
      { ...good, [ci]: { check_runs: [{ app: { slug: 'other' }, conclusion: 'success' }] } },
      {},
    ],
    ['no answer about tags', /Not Found|^$/u, { [ci]: checks('success') }, {}],
  ];
  for (const [name, reason, answers, env] of cases) {
    const refused = project(context, answers).run('check-release.sh', env);
    assert.notEqual(refused.status, 0, name);
    assert.match(refused.stdout, reason, name);
  }

  const { declare, run } = project(context, good);
  for (const [app, client, reason] of [
    ['1.2.0', '1.1.0', /config\.erl has 1\.1\.0/u],
    ['1.2.0', '11.2.0', /config\.erl has 11\.2\.0/u],
    ['1.1.0', '1.2.0', /app\.src has 1\.1\.0/u],
  ] as const) {
    declare(app, client);
    const refused = run('check-release.sh');
    assert.equal(refused.status, 1);
    assert.match(refused.stdout, reason);
  }
});

test('a version without notes in the changelog is refused', (context) => {
  const { run, write } = project(context, {
    'git/matching-refs/tags/1.2.0': [],
    [ci]: checks('success'),
  });
  for (const text of ['## 1.1.0\n\n- Old.\n', '## 1.2.0\n\n## 1.1.0\n\n- Old.\n', '## 1.2.0\n']) {
    write('CHANGELOG.md', text);
    const refused = run('check-release.sh');
    assert.equal(refused.status, 1);
    assert.match(refused.stderr, /needs notes under the heading '## 1\.2\.0'/u);
  }
});

test('a release needs a protected environment', (context) => {
  const environment = {
    name: 'hex',
    can_admins_bypass: false,
    deployment_branch_policy: { protected_branches: false, custom_branch_policies: true },
    protection_rules: [{ type: 'required_reviewers', reviewers: [{ type: 'Team' }] }],
  };
  const run = (answers: Answers) => project(context, answers).run('check-environment.sh');
  const done = run({ 'environments/hex': environment });
  assert.equal(done.status, 0, done.stdout + done.stderr);
  const missing = run({});
  assert.equal(missing.status, 1);
  assert.match(missing.stdout, /administrator has to create it/u);
  for (const own of [
    { can_admins_bypass: true },
    { deployment_branch_policy: null },
    { protection_rules: [] },
    { protection_rules: [{ type: 'required_reviewers', reviewers: [] }] },
    { protection_rules: [{ type: 'wait_timer', wait_timer: 5 }] },
  ]) {
    const refused = run({ 'environments/hex': { ...environment, ...own } });
    assert.equal(refused.status, 1, JSON.stringify(own));
    assert.match(refused.stdout, /needs required reviewers/u);
  }
});

/** What Hex and curl answer for a version. Without `body`, Hex does not have it. */
const hex = (body?: object) =>
  body ? `${JSON.stringify({ version: '1.2.0', ...body })}\n200` : '{"status":404}\n404';
const released = { checksum: DIGEST, has_docs: true };

/** A project for which Hex gives these replies, one after the other. */
function onHex(context: TestContext, replies: string[], answers: Answers = {}) {
  const files = project(context, answers);
  replies.forEach((reply, index) => files.write(`reply${index + 1}`, reply));
  return files;
}

test('Hex says which package a version has, and a strange answer is no answer', (context) => {
  for (const [reply, printed] of [
    [hex(released), `${DIGEST} true\n`],
    [hex({ ...released, has_docs: false }), `${DIGEST} false\n`],
    [hex(), ''],
  ] as const) {
    const { read, run } = onHex(context, [reply]);
    const done = run('published.sh');
    assert.equal(done.status, 0, done.stderr);
    assert.equal(done.stdout, printed);
    assert.equal(read('requests'), 'https://hex.pm/api/packages/permitio/releases/1.2.0\n');
  }
  for (const reply of [
    '{}\n500',
    '\n000',
    '<html>\n200',
    hex({}),
    hex({ checksum: null, has_docs: true }),
    hex({ checksum: 'abc', has_docs: true }),
    hex({ checksum: DIGEST }),
  ]) {
    const refused = onHex(context, [reply]).run('published.sh');
    assert.notEqual(refused.status, 0, reply);
    assert.equal(refused.stdout, '', reply);
  }
});

const BUILD = 'rebar3 hex build package\n';
const PATH = 'rebar3 path --lib\n';

test('a rehearsal collects the tested package and its docs, and publishes nothing', (context) => {
  for (const reply of [hex(), hex(released)]) {
    const { read, run } = onHex(context, [reply]);
    const done = run('prepare-release.sh');
    assert.equal(done.status, 0, done.stdout + done.stderr);
    assert.equal(
      read('commands'),
      `${BUILD}rebar3 hex publish --dry-run --yes --doc-dir doc\n${PATH}`,
    );
    assert.equal(read('release/permitio-1.2.0.tar'), PACKAGE);
    assert.equal(read('release/doc/index.html'), 'page\n');
    assert.equal(read('output'), `digest=${DIGEST}\n`);
    assert.equal(read('summary'), `The SHA-256 of permitio 1.2.0 is \`${DIGEST}\`.\n`);
  }
  const { read, run } = onHex(context, [hex({ ...released, checksum: OTHER_DIGEST })]);
  const refused = run('prepare-release.sh');
  assert.equal(refused.status, 1);
  assert.match(refused.stdout, /another package as 1\.2\.0/u);
  assert.equal(read('output'), '');
});

test('only what Hex does not have is published', (context) => {
  for (const [reply, command] of [
    [hex(), 'rebar3 hex publish --wait --yes --doc-dir release/doc\n'],
    [
      hex({ ...released, has_docs: false }),
      'rebar3 hex publish docs --wait --yes --doc-dir release/doc\n',
    ],
    [hex(released), ''],
  ] as const) {
    const { read, run } = onHex(context, [reply]);
    const done = run('publish-package.sh');
    assert.equal(done.status, 0, done.stdout + done.stderr);
    assert.equal(read('commands'), BUILD + PATH + command);
  }
});

test('nothing is published over another package or from another build', (context) => {
  for (const [reply, env, reason] of [
    [hex({ ...released, checksum: OTHER_DIGEST }), {}, /another package as 1\.2\.0/u],
    ['{}\n500', {}, /^(?!.*Hex has)/su],
    [hex(), { BUILT: 'other' }, /differs from the tested package/u],
    [hex(), { DIGEST: '' }, /differs from the tested package/u],
  ] as const) {
    const { read, run } = onHex(context, [reply]);
    const refused = run('publish-package.sh', env);
    assert.equal(refused.status, 1);
    assert.match(refused.stdout, reason);
    assert.doesNotMatch(read('commands'), /publish/u);
  }
});

test('the check waits until Hex has the package and its docs, and then uses it', (context) => {
  const { read, run } = onHex(context, [
    hex(),
    '{}\n503',
    hex({ ...released, has_docs: false }),
    hex(released),
  ]);
  const done = run('verify-package.sh');
  assert.equal(done.status, 0, done.stdout + done.stderr);
  assert.equal(read('waits'), '15\n15\n15\n');
  assert.equal(read('commands'), `consumer 1.2.0 ${DIGEST}\n`);
  assert.match(read('requests'), /\nhttps:\/\/permitio\.hexdocs\.pm\/1\.2\.0\/\n$/u);
});

test('another package, missing docs and a missing version fail the check', (context) => {
  for (const [reply, reason, waits] of [
    [hex({ ...released, checksum: OTHER_DIGEST }), /another package as 1\.2\.0/u, 0],
    [hex({ ...released, has_docs: false }), /has no docs of 1\.2\.0/u, 80],
    [hex(), /does not have 1\.2\.0 yet/u, 80],
  ] as const) {
    const { read, run } = onHex(context, [reply]);
    const refused = run('verify-package.sh');
    assert.equal(refused.status, 1);
    assert.match(refused.stdout, reason);
    assert.equal(read('waits').split('\n').length - 1, waits);
    assert.equal(read('commands'), '');
  }
});

test('the release has the notes and the package, and a candidate is marked', (context) => {
  for (const [version, mark] of [
    ['1.2.0', ''],
    ['1.2.0-rc.1', ' --prerelease'],
  ] as const) {
    const { read, run } = project(context, { [`git/matching-refs/tags/${version}`]: [] });
    const done = run('tag-release.sh', { VERSION: version, CREATED: HERE });
    assert.equal(done.status, 0, done.stdout + done.stderr);
    const creates = read('commands')
      .split('\n')
      .filter((line) => line.startsWith('release create'));
    assert.deepEqual(creates, [
      `release create ${version} release/permitio-${version}.tar --repo example/erlang` +
        ` --target ${HERE} --title ${version} --notes-file -${mark}`,
    ]);
    assert.equal(read('notes'), '- New.\n  More.\n');
  }
});

test('a second run finds the release, and a tag of another commit is refused', (context) => {
  const tags = 'git/matching-refs/tags/1.2.0';
  const again = project(context, { [tags]: tagged('1.2.0', HERE), release: {} });
  assert.equal(again.run('tag-release.sh').status, 0);
  assert.doesNotMatch(again.read('commands'), /release create/u);

  const other = project(context, { [tags]: tagged('1.2.0', OTHER) });
  const refused = other.run('tag-release.sh', { CREATED: HERE });
  assert.equal(refused.status, 1);
  assert.match(refused.stdout, new RegExp(`is at the commit ${OTHER}`, 'u'));
  assert.doesNotMatch(other.read('commands'), /release create/u);

  const wrong = project(context, { [tags]: [] }).run('tag-release.sh', { CREATED: OTHER });
  assert.equal(wrong.status, 1);
  assert.match(wrong.stdout, /not at the commit/u);
});

test('a release that GitHub refuses fails, and names the guide', (context) => {
  const { run } = project(context, { 'git/matching-refs/tags/1.2.0': [] });
  const refused = run('tag-release.sh', { REFUSED: 'yes', CREATED: HERE });
  assert.equal(refused.status, 1);
  assert.match(refused.stdout, /did not create the release 1\.2\.0.* See PUBLISHING\.md/u);
});

interface Job {
  needs?: string | string[];
  if?: string;
  environment?: string;
  permissions?: Record<string, string>;
  'timeout-minutes'?: number;
  steps?: {
    uses?: string;
    run?: string;
    with?: Record<string, string>;
    'timeout-minutes'?: number;
  }[];
}

const { on, jobs } = parse(readFileSync('.github/workflows/release.yml', 'utf8')) as {
  on: { workflow_dispatch: { inputs: Record<string, { type: string; default?: unknown }> } };
  jobs: Record<string, Job>;
};

test('only a person starts a release, and it is a rehearsal unless they say so', () => {
  assert.deepEqual(Object.keys(on), ['workflow_dispatch']);
  const { version, publish } = on.workflow_dispatch.inputs;
  assert.equal(version?.type, 'string');
  assert.deepEqual([publish?.type, publish?.default], ['boolean', false]);
  assert.equal(jobs['publish']?.if, 'inputs.publish');

  /** The jobs that `name` waits for, directly or not. */
  const before = (name: string): string[] =>
    [jobs[name]?.needs ?? []].flat().flatMap((need) => [need, ...before(need)]);
  const rehearsed = ['validate', 'package'];
  assert.deepEqual([...new Set(before('publish'))].toSorted(), rehearsed.toSorted());
  assert.ok(before('tag').includes('verify'));
  for (const [name, job] of Object.entries(jobs)) {
    if (rehearsed.includes(name)) {
      assert.equal(job.if, undefined, name);
    } else if (name === 'notify') {
      assert.equal(job.if, '${{ always() && inputs.publish }}');
    } else if (name !== 'publish') {
      // Without always() or a like function, a job is skipped with the one that it needs.
      assert.ok(before(name).includes('publish'), name);
      const final = name === 'reference' ? "${{ !contains(inputs.version, '-') }}" : undefined;
      assert.equal(job.if, final, name);
    }
  }
});

test('only the approved job can publish, and it checks the approval first', () => {
  for (const [name, { environment, permissions, steps = [] }] of Object.entries(jobs)) {
    const publishes = steps.some(({ run }) => run?.includes('publish-package.sh'));
    assert.equal(publishes, name === 'publish', name);
    // Hex trusts a token of this environment only.
    assert.equal(environment, name === 'publish' ? 'hex' : undefined, name);
    if (name !== 'publish') continue;
    assert.equal(permissions?.['id-token'], 'write');
    const scripts = steps.flatMap(({ run }) => run ?? []);
    assert.deepEqual(scripts, [
      'bash .github/scripts/check-environment.sh',
      'bash .github/scripts/check-release.sh',
      'bash .github/scripts/publish-package.sh',
    ]);
    // Mix, the consumers and ExDoc do not run next to the token.
    for (const { with: inputs } of steps) assert.ok(!Object.hasOwn(inputs ?? {}, 'elixir-version'));
  }
});

test('a version that nobody approves fails the job, so that it can run again', () => {
  const { 'timeout-minutes': limit = 0, steps = [] } = jobs['publish'] ?? assert.fail();
  const wait = steps.find(({ run }) => run?.includes('publish-package.sh'))?.['timeout-minutes'];
  // PUBLISHING.md says how long the job waits. Its own limit would cancel it.
  assert.equal(wait, 180);
  assert.ok(limit > wait);
});

test('the changelog of this checkout has notes that also work on the page of the release', () => {
  const version = /\{vsn, "(.*)"\}/u.exec(readFileSync('src/permitio.app.src', 'utf8'))?.[1];
  assert.ok(version);
  const { status, stdout, stderr } = spawnSync(
    'bash',
    [join(import.meta.dirname, 'release-notes.sh'), version],
    { encoding: 'utf8' },
  );
  assert.equal(status, 0, stderr);
  // A link has to be whole there, because the page knows no other file and no list of links.
  for (const [link, target = ''] of stdout.matchAll(/\]([([][^)\]]*)/gu)) {
    assert.match(target, /^\(https:\/\//u, link);
  }
});
