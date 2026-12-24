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
      ...emptyReport, from, to, outflowMinor: 12345, netMinor: -12345, netIncomeMinor: -12345, endingBalanceMinor: -12345,
      categories: [{ categoryId: other.id, type: 'expense', amountMinor: 12345 }],
    } });
  });
  api.handle('GET /transactions', (route, url) => route.fulfill({
    json: url.searchParams.get('from') === from && url.searchParams.get('to') === to ? [expense] : [],
  }));

  await openApp(page);
  const button = (name: string) => page.getByRole('button', { name, exact: true });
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
  await expect(page.locator('.ring-total')).toHaveText('12,345');
});

test('shows projected balance and keeps period debt separate from all-time debt', async ({ page, api }) => {
  const { expected, baseCurrency, asOf, transactions } = activity;
  const { report, debts } = expected;
  const balance = expected.balancesMinor.VND;
  const lend = { ...other, id: 'debt.lend', systemKey: 'debt.lend', type: 'debt' };
  const catalog = [...new Set([...transactions.map(entry => entry.category), 'expense.sent_money'])]
    .map(key => ({ ...other, id: key, systemKey: key, type: key.split('.')[0] }));
  api.respond('GET /categories', catalog);
  const entries = [...transactions, {
    currency: 'VND', category: 'expense.sent_money', amountMinor: 25000, localDate: '2026-01-14', includeInReports: false,
  }, {
    currency: 'VND', category: 'expense.other', amountMinor: 700, localDate: '2026-01-14', includeInReports: true,
  }].map((entry, index) => ({
    ...expense, ...entry, id: String(index), categoryId: entry.category, type: entry.category.split('.')[0],
    direction: /^(income\.|debt\.(collect|borrow))/.test(entry.category) ? 'inflow' : 'outflow',
    participantId: 'participant' in entry ? entry.participant : null, participantName: 'participant' in entry ? entry.participant : null,
  })).sort((a, b) => b.localDate.localeCompare(a.localDate));
  api.handle('GET /transactions', (route, url) => {
    const from = url.searchParams.get('from')?.slice(0, 10);
    const to = url.searchParams.get('to')?.slice(0, 10);
    return route.fulfill({ json: entries.filter(entry => (!from || entry.localDate >= from) && (!to || entry.localDate < to)) });
  });
  api.respond('GET /wallets', [{ ...cash, balanceMinor: balance, projectedBalanceMinor: expected.projectedBalancesMinor.VND }]);
  api.respond('GET /reports', {
    ...report, currency: baseCurrency, categories: Object.entries(report.categories).map(([categoryId, amountMinor]) => ({
      categoryId, amountMinor, type: categoryId.split('.')[0],
    })),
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
  await expect(page.locator('app-summary .in')).toHaveText('110,500');
  await expect(page.locator('app-summary .out')).toHaveText('47,500');
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(page.locator('.report-notice')).toContainText('Excluded currencies USD');
  await expect(page.locator('.report-balances dd')).toHaveText(['−2,000', '+61,000', '+63,000']);
  const debt = page.locator('.report-activity').first();
  await expect(debt.locator('summary').first()).toContainText('−2,000');
  await debt.locator('summary').first().click();
  await debt.locator('summary').filter({ hasText: 'Someone' }).click();
  await expect(debt.getByText('−500', { exact: true })).toBeVisible();
  const excluded = page.locator('.report-activity').last();
  await expect(excluded.locator('summary').first()).toContainText('−30,000');
  await excluded.locator('summary').first().click();
  await expect(excluded.getByText('Someone')).toHaveCount(0);
  await expect(page).toHaveURL(/\/report$/);
  await page.goto('/debt');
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

test('Month chart uses the saved first weekday for its weekly totals', async ({ page, api }) => {
  api.respond('GET /transactions', [
    { ...expense, id: 'jan11', localDate: '2026-01-11', amountMinor: 3000 },
    { ...expense, id: 'jan05', localDate: '2026-01-05', amountMinor: 1000 },
    { ...expense, id: 'jan04', localDate: '2026-01-04', amountMinor: 4000 },
    { ...expense, id: 'jan01', localDate: '2026-01-01', amountMinor: 2000 },
  ]);
  api.respond('GET /reports', {
    ...emptyReport, outflowMinor: 10000, netMinor: -10000, netIncomeMinor: -10000, endingBalanceMinor: -10000,
    categories: [{ categoryId: other.id, type: 'expense', amountMinor: 10000 }],
  });
  api.handle('PUT /reports/settings', async route => {
    const settings = { baseCurrency: 'VND', weekStartsOn: 0 };
    expect(route.request().postDataJSON()).toEqual(settings);
    api.respond('GET /reports/settings', settings);
    await route.fulfill({ json: settings });
  });

  const showChart = () => page.locator('.breakdown').getByRole('button', { name: /Other/ }).click();
  const trend = page.locator('.report-trend');
  const selection = trend.getByRole('slider');

  await openApp(page, '/report');
  await expect(page.getByRole('tab', { selected: true })).toHaveText(/this month/i);
  await showChart();
  await expect(trend.locator('.trend-label')).toHaveText(['Jan 1', 'Jan 5', 'Jan 12']);
  await expect(selection).toHaveAttribute('aria-valuetext', /Jan 1\s*–\s*4, 6,000/);
  await selection.press('End');
  await expect(selection).toHaveAttribute('aria-valuetext', /Jan 12\s*–\s*15, 0/);

  await page.goto('/settings');
  const weekStart = page.getByLabel('Week starts on');
  await expect(weekStart).toHaveValue('1');
  await weekStart.selectOption('0');
  await expect(weekStart).toBeEnabled();
  await page.goto('/report');
  await showChart();
  await expect(trend.locator('.trend-label')).toHaveText(['Jan 1', 'Jan 4', 'Jan 11']);
  await expect(selection).toHaveAttribute('aria-valuetext', /Jan 4\s*–\s*10, 5,000/);
  await selection.press('Home');
  await expect(selection).toHaveAttribute('aria-valuetext', /Jan 1\s*–\s*3, 2,000/);
});

test('opens child categories and shows twelve months, including empty months, for a current year', async ({ page, api }) => {
  const food = { ...other, id: 'food', systemKey: null, name: 'Food & drink' };
  const groceries = { ...food, id: 'groceries', parentId: food.id, name: 'Groceries' };
  const lend = { ...other, id: 'debt.lend', systemKey: 'debt.lend', type: 'debt' };
  api.respond('GET /categories', [food, groceries, lend]);
  api.respond('GET /transactions', [
    { ...expense, categoryId: groceries.id, amountMinor: 12000 },
    { ...expense, id: 'direct', categoryId: food.id, amountMinor: 4000 },
    { ...expense, id: 'debt', categoryId: lend.id, type: 'debt', amountMinor: 1000, includeInReports: false },
  ]);
  api.respond('GET /reports', {
    ...emptyReport, outflowMinor: 16000, netMinor: -16000, netIncomeMinor: -17000, endingBalanceMinor: -17000,
    categories: [{ categoryId: groceries.id, type: 'expense', amountMinor: 12000 },
      { categoryId: food.id, type: 'expense', amountMinor: 4000 }],
  });
  await openApp(page, '/report');
  await expect(page.getByRole('button', { name: 'Search', exact: true })).toHaveCount(0);
  await page.getByRole('button', { name: 'Select period' }).click();
  await page.getByRole('menuitemradio', { name: 'Year' }).click();
  await expect(page.getByRole('tab', { selected: true })).toHaveText(/this year/i);
  await expect(page.locator('.report-activity')).toHaveCount(1);
  const parent = page.getByRole('button', { name: 'Food & drink, 100%' });
  await parent.click();
  await expect(page.locator('.breakdown')).toContainText('Direct transactions');
  await page.locator('.breakdown').getByRole('button', { name: /Groceries/ }).click();
  const trend = page.locator('.report-trend');
  await expect(trend.locator('.trend-bar')).toHaveCount(12);
  await expect(trend.locator('figcaption')).toContainText('Monthly average1,000');
  await expect(trend.locator('output')).toHaveText('January12,000');
  await trend.getByRole('slider').press('End');
  await expect(trend.locator('output')).toHaveText('December0');
  await page.setViewportSize({ width: 320, height: 844 });
  for (const theme of ['light', 'dark', 'image']) {
    await page.evaluate(value => { document.documentElement.dataset['theme'] = value; }, theme);
    const bounds = await trend.locator('.trend-cell').evaluateAll(cells => cells.map(cell => {
      const { left, right, top } = cell.getBoundingClientRect();
      return { left, right, top };
    }));
    expect(bounds.every(cell => cell.left >= 0 && cell.right <= 320 && cell.top === bounds[0].top)).toBe(true);
  }
  await page.getByRole('button', { name: 'Back to Food & drink' }).click();
  await page.getByRole('button', { name: 'Back to Expense' }).click();
  await expect(parent).toBeFocused();
  await page.getByRole('button', { name: 'Select period' }).click();
  await page.getByRole('menuitemradio', { name: 'Quarter' }).click();
  await expect(page.getByRole('tab', { selected: true })).toHaveText(/this quarter/i);
  await parent.click();
  await page.locator('.breakdown').getByRole('button', { name: /Groceries/ }).click();
  await expect(trend.locator('.trend-bar')).toHaveCount(3);
  await expect(trend.locator('.trend-tick').first()).toHaveText('0');
  await expect(trend.locator('output')).toHaveText('January12,000');
});
