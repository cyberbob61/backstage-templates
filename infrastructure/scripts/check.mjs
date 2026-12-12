// Checks that the catalog and the folders of this repository agree. Needs only Node.
// Usage: node scripts/check.mjs [folder]
import { existsSync, globSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const root = process.argv[2] ?? '.';
const find = pattern => globSync(pattern, { cwd: root }).map(f => f.replaceAll('\\', '/')).sort();
const problems = [];

const known = new Map();
const names = new Map();
for (const file of find('catalog/**/*.yaml')) {
  const text = readFileSync(join(root, file), 'utf8');
  const name = text.match(/^ {2}name: (\S+)$/m)?.[1];
  if (names.has(name)) problems.push(`${file}: the name ${name} is already used in ${names.get(name)}`);
  names.set(name, file);
  const files = [...(text.match(/^ {2}files:\n((?: {4}- \S+\n?)+)/m)?.[1] ?? '').matchAll(/- (\S+)/g)].map(m => m[1]);
  if (!files.includes(file)) problems.push(`${file}: spec.files must list the file itself`);
  for (const f of files) {
    if (!existsSync(join(root, f))) problems.push(`${file}: ${f} does not exist`);
    if (known.has(f)) problems.push(`${file}: ${f} already belongs to ${known.get(f)}`);
    known.set(f, file);
  }
}
for (const file of find('aws/*/*.tf').filter(f => !f.endsWith('/settings.tf')).concat(find('kubernetes/**/*.yaml'))) {
  if (!known.has(file)) problems.push(`${file}: not listed in any file of catalog/`);
  const folder = file.split('/').slice(0, 3).join('/');
  if (file.startsWith('kubernetes/') && !existsSync(join(root, folder, 'namespace.yaml'))) {
    problems.push(`${file}: ${folder} has no namespace.yaml. Remove the applications before their namespace.`);
  }
}

for (const p of new Set(problems)) console.error(p);
console.log(problems.length ? `${new Set(problems).size} problems` : `OK, ${names.size} resources`);
process.exitCode = problems.length ? 1 : 0;
