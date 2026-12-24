import { readFileSync } from 'node:fs';
import { basename } from 'node:path';
import { InputError } from '#ci/input-error.ts';
import type { Finding } from '#ci/pnpm-audit.ts';
import { parseLock } from '#ci/rebar-lock.ts';

function object(value: unknown): Record<string, unknown> {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) {
    throw new InputError('Expected an object in the OSV report.');
  }
  if ('error' in value || 'errors' in value) {
    throw new InputError('OSV reported an incomplete scan.');
  }
  return value as Record<string, unknown>;
}

function text(value: unknown): string {
  if (typeof value !== 'string' || !value.trim()) {
    throw new InputError('OSV returned an empty or invalid field.');
  }
  return value;
}

function list(value: unknown): unknown[] {
  if (!Array.isArray(value) || value.length === 0) {
    throw new InputError('OSV returned a missing or empty list.');
  }
  return value;
}

function severity(value: unknown): Finding['severity'] {
  if (value === undefined || value === '') return 'unknown';
  if (typeof value !== 'string' || !/^\d+(?:\.\d+)?$/u.test(value) || Number(value) > 10) {
    throw new InputError('OSV returned an invalid CVSS score.');
  }
  const score = Number(value);
  if (score >= 9) return 'critical';
  if (score >= 7) return 'high';
  if (score >= 4) return 'moderate';
  if (score > 0) return 'low';
  return 'info';
}

function dependencies(lock: string): Map<string, string> {
  try {
    return parseLock(lock);
  } catch {
    throw new InputError('Cannot read locked Hex packages from rebar.lock.');
  }
}

function advisories(entry: Record<string, unknown>, name: string): Finding[] {
  if (!('groups' in entry) && !('vulnerabilities' in entry)) return [];
  const missing = new Set(list(entry['vulnerabilities']).map((item) => text(object(item)['id'])));
  // OSV groups aliases for a single advisory. Count the group once per package version.
  const findings = list(entry['groups']).map((value) => {
    const group = object(value);
    const ids = list(group['ids']).map((id) => text(id));
    for (const id of ids) {
      if (!missing.delete(id)) throw new InputError('OSV returned an unexpected advisory ID.');
    }
    return { name, severity: severity(group['max_severity']), id: text(ids[0]) };
  });
  if (missing.size > 0) throw new InputError('OSV omitted an advisory group.');
  return findings;
}

/**
 * Validate a Hex CycloneDX report produced with OSV-Scanner's --all-packages option.
 * When invoked by CI, compare every coordinate to the lockfile before accepting a clean scan.
 */
export function parseOsv(data: unknown, exitCode?: number, lock?: string): Finding[] {
  const report = object(data);
  const results = list(report['results']);
  if (results.length !== 1) {
    throw new InputError('Expected one complete OSV scan of rebar.lock.');
  }
  const result = object(results[0]);
  const source = object(result['source']);
  if (source['type'] !== 'sbom' || basename(text(source['path'])) !== 'rebar.cdx.json') {
    throw new InputError('Expected OSV results for rebar.lock.');
  }
  const expected = lock === undefined ? null : dependencies(lock);
  const findings: Finding[] = [];
  for (const value of list(result['packages'])) {
    const entry = object(value);
    const dependency = object(entry['package']);
    const name = text(dependency['name']);
    const version = text(dependency['version']);
    if (dependency['ecosystem'] !== 'Hex' || dependency['purl'] !== `pkg:hex/${name}@${version}`) {
      throw new InputError('Expected a scanned Hex package.');
    }
    if (expected && expected.get(name) !== version) {
      throw new InputError('OSV returned a package outside the lockfile or a duplicate.');
    }
    expected?.delete(name);
    findings.push(...advisories(entry, `${name} ${version}`));
  }
  if (expected?.size) throw new InputError('OSV skipped a locked dependency.');
  if (exitCode !== undefined && exitCode !== (findings.length > 0 ? 1 : 0)) {
    throw new InputError('The OSV exit code disagrees with the report.');
  }
  return findings;
}

if (import.meta.main) {
  const [path, status] = process.argv.slice(2);
  try {
    if (!path || !status) throw new InputError('Provide an OSV report path and exit code.');
    const findings = parseOsv(
      JSON.parse(readFileSync(path, 'utf8')),
      Number(status),
      readFileSync('rebar.lock', 'utf8'),
    );
    console.log(`Scanned all locked Hex dependencies. Found ${findings.length} OSV advisories.`);
    if (findings.length > 0) process.exitCode = 1;
  } catch (error) {
    console.error(
      error instanceof InputError ? error.message : 'Cannot read OSV report or lockfile.',
    );
    process.exitCode = 2;
  }
}
