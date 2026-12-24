import { generateKeyPairSync } from 'node:crypto';
import { defineConfig } from '@playwright/test';
import { browserDefaults } from './playwright.config';

const mailbox = process.env.OUR_MONEY_E2E_MAIL;
const database = process.env.OUR_MONEY_E2E_DB;
if (!database || !mailbox) throw Error('Run npm run test:e2e:live to create an isolated local database.');
const api = 'http://127.0.0.1:5081';
const web = 'http://127.0.0.1:4201';

export default defineConfig({
  ...browserDefaults,
  testMatch: '**/*.live.spec.ts',
  outputDir: 'test-results/live',
  workers: 1,
  timeout: 60_000,
  use: { ...browserDefaults.use, baseURL: web },
  webServer: [
    {
      command: 'dotnet run --no-build --no-launch-profile --project src/OurMoney.Api -- --urls ' + api,
      cwd: '../backend',
      env: {
        ConnectionStrings__OurMoney: database, ASPNETCORE_ENVIRONMENT: 'Testing',
        Auth__JwtPrivateKey: generateKeyPairSync('ec', { namedCurve: 'prime256v1' })
          .privateKey.export({ type: 'pkcs8', format: 'der' }).toString('base64'),
        Auth__WebUrl: web, Auth__CaptureDirectory: mailbox, Auth__RequestsPerMinute: '1000',
        Auth__GoogleClientId: '', Auth__RegistrationEnabled: 'true',
      },
      url: api + '/health',
    },
    {
      command: 'npm start -- --host 127.0.0.1 --port 4201',
      env: { OUR_MONEY_API: api },
      url: web,
    },
  ],
});
