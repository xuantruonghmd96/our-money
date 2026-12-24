import activity from '../../shared/fixtures/reports/activity.json';
import { cash, emptyReport, expect, expense, openApp, other, test } from './mock-api';

test('custom dates include the final day and remain selected when opening the report', async ({ page, api }) => {
  const from = '2026-01-11T00:00:00+07:00';
  const to = '2026-01-16T00:00:00+07:00';
  api.handle('GET /reports', async (route, url) => {
    if (url.searchParams.get('period') !== 'custom') {
      await route.fulfill({ json: emptyReport });
      return;
    }
    expect(url.searchParams.get('from')).toBe(from);
    expect(url.searchParams.get('to')).toBe(to);
    await route.fulfill({ json: {
      ...emptyReport, from, to, outflowMinor: 12345, netMinor: -12345,
      categories: [{ categoryId: other.id, type: 'expense', amountMinor: 12345 }],
    } });
  });
  api.handle('GET /transactions', (route, url) => route.fulfill({
    json: url.searchParams.get('from') === from && url.searchParams.get('to') === to ? [expense] : [],
  }));

  await openApp(page);
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  await button('More options').click();
  await button('Select period').click();
  await page.getByRole('menuitemradio', { name: 'Date range' }).click();
  const dialog = page.getByRole('dialog', { name: 'Date range' });
  await dialog.getByLabel('From').fill('2026-01-11');
  await dialog.getByLabel('To').fill('2026-01-10');
  await button('Save').click();
  await expect(dialog.getByRole('alert')).toBeVisible();
  await dialog.getByLabel('To').fill('2026-01-15');
  await button('Save').click();
  await expect(page.getByRole('tabpanel').getByRole('link', { name: /Lunch/ })).toBeVisible();
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(page.getByRole('tab', { selected: true })).toHaveText(/11\/01\/2026.*15\/01\/2026/);
  await expect(page.locator('.ring')).toHaveText('12,345');
});

test('shows projected balance and keeps period debt separate from all-time debt', async ({ page, api }) => {
  const { expected, baseCurrency, asOf } = activity;
  const { report, debts } = expected;
  const balance = expected.balancesMinor.VND;
  const lend = { ...other, id: 'debt.lend', systemKey: 'debt.lend', type: 'debt' };
  api.respond('GET /categories', [other, lend]);
  api.respond('GET /wallets', [{ ...cash, balanceMinor: balance, projectedBalanceMinor: expected.projectedBalancesMinor.VND }]);
  api.respond('GET /reports', {
    ...report, currency: baseCurrency, categories: [{ categoryId: other.id, type: 'expense', amountMinor: report.categories['expense.other'] }],
  });
  api.respond('GET /reports/debts', {
    currency: baseCurrency, totals: debts.totals, omittedCurrencies: debts.omittedCurrencies,
    people: debts.people.map(({ participant, balanceMinor }) => ({
      participantId: participant, participantName: participant, balanceMinor, avatar: null,
      lastLocalDate: asOf, lastCategoryId: lend.id,
    })),
  });
  await openApp(page);
  await expect(page.locator('.balance')).toHaveText('61,000 ₫');
  await page.getByRole('tab', { name: /future/i }).click();
  await expect(page.getByText('Projected balance')).toBeVisible();
  await expect(page.locator('.balance')).toHaveText('61,600 ₫');
  await page.getByRole('tab', { name: /this month/i }).click();
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(page.locator('app-summary')).toContainText('Excluded currencies USD');
  const debt = page.getByRole('link', { name: /They owe you/ });
  await expect(debt).toContainText('They owe you 8,000 · You owe 6,500');
  await debt.click();
  await expect(page.getByRole('link', { name: /Minh/ })).toContainText('10,000 ₫ owes you');
  await expect(page.getByRole('link', { name: /Someone/ })).toContainText('6,000 ₫ you owe');
});

test('settings roll back a failed save and retry the requested currency', async ({ page, api }) => {
  let fail = true;
  api.handle('PUT /reports/settings', async route => {
    const settings = { baseCurrency: 'USD', weekStartsOn: 1 };
    expect(route.request().postDataJSON()).toEqual(settings);
    if (fail) {
      fail = false;
      await route.fulfill({ status: 503 });
      return;
    }
    api.respond('GET /reports/settings', settings);
    await route.fulfill({ json: settings });
  });
  await openApp(page, '/settings');
  const currency = page.getByLabel('Base currency');
  await currency.selectOption('USD');
  await expect(page.getByRole('alert')).toBeVisible();
  await expect(currency).toHaveValue('VND');
  await page.getByRole('button', { name: 'Try again' }).click();
  await expect(currency).toBeEnabled();
  await expect(currency).toHaveValue('USD');
  await page.reload();
  await expect(currency).toHaveValue('USD');
});
