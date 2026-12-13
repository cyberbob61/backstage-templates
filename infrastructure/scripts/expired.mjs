// Lists preview environments older than their platform/ttl-days and temporary access after its last day.
// With --delete removes their files.
// The age of a preview counts from the first commit of the folder, so the checkout needs the full history.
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
// The role does not work after the last day anyway, the next run of Terraform deletes it.
for (const file of globSync('catalog/*/temporary-*.yaml').map(f => f.replaceAll('\\', '/'))) {
  const text = readFileSync(file, 'utf8');
  const lastDay = Date.parse(`${text.match(/^ {2}lastDay: "(\S+)"/m)?.[1]}T23:59:59Z`);
  if (!(lastDay < Date.now())) continue;
  console.log(file.slice(file.lastIndexOf('/') + 1, -'.yaml'.length));
  if (remove) for (const f of [file, file.replace(/^catalog\/(.*)\.yaml$/, 'aws/$1.tf')]) rmSync(f, { force: true });
}
