import { execFileSync, spawn } from 'node:child_process';
import { generateKeyPairSync, randomUUID } from 'node:crypto';
import { once } from 'node:events';
import { mkdtempDisposableSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { createInterface } from 'node:readline';

const mobile = resolve(import.meta.dirname, '..');
const backend = resolve(mobile, '../backend');
const port = Number(process.env.PGPORT ?? 5432);
if (!Number.isInteger(port) || port < 1 || port > 65535) throw Error('PGPORT must be a valid TCP port.');
const host = process.env.PGHOST ?? 'localhost';
if (!['localhost', '127.0.0.1', '::1'].includes(host)) throw Error('PGHOST must be a loopback host.');
const database = 'our_money_sync_test_' + randomUUID().replaceAll('-', '');
const connection = `Host=${host};Port=${port};Database=${database}`;
const postgres = ['-h', host, '-p', String(port)];
const commands = { stdio: 'inherit' };

const interrupted = new AbortController();
for (const signal of ['SIGINT', 'SIGTERM']) {
  process.once(signal, () => interrupted.abort(Error(`Received ${signal}.`)));
}

// Only a database created by this invocation enters the cleanup block.
execFileSync('createdb', [...postgres, database], commands);
try {
  using mailbox = mkdtempDisposableSync(join(tmpdir(), 'our-money-sync-mail-'));
  const env = {
    ...process.env,
    ASPNETCORE_ENVIRONMENT: 'Testing',
    DOTNET_ENVIRONMENT: 'Testing',
    ConnectionStrings__OurMoney: connection,
    Auth__JwtPrivateKey: generateKeyPairSync('ec', { namedCurve: 'prime256v1' })
      .privateKey.export({ type: 'pkcs8', format: 'der' }).toString('base64'),
    Auth__WebUrl: 'http://127.0.0.1',
    Auth__CaptureDirectory: mailbox.path,
    Auth__RequestsPerMinute: '1000',
    Auth__RegistrationEnabled: 'true',
    Sync__MinimumAppVersion: '1',
    Logging__LogLevel__Default: 'Warning',
    'Logging__LogLevel__Microsoft.Hosting.Lifetime': 'Information',
  };
  execFileSync('dotnet', ['ef', 'database', 'update', '--project', 'src/OurMoney.Api', '--configuration', 'Release'],
    { ...commands, cwd: backend, env });

  interrupted.signal.throwIfAborted();
  const app = join(backend, 'src/OurMoney.Api');
  const api = spawn('dotnet', ['bin/Release/net10.0/OurMoney.Api.dll', '--urls', 'http://127.0.0.1:0'],
    { cwd: app, env, stdio: ['ignore', 'pipe', 'inherit'] });
  const apiClosed = new Promise(resolve => api.once('close', resolve));
  const lines = createInterface({ input: api.stdout });
  try {
    const url = await listeningUrl(api, lines);
    const flutter = spawn('flutter', ['test', '--no-pub', 'test/live/sync_live_test.dart'], {
      ...commands, cwd: mobile, signal: interrupted.signal,
      env: { ...process.env, OUR_MONEY_SYNC_TEST_URL: url, OUR_MONEY_SYNC_TEST_MAIL: mailbox.path },
    });
    const [code, signal] = await once(flutter, 'close');
    if (code !== 0) throw Error(`Live sync tests exited with ${signal ?? code}.`);
  } finally {
    lines.close();
    api.kill();
    // Keep a hung shutdown from holding the disposable database open.
    const force = setTimeout(() => api.kill('SIGKILL'), 5000);
    try { await apiClosed; } finally { clearTimeout(force); }
  }
} finally {
  execFileSync('dropdb', [...postgres, '--force', database], commands);
}

async function listeningUrl(api, lines) {
  const signal = AbortSignal.any([interrupted.signal, AbortSignal.timeout(30000)]);
  const ready = once(api, 'listening-url', { signal });
  const closed = once(api, 'close', { signal }).then(([code]) => {
    throw Error(`The API stopped during startup (${code}).`);
  });
  lines.on('line', line => {
    process.stdout.write(line + '\n');
    const match = line.match(/Now listening on: (http:\/\/127\.0\.0\.1:\d+)\s*$/);
    if (match) api.emit('listening-url', match[1]);
  });
  const [url] = await Promise.race([ready, closed]);
  return url;
}
