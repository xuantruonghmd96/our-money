import { mkdtempDisposableSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { randomUUID } from 'node:crypto';
import { execFileSync } from 'node:child_process';

const database = 'our_money_web_test_' + randomUUID().replaceAll('-', '');
const connection = 'Host=localhost;Port=5432;Database=' + database;
const server = ['-h', 'localhost', '-p', '5432'];
const options = { stdio: 'inherit' };

// A failed create never enters the cleanup block. Only this run's own database is dropped.
execFileSync('createdb', [...server, database], options);
try {
  execFileSync('dotnet', ['ef', 'database', 'update', '--project', 'src/OurMoney.Api', '--connection', connection],
    { ...options, cwd: '../backend' });
  using mailbox = mkdtempDisposableSync(join(tmpdir(), 'our-money-mail-'));
  execFileSync(process.execPath, ['node_modules/@playwright/test/cli.js', 'test', ...process.argv.slice(2)],
    { ...options, env: { ...process.env, OUR_MONEY_E2E_DB: connection, OUR_MONEY_E2E_MAIL: mailbox.path } });
} finally {
  execFileSync('dropdb', [...server, '--force', database], options);
}
