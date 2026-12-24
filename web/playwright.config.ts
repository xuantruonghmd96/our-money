import { defineConfig, type PlaywrightTestConfig } from '@playwright/test';

const web = 'http://127.0.0.1:4202';

export const browserDefaults = {
  testDir: './e2e',
  use: {
    channel: process.env.OUR_MONEY_BROWSER,
    viewport: { width: 390, height: 844 },
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
  },
} satisfies PlaywrightTestConfig;

export default defineConfig({
  ...browserDefaults,
  testMatch: '**/*.browser.spec.ts',
  outputDir: 'test-results/browser',
  workers: 2,
  use: { ...browserDefaults.use, baseURL: web, timezoneId: 'Asia/Ho_Chi_Minh' },
  webServer: { command: 'npm start -- --host 127.0.0.1 --port 4202', url: web },
});
