// Refuses a change of an application while it is locked. A lock works once it is in the main branch,
// and a request that deletes the lock itself passes.
// Usage: node scripts/locks.mjs <base> [head]
import { execFileSync } from 'node:child_process';

const [base, head = 'HEAD'] = process.argv.slice(2);
const git = (...args) => execFileSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
const list = (ref, ...paths) => git('ls-tree', '-r', '--name-only', ref, '--', ...paths).trim().split('\n').filter(Boolean);
const read = file => git('show', `${base}:${file}`).replaceAll('\r\n', '\n');

const changed = new Set(git('diff', '--no-renames', '--name-only', `${base}...${head}`).trim().split('\n'));
const still = new Set(list(head, 'catalog'));
const problems = [];
for (const file of list(base, 'catalog').filter(f => /^catalog\/[\w-]+\/lock-[\w-]+\.yaml$/.test(f) && still.has(f))) {
  const lock = read(file);
  const application = lock.match(/^ {2}dependsOn:\n {4}- resource:default\/(\S+)$/m)?.[1];
  const entity = file.replace(/lock-[\w-]+\.yaml$/, `${application}.yaml`);
  const files = [...(read(entity).match(/^ {2}files:\n((?: {4}- \S+\n?)+)/m)?.[1] ?? '').matchAll(/- (\S+)/g)].map(m => m[1]);
  if (files.some(f => changed.has(f))) problems.push(`${application} is locked: ${lock.match(/^ {2}description: (.*)$/m)?.[1]}. To unlock, delete ${file}.`);
}

for (const p of problems) console.error(p);
console.log(problems.length ? 'locked' : 'OK');
process.exitCode = problems.length ? 1 : 0;
