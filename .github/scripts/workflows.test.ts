import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test, type TestContext } from 'node:test';
import { parse } from 'yaml';
import { WEBHOOK } from '#ci/slack-testing.ts';

interface Job {
  name: string;
  permissions?: Record<string, string>;
  uses?: string;
  if?: string;
  'timeout-minutes': number;
  steps: { run?: string }[];
}

interface Workflow {
  on: { pull_request: null; push: { branches: string[] } };
  permissions: { contents: string };
  jobs: Record<string, Job> & {
    ci: Job & { needs: string[] };
    alert: Job;
  };
}

const workflow = parse(readFileSync('.github/workflows/ci.yml', 'utf8')) as Workflow;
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
  const gates = Object.keys(jobs).filter((name) => name !== 'ci' && name !== 'alert');
  assert.deepEqual(jobs.ci.needs.toSorted(), gates.toSorted());
});

test('a cancelled, failed or unexpectedly skipped check blocks CI', () => {
  const gate = jobs.ci.steps[0]?.run;
  assert.ok(gate);
  for (const event of ['pull_request', 'push']) {
    const results = Object.fromEntries(
      jobs.ci.needs.map((name) => [
        name,
        { result: name === 'review' && event === 'push' ? 'skipped' : 'success' },
      ]),
    );
    const run = (overrides: Record<string, { result: string }>): number | null =>
      spawnSync('bash', ['-euo', 'pipefail', '-c', gate], {
        env: { GITHUB_EVENT_NAME: event, RESULTS: JSON.stringify({ ...results, ...overrides }) },
      }).status;
    assert.equal(run({}), 0);
    for (const name of jobs.ci.needs) {
      for (const result of ['failure', 'cancelled', 'skipped']) {
        if (results[name]?.result !== result) {
          assert.equal(run({ [name]: { result } }), 1);
        }
      }
    }
  }
});

function tempDirectory(context: TestContext) {
  const folder = mkdtempSync(join(tmpdir(), 'erlang-ci-'));
  context.after(() => rmSync(folder, { recursive: true }));
  return folder;
}

test('a failed gate on main links the run, and a refused Slack post fails', (context) => {
  const alert = jobs.alert.steps[0]?.run;
  assert.ok(alert);
  const folder = tempDirectory(context);
  writeFileSync(join(folder, 'curl'), '#!/usr/bin/env bash\nset -euo pipefail\ncat\nexit 22\n', {
    mode: 0o700,
  });
  const run = (webhook: string) =>
    spawnSync('bash', ['-euo', 'pipefail', '-c', alert], {
      encoding: 'utf8',
      env: {
        PATH: `${folder}:${process.env['PATH']}`,
        WEBHOOK: webhook,
        GITHUB_SERVER_URL: 'https://github.com',
        GITHUB_REPOSITORY: 'example/sdk',
        GITHUB_RUN_ID: '123',
      },
    });
  const missing = run('');
  assert.equal(missing.status, 1);
  assert.match(missing.stdout, /::error::/u);
  assert.equal(run('https://example.invalid').status, 1);
  const refused = run(WEBHOOK);
  assert.equal(refused.status, 22);
  assert.match(refused.stdout, /example\/sdk\/actions\/runs\/123/u);
});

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
  for (const file of ['ci.yml', 'codeql.yml', 'security.yml']) {
    const parsed = parse(readFileSync(join('.github/workflows', file), 'utf8')) as {
      jobs: Record<
        string,
        Job & {
          'runs-on': string;
          steps: { uses?: string; with?: Record<string, unknown> }[];
        }
      >;
    };
    for (const job of Object.values(parsed.jobs)) {
      if (job.uses) continue;
      assert.equal(job['runs-on'], 'ubuntu-24.04');
      assert.ok(job['timeout-minutes'] > 0);
      for (const step of job.steps) {
        if (!step.uses) continue;
        assert.match(step.uses, /@[a-f\d]{40}$/u);
        if (step.uses.startsWith('actions/checkout@')) {
          assert.equal(step.with?.['persist-credentials'], false);
        }
      }
    }
  }
});

test('EUnit needs a complete nonempty result and a coverage report', (context) => {
  const folder = tempDirectory(context);
  writeFileSync(
    join(folder, 'rebar3'),
    `#!/usr/bin/env bash
set -euo pipefail
case "$*" in
"eunit --cover") printf '%b\\n' "$SUMMARY"; exit "$STATUS" ;;
"cover --min_coverage 80")
  if [[ "$COVER" == "yes" ]]; then
    mkdir -p _build/test/cover
    echo report > _build/test/cover/index.html
  fi ;;
*) exit 2 ;;
esac
`,
    { mode: 0o700 },
  );
  const run = (summary: string, status = 0, coverage = true) =>
    spawnSync('bash', [join(import.meta.dirname, 'test-erlang.sh')], {
      cwd: folder,
      env: {
        RUNNER_TEMP: folder,
        PATH: `${folder}:${process.env['PATH']}`,
        SUMMARY: summary,
        STATUS: String(status),
        COVER: coverage ? 'yes' : 'no',
      },
    }).status;
  assert.equal(run('1 tests, 0 failures', 0, false), 1);
  assert.equal(run('0 tests'), 1);
  assert.equal(run('1 tests, 1 failures'), 1);
  assert.equal(run('2 tests, 0 failures, 1 skipped'), 1);
  assert.equal(run('12 tests, 0 failures', 2), 2);
  assert.equal(run('1 tests, 0 failures'), 0);
  assert.equal(run(String.raw`\033[0;32m12 tests, 0 failures\n\033[0m`), 0);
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
