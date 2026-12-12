// Says whether a change is simple enough to merge without a person: only new small resources in dev and preview,
// made of the approved modules. Reads the files from Git and never runs them.
// Usage: node scripts/review.mjs <base> <head>
import { execFileSync } from 'node:child_process';

const [base, head] = process.argv.slice(2);
const git = (...args) => execFileSync('git', args, { encoding: 'utf8' });
const reasons = [];

const allowedPath = /^(aws\/dev\/[\w-]+\.tf|kubernetes\/(dev|preview)\/[\w-]+\/[\w-]+\.yaml|catalog\/(dev|preview)\/[\w-]+\.yaml)$/;
// Access to data, connected secrets and public websites always need a person, so they are not in these lists.
const allowedModules = ['s3-bucket', 'postgres', 'sqs-queue', 'dynamodb-table', 'cache', 'secret'];
// One comment and one module block with plain values: no resources, expressions or other sources.
const moduleOnly = /^(#[^\n]*\n)?module "[\w-]+" \{\n {2}source += "\.\.\/\.\.\/modules\/([\w-]+)"\n(\n| {2}\w+ += ("[^"\\$%]*"|local\.\w+|true|false|\d+)\n)+\}\n$/;
const allowedKinds = new Set([
  'Namespace', 'ResourceQuota', 'LimitRange', 'NetworkPolicy', 'RoleBinding',
  'ServiceAccount', 'Deployment', 'CronJob', 'Service', 'HorizontalPodAutoscaler', 'PodDisruptionBudget', 'Ingress',
]);

const changes = git('diff', '--no-renames', '--name-status', `${base}...${head}`).trim().split('\n').filter(Boolean);
if (changes.length === 0) reasons.push('nothing changed');
for (const line of changes) {
  const [status, file] = line.split('\t');
  if (status !== 'A') {
    reasons.push(`${file}: changes or deletes an existing file`);
    continue;
  }
  if (!allowedPath.test(file)) {
    reasons.push(`${file}: outside of dev and preview`);
    continue;
  }
  const text = git('show', `${head}:${file}`).replaceAll('\r\n', '\n');
  if (file.endsWith('.tf')) {
    if (!allowedModules.includes(text.match(moduleOnly)?.[2])) reasons.push(`${file}: not a plain call of an allowed module`);
    if (/^ +size += "large"$/m.test(text)) reasons.push(`${file}: large size`);
  }
  if (file.startsWith('kubernetes/')) {
    for (const [, kind] of text.matchAll(/^kind: *(.*)$/gm)) if (!allowedKinds.has(kind)) reasons.push(`${file}: ${kind}`);
    if (/amazonaws\.com/.test(text)) reasons.push(`${file}: rights in AWS`);
    for (const part of text.split(/^---$/m)) {
      if (/^kind: Namespace$/m.test(part) && !/^ +pod-security\.kubernetes\.io\/enforce: restricted$/m.test(part)) reasons.push(`${file}: weaker pod security`);
      if (/^kind: RoleBinding$/m.test(part) && !/^roleRef:\n {2}apiGroup: \S+\n {2}kind: ClusterRole\n {2}name: (edit|view)$/m.test(part)) reasons.push(`${file}: unusual rights`);
    }
  }
}

for (const r of reasons) console.error(r);
console.log(reasons.length ? 'needs a person' : 'simple');
process.exitCode = reasons.length ? 1 : 0;
