import assert from 'node:assert/strict';
import { spawnSync, type SpawnSyncReturns } from 'node:child_process';
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test, type TestContext } from 'node:test';
import { parse } from 'yaml';

interface Job {
  name: string;
  needs?: string | string[];
  permissions?: Record<string, string>;
  uses?: string;
  if?: string;
  strategy?: { 'fail-fast'?: boolean; matrix: { otp?: string[]; include?: { otp: string }[] } };
  'runs-on': string;
  'timeout-minutes': number;
  steps: { run?: string; uses?: string; with?: Record<string, unknown> }[];
}

interface Workflow {
  permissions: Record<string, string>;
  jobs: Record<string, Job>;
}

interface Ci extends Workflow {
  on: { pull_request: null; push: { branches: string[] } };
  jobs: Record<string, Job> & {
    ci: Job & { needs: string[] };
    test: Job;
    package: Job;
  };
}

const FOLDER = '.github/workflows';
const workflows = readdirSync(FOLDER).map((file) => ({
  file,
  ...(parse(readFileSync(join(FOLDER, file), 'utf8')) as Workflow),
}));
const workflow = parse(readFileSync(join(FOLDER, 'ci.yml'), 'utf8')) as Ci;
const { jobs } = workflow;

test('CI protects every PR and requires every relevant job', () => {
  assert.deepEqual(workflow.on, { pull_request: null, push: { branches: ['main'] } });
  assert.deepEqual(workflow.permissions, { contents: 'read' });
  for (const job of Object.values(jobs)) {
    if (job.uses) {
      assert.equal(job.uses, './.github/workflows/codeql.yml');
    } else {
      assert.ok(job['timeout-minutes'] > 0);
    }
  }
  assert.deepEqual(jobs['codeql']?.permissions, { contents: 'read', 'security-events': 'write' });
  assert.equal(jobs.ci.name, 'CI');
  assert.equal(jobs.ci.if, 'always()');
  const gates = Object.keys(jobs).filter((name) => !/^(?:ci|alert|stop-after-.*)$/u.test(name));
  assert.deepEqual(jobs.ci.needs.toSorted(), gates.toSorted());
});

test('the first failure of a job stops the whole run', () => {
  const stops = Object.entries(jobs).filter(([name]) => name.startsWith('stop-after-'));
  const watched = stops.flatMap(([name, { needs = [], if: condition, permissions, steps }]) => {
    // It runs only after a failure, so that it never cancels a good run.
    assert.equal(condition, 'failure() && github.event.pull_request.head.repo.fork != true', name);
    assert.deepEqual(permissions, { actions: 'write' }, name);
    // Nothing else runs next to this permission.
    assert.equal(steps.length, 1, name);
    assert.match(steps[0]?.run ?? '', /^gh run cancel "\$GITHUB_RUN_ID" [^\n]*$/u, name);
    if (typeof needs === 'string') assert.equal(name, `stop-after-${needs}`);
    return needs;
  });
  assert.deepEqual(watched.toSorted(), jobs.ci.needs.toSorted());
  // CI also runs codeql.yml, and the hooks.
  const checks = workflows.filter(({ file }) => ['ci.yml', 'codeql.yml'].includes(file));
  assert.equal(checks.length, 2);
  for (const { file, jobs: all } of checks) {
    for (const [name, { strategy }] of Object.entries(all)) {
      assert.equal(strategy?.['fail-fast'], undefined, `${file} ${name}`);
    }
  }
  for (const file of [join(FOLDER, 'ci.yml'), '.pre-commit-config.yaml']) {
    const runs = [...readFileSync(file, 'utf8').matchAll(/-m unittest .*/gu)];
    assert.ok(runs.length > 0, file);
    for (const [run] of runs) assert.match(run, / --failfast /u, file);
  }
});

test('every workflow uses versions of Erlang/OTP that CI tests', () => {
  const tested = jobs.test.strategy?.matrix.otp ?? [];
  // rebar.config says the oldest release, and README.md the oldest patch of it.
  assert.equal(tested[0], '27.3.4');
  const used = workflows.flatMap(({ file, jobs: all }) =>
    Object.values(all).flatMap(({ steps = [], strategy }) => [
      ...steps.map((step) => ({ file, otp: step.with?.['otp-version'] })),
      ...(strategy?.matrix.include ?? []).map((lane) => ({ file, ...lane })),
    ]),
  );
  const versions = used.filter(({ otp }) => typeof otp === 'string' && !otp.startsWith('$'));
  assert.ok(versions.length > 0);
  for (const { file, otp } of versions) assert.ok(tested.includes(String(otp)), `${file} ${otp}`);
});

test('a cancelled, failed or unexpectedly skipped check blocks CI, which names it', () => {
  const gate = jobs.ci.steps[0]?.run;
  assert.ok(gate);
  for (const event of ['pull_request', 'push']) {
    const results = Object.fromEntries(
      jobs.ci.needs.map((name) => [
        name,
        { result: name === 'review' && event === 'push' ? 'skipped' : 'success' },
      ]),
    );
    const run = (overrides: Record<string, { result: string }>): SpawnSyncReturns<string> =>
      spawnSync('bash', ['-euo', 'pipefail', '-c', gate], {
        encoding: 'utf8',
        env: { GITHUB_EVENT_NAME: event, RESULTS: JSON.stringify({ ...results, ...overrides }) },
      });
    assert.equal(run({}).status, 0);
    for (const name of jobs.ci.needs) {
      for (const result of ['failure', 'cancelled', 'skipped']) {
        if (results[name]?.result !== result) {
          const { status, stdout } = run({ [name]: { result } });
          assert.equal(status, 1);
          assert.equal(stdout, `::error::CI needs these jobs: ${name} (${result})\n`);
        }
      }
    }
    const stopped = run({ build: { result: 'failure' }, test: { result: 'cancelled' } });
    assert.match(stopped.stdout, /: build \(failure\), test \(cancelled\)\n$/u);
  }
});

function tempDirectory(context: TestContext) {
  const folder = mkdtempSync(join(tmpdir(), 'erlang-ci-'));
  context.after(() => rmSync(folder, { recursive: true }));
  return folder;
}

test('an unverified Gitleaks download is rejected before extraction', (context) => {
  const folder = tempDirectory(context);
  writeFileSync(
    join(folder, 'curl'),
    '#!/usr/bin/env bash\nset -euo pipefail\necho invalid > "$RUNNER_TEMP/gitleaks.tar.gz"\n',
    { mode: 0o700 },
  );
  const result = spawnSync('bash', ['.github/scripts/install-gitleaks.sh'], {
    encoding: 'utf8',
    env: { RUNNER_TEMP: folder, PATH: `${folder}:${process.env['PATH']}`, LC_ALL: 'C' },
  });
  assert.equal(result.status, 2);
  assert.match(result.stderr, /Gitleaks checksum mismatch/u);
});

test('Gitleaks rejects empty scans, failed git commands and findings', (context) => {
  const folder = tempDirectory(context);
  const scan = (message: string, code: number) => {
    writeFileSync(
      join(folder, 'gitleaks'),
      `#!/usr/bin/env bash\nset -euo pipefail\necho "${message}"\nexit ${code}\n`,
      { mode: 0o700 },
    );
    return spawnSync('bash', ['.github/scripts/scan-commits.sh'], {
      env: {
        PATH: `${folder}:${process.env['PATH']}`,
        RUNNER_TEMP: folder,
        SCAN_BASE: 'a'.repeat(40),
        SCAN_HEAD: 'b'.repeat(40),
      },
    }).status;
  };
  writeFileSync(
    join(folder, 'git'),
    `#!/usr/bin/env bash
set -euo pipefail
case "$1" in
rev-parse) echo false ;;
rev-list) echo 1 ;;
cat-file) exit 0 ;;
*) exit 2 ;;
esac
`,
    { mode: 0o700 },
  );
  assert.equal(scan('1 commits scanned.', 0), 0);
  assert.equal(scan('0 commits scanned.', 0), 2);
  assert.equal(scan('1 commits scanned. stderr is not empty', 0), 2);
  assert.equal(scan('1 commits scanned.', 10), 1);
  assert.equal(scan('1 commits scanned.', 127), 2);
});

test('CodeQL analyzes workflow scripts and Actions on every change', () => {
  const codeql = parse(readFileSync('.github/workflows/codeql.yml', 'utf8')) as {
    on: Record<string, unknown>;
    jobs: {
      analyze: {
        strategy: { matrix: { language: string[] } };
        steps: { run?: string; uses?: string; if?: string }[];
      };
    };
  };
  assert.ok(Object.hasOwn(codeql.on, 'workflow_call'));
  assert.ok(Object.hasOwn(codeql.on, 'schedule'));
  assert.ok(jobs.ci.needs.includes('codeql'));
  const { strategy, steps } = codeql.jobs.analyze;
  assert.deepEqual(strategy.matrix.language, ['actions', 'javascript-typescript']);
  const init = steps.findIndex((step) => step.uses?.includes('codeql-action/init@'));
  const analyze = steps.findIndex((step) => step.uses?.includes('codeql-action/analyze@'));
  assert.ok(init !== -1 && analyze > init);
});

test('all jobs use pinned actions, ephemeral credentials and versioned runners', () => {
  for (const { file, jobs: all } of workflows) {
    for (const [name, job] of Object.entries(all)) {
      if (job.uses) continue;
      const where = `${file} ${name}`;
      assert.equal(job['runs-on'], 'ubuntu-24.04', where);
      assert.ok(job['timeout-minutes'] > 0, where);
      for (const { uses = '', with: inputs } of job.steps) {
        assert.match(uses, /^$|@[a-f\d]{40}$/u, where);
        if (uses.startsWith('actions/checkout@')) {
          assert.equal(inputs?.['persist-credentials'], false, where);
        }
      }
    }
  }
});

test('only these jobs can write', () => {
  const writes = workflows.flatMap(({ file, permissions, jobs: all }) =>
    // The rights of the workflow count for each of its jobs that names none.
    Object.entries(all).flatMap(([name, job]) =>
      Object.entries(job.permissions ?? permissions)
        .filter(([, access]) => access === 'write')
        .map(([right]) => `${file} ${name} ${right}`),
    ),
  );
  assert.deepEqual(writes.toSorted(), [
    'ci.yml codeql security-events',
    'ci.yml review pull-requests',
    'ci.yml stop-after-build actions',
    'ci.yml stop-after-checks actions',
    'ci.yml stop-after-codeql actions',
    'ci.yml stop-after-docs actions',
    'ci.yml stop-after-package actions',
    'ci.yml stop-after-test actions',
    'codeql.yml analyze security-events',
    'reference.yml deploy id-token',
    'reference.yml deploy pages',
    'release.yml publish id-token',
    'release.yml reference id-token',
    'release.yml reference pages',
    'release.yml tag attestations',
    'release.yml tag contents',
    'release.yml tag id-token',
    'security.yml gitleaks security-events',
  ]);
});

test('every script that a workflow or a script runs is there', () => {
  const runs = workflows.flatMap(({ file, jobs: all }) =>
    Object.values(all).flatMap(({ steps = [] }) =>
      steps.map(({ run = '' }) => ({ file, text: run })),
    ),
  );
  const scripts = ['.github/scripts', 'tools'].flatMap((folder) =>
    readdirSync(folder)
      .filter((name) => name.endsWith('.sh'))
      .map((name) => join(folder, name))
      .map((file) => ({ file, text: readFileSync(file, 'utf8') })),
  );
  for (const { file, text } of [...runs, ...scripts]) {
    for (const [, name = ''] of text.matchAll(
      /(?:bash|node|escript|python3 -B) ((?:\.github|tools|api-specs)\/[\w/.-]+)/gu,
    )) {
      assert.ok(existsSync(name), `${file}: ${name}`);
    }
    for (const [, name = ''] of text.matchAll(/bash "\$scripts\/([\w.-]+)"/gu)) {
      assert.ok(existsSync(join('.github/scripts', name)), `${file}: ${name}`);
    }
  }
});

test('the tests need a complete result, enough tests and the coverage', (context) => {
  const folder = tempDirectory(context);
  writeFileSync(
    join(folder, 'rebar3'),
    `#!/usr/bin/env bash
set -euo pipefail
echo "$*" >"$RUNNER_TEMP/command"
printf '%b\\n' "$SUMMARY"
exit "$STATUS"
`,
    { mode: 0o700 },
  );
  const run = (summary: string, { status = 0, coverage = '' } = {}) =>
    spawnSync('bash', [join(import.meta.dirname, 'test-erlang.sh')], {
      encoding: 'utf8',
      env: {
        RUNNER_TEMP: folder,
        PATH: `${folder}:${process.env['PATH']}`,
        SUMMARY: summary,
        STATUS: String(status),
        COVERAGE: coverage,
        FEWEST_TESTS: '12',
      },
    });
  assert.equal(run('12 tests, 0 failures').status, 0);
  assert.equal(readFileSync(join(folder, 'command'), 'utf8'), 'as ci eunit\n');
  assert.equal(
    run(String.raw`\033[0;32m13 tests, 0 failures\n\033[0m`, { coverage: '95' }).status,
    0,
  );
  assert.equal(
    readFileSync(join(folder, 'command'), 'utf8'),
    'as ci do eunit --cover, cover --verbose --min_coverage=95\n',
  );
  const few = run('11 tests, 0 failures');
  assert.equal(few.status, 1);
  assert.match(few.stdout, /Only 11 tests ran, and not 12/u);
  for (const summary of [
    '',
    'There were no tests to run.',
    '13 tests, 1 failures',
    '13 tests, 0 failures, 1 skipped',
    '13 tests, 0 failures, 2 cancelled',
  ]) {
    assert.equal(run(summary).status, 1, summary);
  }
  assert.equal(run('13 tests, 0 failures', { status: 2 }).status, 2);
});

test('the scan of Hex packages covers the plugins, and ends with the result of OSV', (context) => {
  const folder = tempDirectory(context);
  const stub = (name: string, body: string) =>
    writeFileSync(join(folder, name), `#!/usr/bin/env bash\nset -euo pipefail\n${body}\n`, {
      mode: 0o700,
    });
  const inventory = { components: [{ name: 'exampleclient', version: '1.0.0' }] };
  const reports = join(import.meta.dirname, 'testdata/audit');
  stub('rebar3', 'echo "$*" >"$RUNNER_TEMP/command"');
  stub('escript', `[[ "$*" == *' _build/default/plugins' ]]\necho '${JSON.stringify(inventory)}'`);
  stub('osv-scanner', `cat "${reports}/$REPORT"\nexit "$STATUS"`);
  const run = (report: string, status: number) =>
    spawnSync('bash', [join(import.meta.dirname, 'audit.sh'), join(folder, 'report.json')], {
      env: {
        PATH: `${folder}:${process.env['PATH']}`,
        RUNNER_TEMP: folder,
        REPORT: report,
        STATUS: String(status),
      },
    }).status;
  assert.equal(run('osv-clean.json', 0), 0);
  // rebar3 fetches the plugins before it runs a command.
  assert.equal(readFileSync(join(folder, 'command'), 'utf8'), 'plugins list\n');
  assert.equal(run('osv-alert.json', 1), 1);
  assert.equal(run('osv-clean.json', 127), 2);
});

test('Dependabot can update the private workflow package outside .github', () => {
  const { updates } = parse(readFileSync('.github/dependabot.yml', 'utf8')) as {
    updates: { 'package-ecosystem': string; directory: string }[];
  };
  const npm = updates.filter((entry) => entry['package-ecosystem'] === 'npm');
  assert.deepEqual(
    npm.map((entry) => entry.directory),
    ['/'],
  );
  const manifest = JSON.parse(readFileSync('package.json', 'utf8'));
  assert.equal(manifest.private, true);
  assert.match(manifest.packageManager, /^pnpm@\d+\.\d+\.\d+$/u);
});
