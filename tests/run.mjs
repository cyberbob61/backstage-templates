// Runs every template through the dry run of a Backstage app and checks the files it makes.
// Nothing is published. Needs Node 22+, Docker, Terraform, and an app where these templates,
// infrastructure/catalog/dev/namespace-demo.yaml and examples/resources.yaml are registered.
// Usage: node tests/run.mjs [http://localhost:7008]
import { execFileSync } from 'node:child_process';
import { cpSync, existsSync, globSync, mkdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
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
  ['aws-s3-bucket', { name: 'order-files', description: 'Photos and invoices of orders', environment: 'dev', owner, versioning: true, expireDays: 0, component: 'component:default/orders' }, repo],
  ['aws-s3-bucket', { name: 'logs', description, environment: 'prod', owner, versioning: false, expireDays: 90 }, repo],
  ['aws-postgresql', { name: 'orders', description, environment: 'dev', owner, size: 'small', version: '18' }, repo],
  ['aws-postgresql', { name: 'orders', description, environment: 'prod', owner, size: 'large', version: '17' }, repo],
  ['aws-sqs-queue', { name: 'order-events', description: 'New and changed orders', environment: 'dev', owner, fifo: true, processingSeconds: 120 }, repo],
  ['kubernetes-namespace', { name: 'payments', description, environment: 'dev', size: 'small', owner }, repo],
  ['kubernetes-namespace', { name: 'payments', description, environment: 'prod', size: 'large', owner }, repo],
  ['deploy-application', { name: 'orders-api', namespace: demo, ...app, size: 'small', maxReplicas: 3, public: true, component: 'component:default/orders' }, repo],
  ['background-worker', { name: 'mailer', namespace: demo, image: 'ghcr.io/acme/mailer:2.1.0', size: 'small', maxReplicas: 4 }, repo],
  ['scheduled-job', { name: 'nightly-report', namespace: demo, image: 'ghcr.io/acme/reports:0.9.2', command: 'node report.js --title "Orders of the day"', schedule: '0 3 * * *', timeZone: 'Europe/Berlin', maxMinutes: 60, size: 'small' }, repo],
  ['scheduled-job', { name: 'clean-up', namespace: demo, image: app.image, schedule: '*/15 * * * *', timeZone: 'Etc/UTC', maxMinutes: 10, size: 'medium' }, repo],
  ['aws-dynamodb-table', { name: 'sessions', description: 'Sessions of users', environment: 'dev', owner, key: 'userId', sortKey: 'createdAt', expireAttribute: 'expires' }, repo],
  ['aws-dynamodb-table', { name: 'flags', description, environment: 'prod', owner, key: 'id' }, repo],
  ['aws-cache', { name: 'sessions', description, environment: 'dev', owner, size: 'small' }, repo],
  ['aws-secret', { name: 'payment-keys', description: 'Keys of the payment provider', environment: 'dev', owner }, repo],
  ['aws-static-website', { name: 'docs', description, environment: 'prod', owner, repository: 'acme/docs', singlePage: true }, repo],
  ['aws-access', { application: 'resource:default/app-demo-dev-orders-api', resources: ['s3-dev-order-files', 'sqs-dev-order-events', 'dynamodb-dev-sessions', 'secret-dev-payment-keys'].map(n => `resource:default/${n}`), write: true }, repo],
  ['connect-secret', { application: 'resource:default/app-demo-dev-orders-api', secret: 'resource:default/secret-dev-payment-keys' }, repo],
  ['change-application', { application: 'resource:default/app-demo-dev-orders-api' }, join(out, 'same')],
  ['change-application', { application: 'resource:default/app-demo-dev-mailer' }, join(out, 'same')],
  ['change-application', { application: 'resource:default/app-demo-dev-nightly-report' }, join(out, 'same')],
  ['change-application', { application: 'resource:default/app-demo-dev-orders-api', image: 'ghcr.io/acme/orders:1.5.0', size: 'large' }, join(out, 'changed')],
  ['preview-environment', { name: 'new-checkout', ...app, days: 3, owner }, repo],
  ['aws-lambda-api', { name: 'prices', description: 'Prices with discounts', environment: 'dev', language: 'node', size: 'small', code: 'new', owner }, join(out, 'prices-node')],
  ['aws-lambda-api', { name: 'search', description, environment: 'dev', language: 'python', size: 'medium', privateNetwork: true, code: 'new', owner }, join(out, 'search-python')],
  ['aws-lambda-api', { name: 'prices', description, environment: 'prod', language: 'node', size: 'large', code: 'existing', repository: 'acme/prices', component: 'component:default/orders', owner }, join(out, 'prices-prod')],
  ['aws-ecs-service', { name: 'billing', environment: 'dev', ...app, size: 'small', maxReplicas: 3, owner }, repo],
  ['aws-access', { application: 'resource:default/lambda-dev-prices', resources: ['resource:default/dynamodb-dev-sessions'], write: true }, repo],
  ['aws-access', { application: 'resource:default/ecs-dev-billing', resources: ['resource:default/s3-dev-order-files'] }, repo],
  ['change-application', { application: 'resource:default/ecs-dev-billing' }, join(out, 'same')],
  ['new-service', { name: 'orders-java', description, language: 'java', owner }, join(out, 'orders-java')],
  ['new-service', { name: 'orders-node', description, language: 'node', owner }, join(out, 'orders-node')],
  ['new-service', { name: 'orders-python', description, language: 'python', owner, system: 'system:default/shop' }, join(out, 'orders-python')],
  ['kubernetes-namespace', { name: 'demo', description: 'A namespace to try the templates', environment: 'prod', size: 'medium', owner }, repo],
  ['aws-ecs-service', { name: 'billing', environment: 'prod', ...app, image: 'ghcr.io/acme/orders:1.3.0', size: 'medium', maxReplicas: 6, owner }, repo],
  ['promote-application', { application: 'resource:default/app-demo-dev-orders-api' }, repo],
  ['promote-application', { application: 'resource:default/app-demo-dev-nightly-report' }, repo],
  ['promote-application', { application: 'resource:default/ecs-dev-billing', notes: 'New prices' }, join(out, 'promoted')],
  ['restart-application', { application: 'resource:default/app-demo-dev-mailer', reason: 'It hangs' }, join(out, 'restarted')],
  ['restart-application', { application: 'resource:default/ecs-dev-billing', reason: 'It hangs' }, join(out, 'restarted')],
  ['lock-deployments', { application: 'resource:default/app-demo-dev-orders-api', reason: description }, repo],
  ['extend-preview', { preview: 'resource:default/preview-new-checkout', days: 7 }, join(out, 'extended')],
  ['aws-temporary-access', { name: 'fix-orders', person: 'ann@example.com', resources: ['resource:default/s3-dev-order-files', 'resource:default/dynamodb-dev-sessions'], lastDay: new Date(Date.now() + 7 * 86400e3).toISOString().slice(0, 10), reason: description, owner }, repo],
  ['remove-resource', { resource: demo, reason: 'Not needed', confirm: 'delete' }, join(out, 'removed')],
];

// The set of AWS Harmonix: one file per template, the skeletons are shared with the other templates.
const region = { prefix: 'acme', description, account: '123456789012', region: 'eu-central-1', owner };
const clusterAdminRole = 'arn:aws:iam::123456789012:role/admins';
const cidr = '10.20.0.0/16';
for (const [name, values] of [
  ['aws-basic-environment-provider', { name: 'basic-dev' }],
  ['aws-ecs-environment-provider', { name: 'ecs-dev', cidr, role: 'arn:aws:iam::123456789012:role/platform' }],
  ['aws-ecs-ec2-environment-provider', { name: 'ecs-ec2-dev', cidr, instanceType: 't3.medium', maxCapacity: 3 }],
  ['aws-tf-ecs-environment-provider', { name: 'ecs-tf-dev', cidr, albName: 'acme-dev' }],
  ['aws-eks-environment-provider', { name: 'eks-dev', cidr, nodeType: 'auto', apiAccess: 'private', clusterAdminRole }],
  ['aws-eks-environment-existing-cluster-provider', { name: 'eks-old', clusterName: 'main', clusterAdminRole }],
  ['aws-serverless-environment-provider', { name: 'serverless-dev', cidr }],
  ['aws-gen-ai-environment-provider', { name: 'gen-ai-dev', cidr }],
]) cases.push([name, { ...region, ...values }, repo]);
cases.push(
  ['aws-environment', { name: 'Test in Europe', shortName: 'test-eu', description, owner, environmentType: 'non-prod', providers: ['resource:default/provider-ecs-dev', 'resource:default/provider-eks-dev'] }, repo],
  ['aws-environment', { name: 'Production in Asia', shortName: 'prod-asia', description, owner, environmentType: 'prod', approval: true, providers: ['resource:default/provider-basic-dev'] }, repo],
  ['aws-s3-resource', { name: 'hx-files', description, environment: 'dev', owner }, repo],
  ['aws-secretsmanager-resource', { name: 'hx-keys', description, environment: 'dev', owner }, repo],
);
for (const engine of ['postgresql', 'mysql', 'mariadb', 'aurora_postgresql', 'aurora_mysql']) {
  cases.push(['aws-rds-resource', { name: `hx-${engine.replace('_', '-')}`, description, environment: 'dev', owner, engine, size: 'small' }, repo]);
}
const ecsExamples = ['example-nodejs', 'example-nodejs-microservice', 'example-nodejs-rds', 'example-tf-nodejs', 'example-python-flask', 'example-springboot'];
const eksExamples = ['example-python-flask-eks', 'example-springboot-eks', 'example-eks-nodejs-rds-helm', 'example-eks-nodejs-rds-kustomize'];
const lambdaExamples = ['example-serverless-rest-api', 'aws-gen-ai-rag'];
const examplesFolders = [...ecsExamples, ...eksExamples, ...lambdaExamples];
examplesFolders.forEach((name, i) => cases.push([name, { name: `hx-app-${i}`, description, owner, ...(eksExamples.includes(name) ? { namespace: demo } : { environment: 'dev' }) }, join(out, name)]));

const templates = join(root, 'templates');
for (const [name, values, folder] of cases) {
  const single = existsSync(join(templates, `${name}.yaml`));
  const dir = single ? templates : join(templates, name);
  const entity = single ? readFileSync(join(templates, `${name}.yaml`), 'utf8').match(/^ {2}name: (\S+)$/m)[1] : name;
  const template = await (await fetch(`${base}/api/catalog/entities/by-name/template/default/${entity}`, { headers })).json();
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
  console.log(`made  ${name} ${values.name ?? ''}: ${body.directoryContents.length} files`);
}

// "API on Lambda" and the examples make two folders: the code for a new repository and the files for the infrastructure.
for (const name of ['prices-node', 'search-python', 'prices-prod', ...examplesFolders]) cpSync(join(out, name, 'infrastructure'), repo, { recursive: true });

const text = (...f) => readFileSync(join(out, ...f), 'utf8');
// The catalog of the app has the applications from examples/, they must be the ones made here.
const examples = readFileSync(join(root, 'examples/resources.yaml'), 'utf8').replaceAll('\r\n', '\n').split(/^---\n/m).slice(1);
for (const example of examples) {
  const file = example.match(/- (catalog\/\S+)/)[1];
  if (example.trim() !== text('infrastructure', file).trim()) throw new Error(`examples/resources.yaml differs from ${file}`);
}
// A change without new values must not change anything.
for (const f of globSync('**/*.{yaml,tf}', { cwd: join(out, 'same') })) {
  if (text('same', f) !== text('infrastructure', f)) throw new Error(`"Change an application" makes a different ${f}`);
}
const changed = text('changed', 'kubernetes/dev/demo/orders-api.yaml');
if (!changed.includes('orders:1.5.0') || !changed.includes('memory: &memory 1Gi')) throw new Error('"Change an application" lost the new values');

const contains = (folder, file, ...parts) => {
  const missing = parts.filter(p => !text(folder, file).includes(p));
  if (missing.length) throw new Error(`${folder}/${file} has no ${missing}`);
};
// The version comes from development, the rest stays as it was in production.
contains('promoted', 'aws/prod/ecs-billing.tf', 'orders:1.4.0', '"medium"', '= 6');
contains('infrastructure', 'kubernetes/prod/demo/orders-api.yaml', 'namespace: demo-prod', 'orders:1.4.0', 'PodDisruptionBudget', 'orders-api.demo-prod.');
contains('restarted', 'kubernetes/dev/demo/mailer.yaml', 'platform/restart: "run-');
contains('restarted', 'catalog/dev/app-demo-dev-mailer.yaml', 'restart: "run-', 'mailer:2.1.0');
contains('restarted', 'aws/dev/ecs-billing.tf', 'restart      = "run-');
contains('extended', 'kubernetes/preview/new-checkout/namespace.yaml', 'platform/ttl-days: "10"');
contains('extended', 'catalog/preview/new-checkout.yaml', 'days: 10');

// Workflows and code may contain these on purpose.
const made = globSync(['infrastructure/{aws,platform,catalog,kubernetes}/**/*.{tf,yaml}', 'orders-*/{*.yaml,*.xml,README.md,package.json}', '*/service/{*.yaml,*.md,*.xml,package.json,deploy/**/*.yaml}'], { cwd: out });
const unfinished = made.filter(f => /\{%|\$\{\{|\[object|undefined/.test(readFileSync(join(out, f), 'utf8')));
if (unfinished.length) throw new Error(`Not filled in: ${unfinished}`);

const run = (title, command, args, cwd = repo) => {
  console.log(`check ${title}`);
  execFileSync(command, args, { cwd, stdio: ['ignore', 'ignore', 'inherit'], env: { ...process.env, MSYS_NO_PATHCONV: '1' } });
};
run('catalog', process.execPath, ['scripts/check.mjs']);
run('manifests', 'docker', ['run', '--rm', '-v', `${repo}:/w`, '-w', '/w', 'ghcr.io/yannh/kubeconform:v0.8.0', '-strict', '-schema-location', 'default', '-schema-location', 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json', 'kubernetes', 'argocd']);
run('terraform fmt', 'terraform', ['fmt', '-check', '-recursive']);
for (const folder of ['promoted', 'restarted']) run(`terraform fmt ${folder}`, 'terraform', ['fmt', '-check', '-recursive'], join(out, folder));
for (const env of ['dev', 'prod']) {
  run(`terraform ${env}`, 'terraform', ['init', '-backend=false', '-input=false'], join(repo, 'aws', env));
  run(`terraform validate ${env}`, 'terraform', ['validate'], join(repo, 'aws', env));
}
for (const dir of globSync('platform/*', { cwd: repo })) {
  run(`terraform ${dir}`, 'terraform', ['init', '-backend=false', '-input=false'], join(repo, dir));
  run(`terraform validate ${dir}`, 'terraform', ['validate'], join(repo, dir));
}
run('automatic merge', process.execPath, ['--test', join(root, 'tests/scripts.test.mjs')], root);
const code = { 'prices-node': ['node:24-alpine', 'npm', 'test'], 'search-python': ['python:3.14-slim', 'python', '-m', 'unittest'], 'aws-gen-ai-rag': ['python:3.14-slim', 'python', '-m', 'unittest'] };
for (const [name, command] of Object.entries(code)) run(`code ${name}`, 'docker', ['run', '--rm', '-v', `${join(out, name, 'service')}:/w:ro`, '-w', '/w', '-e', 'PYTHONDONTWRITEBYTECODE=1', ...command]);
for (const language of ['node', 'python', 'java']) run(`image ${language}`, 'docker', ['build', '-q', '-t', `backstage-templates-test-${language}`, '.'], join(out, `orders-${language}`));
const chart = join(out, 'example-eks-nodejs-rds-helm/service/deploy');
run('chart', 'docker', ['run', '--rm', '-v', `${chart}:/w:ro`, 'alpine/helm:3.19.0', 'lint', '/w/chart']);
run('kustomize', 'docker', ['run', '--rm', '-v', `${join(out, 'example-python-flask-eks/service/deploy')}:/w:ro`, 'registry.k8s.io/kustomize/kustomize:v5.7.1', 'build', '/w/overlays/dev']);
console.log('OK');
