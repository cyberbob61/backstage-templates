// Lists preview environments older than their platform/ttl-days. With --delete removes their files.
// The age counts from the first commit of the folder, so the checkout needs the full history.
import { execFileSync } from 'node:child_process';
import { globSync, readFileSync, rmSync } from 'node:fs';

const remove = process.argv.includes('--delete');
for (const file of globSync('kubernetes/preview/*/namespace.yaml').map(f => f.replaceAll('\\', '/'))) {
  const days = Number(readFileSync(file, 'utf8').match(/platform\/ttl-days: "(\d+)"/)?.[1]);
  const added = execFileSync('git', ['log', '--diff-filter=A', '--format=%ct', '-1', '--', file], { encoding: 'utf8' }).trim();
  if (!days || !added || Date.now() / 1000 - Number(added) < days * 86400) continue;
  const name = file.split('/')[2];
  console.log(name);
  if (remove) {
    rmSync(`kubernetes/preview/${name}`, { recursive: true });
    rmSync(`catalog/preview/${name}.yaml`, { force: true });
  }
}
