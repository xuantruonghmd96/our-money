import { expect, test as playwright, type Page, type Route } from '@playwright/test';
import type { Category, MoneyEvent, Session } from '../src/app/core/api/client';

export { expect };

export const cash = {
  id: 'cash', name: 'Leather Wallet', type: 'regular', currency: 'VND', icon: 'basic.wallet', isArchived: false, excludeFromTotal: false,
  balanceMinor: 0, projectedBalanceMinor: 0, transactionCount: 0,
  creditLimitMinor: null, amountOwedMinor: null, availableCreditMinor: null,
};
export const other: Category = {
  id: 'expense.other', systemKey: 'expense.other', name: null, type: 'expense',
  icon: null, parentId: null, walletIds: null, hiddenFromCreation: false,
};
export const event = {
  id: 'trip', name: 'Da Lat trip', icon: 'event.tent', startDate: null, endDate: null, note: null, totals: [],
} satisfies MoneyEvent;
export const expense = {
  id: 'lunch', walletId: cash.id, categoryId: other.id, currency: cash.currency, type: 'expense', direction: 'outflow',
  amountMinor: 12345, localDate: '2026-01-15', occurredAt: '2026-01-15T09:00:00Z', note: 'Lunch',
  includeInReports: true, reportFlagOverridden: false, participantId: null, participantName: null,
  eventId: null, eventName: null, pairedTransactionId: null, transferRate: null,
};
export const emptyDebt = { theyOweYouMinor: 0, youOweMinor: 0, netMinor: 0 };
export const emptyReport = {
  from: null, to: null, currency: cash.currency, inflowMinor: 0, outflowMinor: 0, netMinor: 0,
  openingBalanceMinor: 0, endingBalanceMinor: 0, netIncomeMinor: 0,
  categories: [], debt: emptyDebt, omittedCurrencies: [],
};
const session: Session = {
  userId: 'browser-user', email: 'browser@example.com', accessToken: 'mock-token', tokenType: 'Bearer', expiresIn: 1800,
};

type Endpoint = `${'GET' | 'POST' | 'PUT' | 'DELETE'} /${string}`;
type Handler = (route: Route, url: URL) => Promise<void>;
type MockApi = {
  respond(endpoint: Endpoint, json: unknown, status?: number): void;
  handle(endpoint: Endpoint, handler: Handler): void;
};

export const test = playwright.extend<{ api: MockApi }>({
  api: [async ({ page }, use) => {
    const routes = new Map<Endpoint, Handler>();
    const unexpected: string[] = [];
    const api: MockApi = {
      respond: (endpoint, json, status = 200) => routes.set(endpoint, route => route.fulfill({ json, status })),
      handle: (endpoint, handler) => routes.set(endpoint, handler),
    };
    api.respond('GET /auth/options', { registrationEnabled: true, googleClientId: null });
    api.respond('POST /auth/refresh', session);
    api.respond('GET /reports/settings', { baseCurrency: cash.currency, weekStartsOn: 1 });
    api.respond('GET /wallets', [cash]);
    api.respond('GET /wallets/cash', cash);
    api.respond('GET /categories', [other]);
    api.respond('GET /transactions', []);
    api.respond('GET /reports', emptyReport);
    await page.route('**/api/**', async route => {
      const request = route.request();
      const url = new URL(request.url());
      const path = url.pathname.startsWith('/api/v1/') ? url.pathname.slice('/api/v1'.length) : url.pathname;
      const endpoint = request.method() + ' ' + path;
      const handler = routes.get(endpoint as Endpoint);
      if (handler) {
        await handler(route, url);
      } else {
        unexpected.push(endpoint);
        await route.fulfill({ status: 500 });
      }
    });
    await use(api);
    expect(unexpected, 'Unexpected API calls').toEqual([]);
  }, { auto: true }],
});

export async function openApp(page: Page, path = '/transactions') {
  await page.clock.setFixedTime(new Date('2026-01-15T16:59:00Z'));
  await page.addInitScript(userId => localStorage.setItem('our-money.account', userId), session.userId);
  await page.goto(path);
  await expect(page).toHaveURL(url => url.pathname === path);
}
