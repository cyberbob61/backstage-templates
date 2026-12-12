// Runs every template through the dry run of a Backstage app and checks the files it makes.
// Nothing is published. Needs Node 22+, Docker, Terraform, and an app where these templates and
// infrastructure/catalog/dev/namespace-demo.yaml are registered.
// Usage: node tests/run.mjs [http://localhost:7008]
import { execFileSync } from 'node:child_process';
import { cpSync, globSync, mkdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';

const base = process.argv[2] ?? 'http://localhost:7008';
const root = resolve(import.meta.dirname, '..');
const out = join(root, 'tests/out');
const repo = join(out, 'infrastructure');
rmSync(out, { recursive: true, force: true });
cpSync(join(root, 'infrastructure'), repo, { recursive: true, filter: f => !f.includes('.terraform') });

const guest = await fetch(`${base}/api/auth/guest/refresh`, { method: 'POST', headers: { 'X-Requested-With': 'XMLHttpRequest', Origin: base } });
const headers = { authorization: `Bearer ${(await guest.json()).backstageIdentity.token}`, 'content-type': 'application/json' };

const owner = 'group:default/platform';
const description = 'Check: "quotes", # signs and ünicode';
const app = { image: 'ghcr.io/acme/orders:1.4.0', port: 8080, healthPath: '/healthz' };
const demo = 'resource:default/namespace-dev-demo';
// template, values, folder for the result
const cases = [
  ['aws-s3-bucket', { name: 'order-files', description, environment: 'dev', owner, versioning: true, expireDays: 0, component: 'component:default/orders' }, repo],
  ['aws-s3-bucket', { name: 'logs', description, environment: 'prod', owner, versioning: false, expireDays: 90 }, repo],
  ['aws-postgresql', { name: 'orders', description, environment: 'dev', owner, size: 'small', version: '18' }, repo],
  ['aws-postgresql', { name: 'orders', description, environment: 'prod', owner, size: 'large', version: '17' }, repo],
  ['aws-sqs-queue', { name: 'order-events', description, environment: 'dev', owner, fifo: true, processingSeconds: 120 }, repo],
  ['kubernetes-namespace', { name: 'payments', description, environment: 'dev', size: 'small', owner }, repo],
  ['kubernetes-namespace', { name: 'payments', description, environment: 'prod', size: 'large', owner }, repo],
  ['deploy-application', { name: 'orders-api', namespace: demo, ...app, size: 'small', maxReplicas: 3, public: true, component: 'component:default/orders' }, repo],
  ['deploy-application', { name: 'worker', namespace: demo, ...app, size: 'medium', maxReplicas: 2, public: false }, repo],
  ['preview-environment', { name: 'new-checkout', ...app, days: 3, owner }, repo],
  ['new-service', { name: 'orders-node', description, language: 'node', owner }, join(out, 'orders-node')],
  ['new-service', { name: 'orders-python', description, language: 'python', owner, system: 'system:default/shop' }, join(out, 'orders-python')],
  ['remove-resource', { resource: demo, reason: 'Not needed', confirm: 'delete' }, join(out, 'removed')],
];

for (const [name, values, folder] of cases) {
  const dir = join(root, 'templates', name);
  const template = await (await fetch(`${base}/api/catalog/entities/by-name/template/default/${name}`, { headers })).json();
  const directoryContents = globSync('**/*', { cwd: dir, dot: true })
    .concat(globSync('**/.*', { cwd: dir }), globSync('**/.github/**/*', { cwd: dir }))
    .filter((f, i, all) => all.indexOf(f) === i && statSync(join(dir, f)).isFile())
    .map(f => ({ path: f.replaceAll('\\', '/'), base64Content: readFileSync(join(dir, f)).toString('base64') }));
  const response = await fetch(`${base}/api/scaffolder/v2/dry-run`, {
    method: 'POST',
    headers,
    body: JSON.stringify({ template, values, directoryContents }),
  });
  const body = await response.json();
  if (!response.ok) throw new Error(`${name}: ${JSON.stringify(body).slice(0, 1500)}`);
  const failed = body.log.find(l => l.body.status === 'failed');
  if (failed) throw new Error(`${name}: ${failed.body.message}`);
  for (const f of body.directoryContents) {
    const file = join(folder, f.path);
    mkdirSync(dirname(file), { recursive: true });
    writeFileSync(file, Buffer.from(f.base64Content, 'base64'));
  }
  console.log(`made  ${name} ${values.name}: ${body.directoryContents.length} files`);
}

// Workflows and code may contain these on purpose.
const made = globSync(['infrastructure/{aws,catalog,kubernetes}/**/*.{tf,yaml}', 'orders-*/{*.yaml,README.md,package.json}'], { cwd: out });
const unfinished = made.filter(f => /\{%|\$\{\{|\[object|undefined/.test(readFileSync(join(out, f), 'utf8')));
if (unfinished.length) throw new Error(`Not filled in: ${unfinished}`);

const run = (title, command, args, cwd = repo) => {
  console.log(`check ${title}`);
  execFileSync(command, args, { cwd, stdio: ['ignore', 'ignore', 'inherit'], env: { ...process.env, MSYS_NO_PATHCONV: '1' } });
};
run('catalog', process.execPath, ['scripts/check.mjs']);
run('manifests', 'docker', ['run', '--rm', '-v', `${repo}:/w`, '-w', '/w', 'ghcr.io/yannh/kubeconform:v0.8.0', '-strict', 'kubernetes']);
run('terraform fmt', 'terraform', ['fmt', '-check', '-recursive', 'aws']);
for (const env of ['dev', 'prod']) {
  run(`terraform ${env}`, 'terraform', ['init', '-backend=false', '-input=false'], join(repo, 'aws', env));
  run(`terraform validate ${env}`, 'terraform', ['validate'], join(repo, 'aws', env));
}
run('automatic merge', process.execPath, ['--test', join(root, 'tests/scripts.test.mjs')], root);
for (const language of ['node', 'python']) run(`image ${language}`, 'docker', ['build', '-q', '-t', `backstage-templates-test-${language}`, '.'], join(out, `orders-${language}`));
console.log('OK');
