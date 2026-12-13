import { spawnSync } from 'node:child_process';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const script = resolve(
  fileURLToPath(new URL('.', import.meta.url)),
  'init-gitprofile-session.ps1',
);
const shells =
  process.platform === 'win32'
    ? ['pwsh.exe', 'powershell.exe']
    : ['pwsh', 'powershell'];

for (const shell of shells) {
  const result = spawnSync(
    shell,
    ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script],
    { stdio: 'inherit', windowsHide: true },
  );

  if (!result.error) {
    process.exit(result.status ?? 1);
  }
}

console.error(
  'PowerShell was not found. Install pwsh or Windows PowerShell and retry.',
);
process.exit(1);
