import { readFileSync } from 'node:fs';

// Only accept rebar3's canonical Hex terms. A git, path or unfamiliar source needs its own audit.
const packages = /^\{"1\.2\.0",\[(?<rows>[^\]]+)\]\}\./u;
const hashRows = /^\[\{pkg_hash,\[(?<inner>[^\]]+)\]\},\{pkg_hash_ext,\[(?<outer>[^\]]+)\]\}\]\.$/u;
const binary = '<<"([a-z0-9_]+)">>';
const dependency = new RegExp(
  `^\\{${binary},\\{pkg,${binary},<<"(\\d+\\.\\d+\\.\\d+(?:-[a-zA-Z0-9.-]+)?)">>\\},\\d+\\}$`,
  'u',
);
const digest = /^\{<<"(?<app>[a-z0-9_]+)">>,<<"[a-fA-F0-9]{64}">>\}$/u;
const boundary = /(?<=\}),(?=\{)/u;

function checkHashes(rows: string, applications: Set<string>): void {
  const pending = new Set(applications);
  for (const row of rows.split(boundary)) {
    const app = digest.exec(row)?.groups?.['app'];
    if (!app || !pending.delete(app)) throw new Error('Invalid or duplicate rebar.lock checksum.');
  }
  if (pending.size > 0) throw new Error('Missing checksum for a locked application.');
}

/** Return each locked Hex package version, including transitive dependencies and app aliases. */
export function parseLock(contents: string): Map<string, string> {
  const compact = contents.replaceAll(/"[^"]*"|\s+/gu, (token) =>
    token.startsWith('"') ? token : '',
  );
  const header = packages.exec(compact);
  const rows = header?.groups?.['rows'];
  if (!header || !rows) throw new Error('Expected a nonempty rebar3 1.2.0 lockfile.');
  const hashes = hashRows.exec(compact.slice(header[0].length))?.groups;
  if (!hashes?.['inner'] || !hashes['outer']) {
    throw new Error('Expected both Hex checksum lists in rebar.lock.');
  }
  const result = new Map<string, string>();
  const applications = new Set<string>();
  for (const row of rows.split(boundary)) {
    const [, app, name, version] = dependency.exec(row) ?? [];
    if (!app || !name || !version || result.has(name) || applications.has(app)) {
      throw new Error('Unsupported or duplicate package in rebar.lock.');
    }
    applications.add(app);
    result.set(name, version);
  }
  checkHashes(hashes['inner'], applications);
  checkHashes(hashes['outer'], applications);
  return result;
}

if (import.meta.main) {
  try {
    const lock = parseLock(readFileSync('rebar.lock', 'utf8'));
    const components = Array.from(lock, ([name, version]) => ({
      type: 'library',
      name,
      version,
      purl: `pkg:hex/${name}@${version}`,
    }));
    console.log(
      JSON.stringify({ bomFormat: 'CycloneDX', specVersion: '1.6', version: 1, components }),
    );
  } catch (error) {
    console.error(error instanceof Error ? error.message : 'Cannot read rebar.lock.');
    process.exitCode = 2;
  }
}
