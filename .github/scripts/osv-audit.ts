import { readFileSync } from 'node:fs';
import { basename } from 'node:path';
import { InputError } from '#ci/input-error.ts';
import type { Finding } from '#ci/pnpm-audit.ts';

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

/** The version of each package in the inventory that tools/dev_packages.escript wrote. */
function dependencies(inventory: unknown): Map<string, string> {
  const components = list(object(inventory)['components']).map((value) => object(value));
  const versions = new Map(components.map((item) => [text(item['name']), text(item['version'])]));
  if (versions.size !== components.length) {
    throw new InputError('The inventory has two versions of a package.');
  }
  return versions;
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
 * When invoked by CI, compare every coordinate to the inventory before accepting a clean scan.
 */
export function parseOsv(data: unknown, exitCode?: number, inventory?: unknown): Finding[] {
  const report = object(data);
  const results = list(report['results']);
  if (results.length !== 1) {
    throw new InputError('Expected one complete OSV scan.');
  }
  const result = object(results[0]);
  const source = object(result['source']);
  if (source['type'] !== 'sbom' || basename(text(source['path'])) !== 'rebar.cdx.json') {
    throw new InputError('Expected OSV results for the inventory.');
  }
  const expected = inventory === undefined ? null : dependencies(inventory);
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
      throw new InputError('OSV returned a package outside the inventory or a duplicate.');
    }
    expected?.delete(name);
    findings.push(...advisories(entry, `${name} ${version}`));
  }
  if (expected?.size) throw new InputError('OSV skipped a package of the inventory.');
  if (exitCode !== undefined && exitCode !== (findings.length > 0 ? 1 : 0)) {
    throw new InputError('The OSV exit code disagrees with the report.');
  }
  return findings;
}

if (import.meta.main) {
  const [path, status, inventory] = process.argv.slice(2);
  try {
    if (!path || !status || !inventory) {
      throw new InputError('Provide an OSV report path, its exit code and the inventory.');
    }
    const findings = parseOsv(
      JSON.parse(readFileSync(path, 'utf8')),
      Number(status),
      JSON.parse(readFileSync(inventory, 'utf8')),
    );
    console.log(`Scanned every Hex package. Found ${findings.length} OSV advisories.`);
    if (findings.length > 0) process.exitCode = 1;
  } catch (error) {
    console.error(
      error instanceof InputError ? error.message : 'Cannot read OSV report or inventory.',
    );
    process.exitCode = 2;
  }
}
