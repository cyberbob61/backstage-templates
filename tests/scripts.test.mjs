// Checks the scripts of the starter repository on a temporary Git repository with files made by run.mjs.
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { after, beforeEach, test } from 'node:test';

const root = resolve(import.meta.dirname, '..');
const made = join(root, 'tests/out/infrastructure');
const dir = mkdtempSync(join(tmpdir(), 'templates-'));
const git = (...args) => execFileSync('git', ['-c', 'user.name=test', '-c', 'user.email=test@example.com', '-c', 'core.autocrlf=false', ...args], { cwd: dir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
const commit = (date = new Date().toISOString()) => {
  git('add', '-A');
  const env = { ...process.env, GIT_COMMITTER_DATE: date, GIT_AUTHOR_DATE: date };
  execFileSync('git', ['-c', 'user.name=test', '-c', 'user.email=test@example.com', 'commit', '-qm', 'x'], { cwd: dir, env });
};
const script = (name, ...args) => spawnSync(process.execPath, [`scripts/${name}`, ...args], { cwd: dir, encoding: 'utf8' });
const add = (...files) => files.forEach(f => cpSync(join(made, f), join(dir, f), { recursive: true }));
const review = () => {
  commit();
  return script('review.mjs', 'start', 'HEAD');
};

cpSync(join(root, 'infrastructure'), dir, { recursive: true, filter: f => !f.includes('.terraform') });
git('init', '-qb', 'main');
commit();
git('tag', 'start');
beforeEach(() => {
  git('reset', '-q', '--hard', 'start');
  git('clean', '-fdq');
});
after(() => rmSync(dir, { recursive: true, force: true }));

test('small dev resources are simple', () => {
  add('aws/dev/s3-order-files.tf', 'aws/dev/postgres-orders.tf', 'aws/dev/sqs-order-events.tf', 'aws/dev/dynamodb-sessions.tf', 'aws/dev/cache-sessions.tf', 'aws/dev/secret-payment-keys.tf', 'kubernetes/dev/demo/mailer.yaml', 'kubernetes/dev/demo/nightly-report.yaml', 'kubernetes/dev/payments', 'kubernetes/dev/demo/orders-api.yaml', 'kubernetes/preview/new-checkout', 'catalog/preview/new-checkout.yaml');
  const result = review();
  assert.equal(result.stdout.trim(), 'simple', result.stderr);
});

test('prod needs a person', () => {
  add('aws/prod/postgres-orders.tf');
  assert.equal(review().status, 1);
});

const edits = {
  'a changed file': ['aws/dev/settings.tf', t => `${t}\n`],
  'a large size': ['aws/dev/postgres-orders.tf', t => t.replace('"small"', '"large"')],
  'another module source': ['aws/dev/s3-order-files.tf', t => t.replace('../../modules/s3-bucket', 'github.com/someone/module')],
  'an extra block': ['aws/dev/s3-order-files.tf', t => `${t}\nresource "aws_iam_user" "x" {\n  name = "x"\n}\n`],
  'a block before the module': ['aws/dev/s3-order-files.tf', t => `data "external" "x" {\n}\n${t}`],
  'an expression': ['aws/dev/s3-order-files.tf', t => t.replace('"order-files"', '"${file(\'x\')}"')],
  'access to data': ['aws/dev/access-demo-dev-orders-api.tf', t => `${t}\n`],
  'a connected secret': ['kubernetes/dev/demo/orders-api-secrets.yaml', t => `${t}\n`],
  'a role in AWS': ['kubernetes/dev/demo/orders-api.yaml', t => t.replace('  namespace: demo-dev\n', '  namespace: demo-dev\n  annotations:\n    eks.amazonaws.com/role-arn: arn:aws:iam::1:role/x\n')],
  'a workflow': ['.github/workflows/check.yml', t => `${t}\n`],
  'admin rights': ['kubernetes/dev/payments/namespace.yaml', t => t.replace('  name: edit', '  name: cluster-admin')],
  'weaker pod security': ['kubernetes/dev/payments/namespace.yaml', t => t.replace('enforce: restricted', 'enforce: privileged')],
  'another kind': ['kubernetes/dev/demo/orders-api.yaml', t => t.replace('kind: Service', 'kind: "DaemonSet"')],
};
for (const [title, [file, edit]] of Object.entries(edits)) {
  test(`${title} needs a person`, () => {
    const before = readFileSync(join(made, file), 'utf8');
    const text = edit(before);
    assert.notEqual(text, before);
    mkdirSync(dirname(join(dir, file)), { recursive: true });
    writeFileSync(join(dir, file), text);
    const result = review();
    assert.equal(result.status, 1);
    assert.match(result.stderr, new RegExp(file.replaceAll('.', '\\.')));
  });
}

test('the namespace must outlive its applications', () => {
  add('kubernetes/dev/demo/orders-api.yaml', 'catalog/dev/app-demo-dev-orders-api.yaml');
  assert.equal(script('check.mjs').status, 0);
  rmSync(join(dir, 'kubernetes/dev/demo/namespace.yaml'));
  rmSync(join(dir, 'catalog/dev/namespace-demo.yaml'));
  assert.match(script('check.mjs').stderr, /Remove the applications/);
});

test('a resource must outlive the access to it', () => {
  const files = ['aws/dev/s3-order-files.tf', 'catalog/dev/s3-order-files.yaml'];
  add('kubernetes/dev', 'catalog/dev', 'aws/dev');
  assert.equal(script('check.mjs').status, 0);
  files.forEach(f => rmSync(join(dir, f)));
  assert.match(script('check.mjs').stderr, /access-demo-dev-orders-api.yaml: needs s3-dev-order-files/);
});

test('access does not cross environments', () => {
  add('kubernetes/dev', 'catalog/dev', 'aws/dev');
  const file = join(dir, 'catalog/dev/s3-order-files.yaml');
  writeFileSync(file, readFileSync(file, 'utf8').replace('environment: dev', 'environment: prod'));
  assert.match(script('check.mjs').stderr, /another environment/);
});

test('only expired previews are deleted', () => {
  add('kubernetes/preview/new-checkout', 'catalog/preview/new-checkout.yaml');
  commit(new Date(Date.now() - 4 * 86400e3).toISOString());
  assert.equal(script('expired.mjs', '--delete').stdout.trim(), 'new-checkout');
  assert.ok(!existsSync(join(dir, 'kubernetes/preview/new-checkout')) && !existsSync(join(dir, 'catalog/preview/new-checkout.yaml')));

  git('reset', '-q', '--hard', 'start');
  add('kubernetes/preview/new-checkout', 'catalog/preview/new-checkout.yaml');
  commit();
  assert.equal(script('expired.mjs', '--delete').stdout.trim(), '');
});

test('temporary access is deleted after its last day', () => {
  add('aws/dev', 'catalog/dev', 'kubernetes/dev');
  const file = join(dir, 'catalog/dev/temporary-fix-orders.yaml');
  const until = day => writeFileSync(file, readFileSync(file, 'utf8').replace(/lastDay: ".*"/, `lastDay: "${new Date(Date.now() + day * 86400e3).toISOString().slice(0, 10)}"`));
  assert.equal(script('expired.mjs', '--delete').stdout.trim(), '');
  until(0);
  assert.equal(script('expired.mjs', '--delete').stdout.trim(), '');
  until(-1);
  assert.equal(script('expired.mjs', '--delete').stdout.trim(), 'temporary-fix-orders');
  assert.ok(!existsSync(file) && !existsSync(join(dir, 'aws/dev/temporary-fix-orders.tf')));
  assert.equal(script('check.mjs').status, 0);
});

test('temporary access cannot be long', () => {
  add('aws/dev', 'catalog/dev', 'kubernetes/dev');
  assert.equal(script('check.mjs').status, 0);
  const file = join(dir, 'catalog/dev/temporary-fix-orders.yaml');
  for (const day of ['2099-01-01', '2026-99-99']) {
    writeFileSync(file, readFileSync(file, 'utf8').replace(/lastDay: ".*"/, `lastDay: "${day}"`));
    assert.match(script('check.mjs').stderr, /14 days/);
  }
});

test('temporary access needs a person', () => {
  add('aws/dev/temporary-fix-orders.tf', 'catalog/dev/temporary-fix-orders.yaml');
  assert.equal(review().status, 1);
});

test('a locked application cannot be changed', () => {
  add('aws/dev', 'catalog/dev', 'kubernetes/dev');
  commit();
  git('branch', '-f', 'base');
  const locks = () => {
    commit();
    return script('locks.mjs', 'base');
  };
  const touch = f => writeFileSync(join(dir, f), `${readFileSync(join(dir, f), 'utf8')}\n`);
  touch('kubernetes/dev/demo/mailer.yaml');
  assert.equal(locks().status, 0);
  touch('kubernetes/dev/demo/orders-api.yaml');
  assert.match(locks().stderr, /app-demo-dev-orders-api is locked: "Check/);
  rmSync(join(dir, 'catalog/dev/lock-app-demo-dev-orders-api.yaml'));
  assert.equal(locks().status, 0);
});
