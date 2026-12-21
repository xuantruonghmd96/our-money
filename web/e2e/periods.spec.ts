import { expect, test } from '@playwright/test';
import { randomUUID } from 'node:crypto';

test.use({ hasTouch: true });

test('browse months without fetching, then select the same period on either screen', async ({ page }, info) => {
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const tabs = page.getByRole('tablist', { name: 'Period' });
  const tab = (name: RegExp) => tabs.getByRole('tab', { name });
  const selected = tabs.getByRole('tab', { selected: true });
  const current = tab(/this month/i);
  const last = tab(/last month/i);
  const dialog = page.getByRole('dialog');
  const rows = page.locator('main a.row');
  const errors: string[] = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.clock.setFixedTime(new Date('2026-01-15T12:00:00Z'));
  await page.goto('/signup');
  await page.getByLabel('Email address').fill(randomUUID() + '@example.com');
  await page.getByLabel('Password', { exact: true }).fill('a long test passphrase');
  await button('Create account').click();
  await page.getByRole('main').getByRole('button', { name: 'Add wallet' }).click();
  await dialog.getByLabel('Wallet name').fill('Cash');
  await dialog.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByText('No transactions this month')).toBeVisible();

  async function addExpense(date: string, amount: string, note: string) {
    await page.getByRole('navigation').getByRole('link', { name: 'Add transaction' }).click();
    await page.getByLabel('Amount').fill(amount);
    await button('Category').click();
    await button('Other').click();
    await page.getByLabel('Date', { exact: true }).fill(date);
    await page.getByLabel('Note').fill(note);
    await button('Save').click();
    await expect(rows).toHaveCount(1);
    await expect(rows).toContainText(note);
  }

  await addExpense('2026-01-01', '11000', 'January groceries');
  await expect(last).toBeInViewport({ ratio: 0.98 });
  await expect(tab(/future/i)).toBeInViewport({ ratio: 0.98 });
  const reads: string[] = [];
  page.on('request', request => {
    const url = new URL(request.url());
    if (request.method() === 'GET' && url.pathname.startsWith('/api/')) {
      reads.push(url.pathname + ':' + url.searchParams.get('month'));
    }
  });
  await current.focus();
  await page.keyboard.press('ArrowLeft');
  await expect(last).toBeFocused();
  await expect(selected).toHaveText(/this month/i);
  expect(reads).toEqual([]);
  await page.keyboard.press('Enter');
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  expect(reads.sort()).toEqual(['/api/v1/reports/monthly:2025-12', '/api/v1/transactions:2025-12']);
  await addExpense('2025-12-31', '32000', 'December groceries');
  await expect(page.locator('.balance')).toHaveText('−43,000 ₫');
  await expect(page.locator('app-summary')).toContainText('32,000');
  await page.reload();
  await expect(selected).toHaveText(/last month/i);
  await expect(rows).toContainText('December groceries');
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(selected).toHaveText(/last month/i);
  await expect(page.locator('.ring')).toHaveText('32,000');
  await current.tap();
  await expect(page.locator('.ring')).toHaveText('11,000');

  reads.length = 0;
  const width = await tabs.evaluate(strip => strip.clientWidth);
  await tabs.hover();
  await page.mouse.wheel(0, -4 * width);
  const earlier = tab(/01\/2025/);
  await expect(earlier).toBeInViewport({ ratio: 0.98 });
  await page.mouse.wheel(-4 * width, 0);
  await expect(tab(/01\/2024/)).toBeInViewport({ ratio: 0.98 });
  await page.mouse.wheel(4 * width, 0);
  await expect(earlier).toBeInViewport({ ratio: 0.98 });
  await expect(selected).toHaveText(/this month/i);
  expect(reads).toEqual([]);
  await earlier.tap();
  await expect(page.getByText('No expenses in this report')).toBeVisible();
  expect(reads.sort()).toEqual(['/api/v1/reports/monthly:2025-01', '/api/v1/transactions:2025-01']);
  await page.screenshot({ path: info.outputPath('past-report.png') });
  await page.getByRole('link', { name: 'Back' }).click();
  await expect(selected).toHaveText('01/2025');
  await expect(page.locator('.balance')).toHaveText('−43,000 ₫');
  await expect(rows).toHaveCount(0);
  await page.setViewportSize({ width: 320, height: 640 });
  await expect(earlier).toBeInViewport({ ratio: 0.98 });
  await page.screenshot({ path: info.outputPath('past-transactions.png') });
  await button('Jump to this month').click();
  await expect(rows).toContainText('January groceries');
  await expect(current).toBeInViewport({ ratio: 0.98 });
  await expect(current).toBeFocused();
  await tab(/future/i).click();
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  await expect(selected).toHaveAttribute('id', 'month-2026-02');
  expect(errors).toEqual([]);
});
