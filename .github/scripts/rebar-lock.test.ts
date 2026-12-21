import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { parseLock } from '#ci/rebar-lock.ts';

const hash = 'a'.repeat(64);
const sums = `[{<<"app">>, <<"${hash}">>}, {<<"other">>, <<"${hash}">>}]`;
const lock = `{"1.2.0", [
 {<<"app">>, {pkg, <<"client">>, <<"1.2.3">>}, 0},
 {<<"other">>, {pkg, <<"child">>, <<"2.0.0-rc.1">>}, 1}
]}.
[{pkg_hash, ${sums}}, {pkg_hash_ext, ${sums}}].
`;

test('Hex aliases and transitive dependencies keep the registry name and exact version', () => {
  assert.deepEqual(
    [...parseLock(lock)],
    [
      ['client', '1.2.3'],
      ['child', '2.0.0-rc.1'],
    ],
  );
});

test('unknown sources, invalid terms and duplicate names cannot drop a dependency', () => {
  for (const malformed of [
    lock.replace('1.2.0', '2.0.0'),
    lock.replace('pkg,', 'git,'),
    lock.replace('child', 'client'),
    lock.replace('other', 'app'),
    lock.replace('client', 'cli ent'),
    lock.replace('2.0.0-rc.1', ''),
    `${lock}[].`,
  ]) {
    assert.throws(() => parseLock(malformed));
  }
});

test('each checksum list must contain exactly one digest per application', () => {
  for (const malformed of [
    lock.replace(hash, '00'),
    lock.replace(sums, `[{<<"app">>, <<"${hash}">>}]`),
    lock.replace(sums, sums.replace('other', 'app')),
    lock.replace('pkg_hash_ext', 'pkg_hash'),
  ]) {
    assert.throws(() => parseLock(malformed), /checksum/u);
  }
});

test('OSV receives only a complete CycloneDX inventory of the locked Hex packages', (context) => {
  const cwd = mkdtempSync(join(tmpdir(), 'rebar-inventory-'));
  context.after(() => rmSync(cwd, { recursive: true }));
  const inventory = () =>
    spawnSync(process.execPath, [join(import.meta.dirname, 'rebar-lock.ts')], {
      cwd,
      encoding: 'utf8',
    });
  assert.equal(inventory().status, 2);
  writeFileSync(join(cwd, 'rebar.lock'), lock);
  const result = inventory();
  assert.equal(result.status, 0);
  assert.deepEqual(JSON.parse(result.stdout), {
    bomFormat: 'CycloneDX',
    specVersion: '1.6',
    version: 1,
    components: [
      { type: 'library', name: 'client', version: '1.2.3', purl: 'pkg:hex/client@1.2.3' },
      { type: 'library', name: 'child', version: '2.0.0-rc.1', purl: 'pkg:hex/child@2.0.0-rc.1' },
    ],
  });
  writeFileSync(join(cwd, 'rebar.lock'), lock.replace('pkg,', 'path,'));
  const invalid = inventory();
  assert.equal(invalid.status, 2);
  assert.equal(invalid.stdout, '');
});
