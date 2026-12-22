import { verifyAndSignIn } from './auth';
import { expect, test, type Locator } from '@playwright/test';
import { randomUUID } from 'node:crypto';

test.use({ hasTouch: true, timezoneId: 'Asia/Ho_Chi_Minh' });

test.beforeEach(async ({ page }) => {
  const dialog = page.getByRole('dialog');
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  // One minute before local midnight on January 15.
  await page.clock.setFixedTime(new Date('2026-01-15T16:59:00Z'));
  await page.goto('/signup');
  const email = randomUUID() + '@example.com';
  await page.getByLabel('Email address').fill(email);
  await button('Send verification link').click();
  await verifyAndSignIn(page, email);
  await page.getByRole('main').getByRole('button', { name: 'Add wallet' }).click();
  await dialog.getByLabel('Wallet name').fill('Cash');
  await dialog.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByText('No transactions this month')).toBeVisible();
});

test('large text: periods and bottom navigation fit without clipping labels', async ({ page }) => {
  const nav = page.getByRole('navigation');
  const tabs = page.getByRole('tablist');
  const current = page.getByRole('tab', { name: /this month/i });
  await page.addStyleTag({ content: 'html { font-size: 200%; }' });
  await page.evaluate(() => document.fonts.ready);
  await expect(current).toHaveCSS('font-size', '26px');
  await expect(nav).toHaveCSS('font-size', '22px');

  for (const width of [390, 320]) {
    await page.setViewportSize({ width, height: 640 });
    await expect(current).toBeInViewport();
    await expect(nav).toBeInViewport({ ratio: 1 });
    for (const controls of [nav, tabs, page.getByRole('button', { name: 'Choose wallet' })]) {
      const clipped = await controls.evaluate(bar => Array.from(bar.children)
        .filter(item => item.scrollWidth > item.clientWidth || item.scrollHeight > item.clientHeight)
        .map(item => item.textContent?.trim()));
      expect.soft(clipped).toEqual([]);
    }
    expect.soft(await nav.evaluate(bar => bar.scrollWidth <= bar.clientWidth)).toBe(true);
  }

  await nav.getByRole('link', { name: 'Report' }).tap();
  await page.getByRole('tab', { name: '09/2025' }).tap();
  const jump = page.getByRole('button', { name: 'Jump to this month' });
  const next = page.getByRole('tab', { name: '10/2025' });
  await expect(next).toBeInViewport({ ratio: 0.98 });
  const bounds = (await next.boundingBox())!;
  expect(bounds.x + bounds.width).toBeLessThanOrEqual((await jump.boundingBox())!.x);
  await jump.tap();
  await expect(current).toHaveAttribute('aria-selected', 'true');
});

test('browse months without fetching, then select the same period on either screen', async ({ page }, info) => {
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const tabs = page.getByRole('tablist', { name: 'Period' });
  const tab = (name: RegExp) => tabs.getByRole('tab', { name });
  const selected = tabs.getByRole('tab', { selected: true });
  const current = tab(/this month/i);
  const last = tab(/last month/i);
  const rows = page.locator('main a.row');
  const errors: string[] = [];
  page.on('pageerror', error => errors.push(error.message));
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
      const from = url.searchParams.get('from')?.slice(0, 10);
      const to = url.searchParams.get('to')?.slice(0, 10);
      reads.push([url.pathname, from, to].join(':'));
    }
  });
  await current.focus();
  await page.keyboard.press('ArrowLeft');
  await expect(last).toBeFocused();
  await expect(selected).toHaveText(/this month/i);
  expect(reads).toEqual([]);
  await page.keyboard.press('Enter');
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  expect(reads.sort()).toEqual(['/api/v1/reports:2025-12-01:2026-01-01', '/api/v1/transactions:2025-12-01:2026-01-01']);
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
  expect(reads.sort()).toEqual(['/api/v1/reports:2025-01-01:2025-02-01', '/api/v1/transactions:2025-01-01:2025-02-01']);
  await page.screenshot({ path: info.outputPath('past-report.png') });
  await page.getByRole('navigation').getByRole('link', { name: 'Transactions', exact: true }).click();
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
  reads.length = 0;
  await tab(/future/i).click();
  await expect(page.getByText('No future transactions')).toBeVisible();
  await expect(selected).toHaveText(/future/i);
  expect(reads.sort()).toEqual(['/api/v1/reports:2026-01-16:', '/api/v1/transactions:2026-01-16:']);
  expect(errors).toEqual([]);
});

test('swiping the content changes one period on Transactions and Report', async ({ page }) => {
  // Send real touch sequences so Chrome also handles scrolling, link activation and cancellation.
  const session = await page.context().newCDPSession(page);
  async function swipe(area: Locator, dx: number, dy = 0) {
    const box = (await area.boundingBox())!;
    const x = box.x + (box.width - dx) / 2;
    const y = box.y + box.height / 2;
    await session.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
    for (let i = 1; i <= 6; i++) {
      await session.send('Input.dispatchTouchEvent', {
        type: 'touchMove', touchPoints: [{ x: x + dx * i / 6, y: y + dy * i / 6 }],
      });
    }
    await session.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  }

  const selected = page.getByRole('tab', { selected: true });
  const summary = page.getByRole('link', { name: /View report/ });
  const row = page.locator('main a.row');
  await page.getByRole('navigation').getByRole('link', { name: 'Add transaction' }).tap();
  await page.getByLabel('Amount').fill('12345');
  await page.getByRole('button', { name: 'Category', exact: true }).tap();
  await page.getByRole('button', { name: 'Other', exact: true }).tap();
  await page.getByRole('button', { name: 'Save' }).tap();
  await expect(row).toContainText('12,345');

  const reads: string[] = [];
  page.on('request', request => {
    const url = new URL(request.url());
    if (url.pathname.startsWith('/api/')) reads.push(url.pathname);
  });
  await page.setViewportSize({ width: 390, height: 420 });
  await swipe(summary, 60, -140);
  await expect.poll(() => page.evaluate(() => window.scrollY)).toBeGreaterThan(0);
  await page.setViewportSize({ width: 390, height: 844 });
  await swipe(page.getByRole('tabpanel'), 20);
  await swipe(page.getByRole('tablist'), 150);
  await expect(selected).toHaveText(/this month/i);
  expect(reads).toEqual([]);

  await swipe(row, 200);
  await expect(selected).toHaveText(/last month/i);
  await expect(selected).toBeInViewport({ ratio: 0.98 });
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  expect(reads.sort()).toEqual(['/api/v1/reports', '/api/v1/transactions']);
  await swipe(summary, -200);
  await expect(row).toContainText('12,345');
  await summary.tap();
  const ring = page.locator('.ring');
  await expect(ring).toHaveText('12,345');
  await swipe(ring, -140);
  await expect(selected).toHaveText(/future/i);
  await expect(ring).toHaveText('0');
  reads.length = 0;
  await swipe(ring, -140);
  await expect(selected).toHaveText(/future/i);
  expect(reads).toEqual([]);
  await swipe(ring, 140);
  await expect(selected).toHaveText(/this month/i);
  await expect(ring).toHaveText('12,345');

  // Keep swiping through empty months without waiting for the previous report to render.
  const panel = page.getByRole('tabpanel');
  await swipe(panel, 180);
  await swipe(panel, 180);
  await expect(selected).toHaveText('11/2025');
  await expect(ring).toHaveText('0');
  await page.getByRole('navigation').getByRole('link', { name: 'Transactions', exact: true }).tap();
  await expect(selected).toHaveText('11/2025');
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  await swipe(panel, -180);
  await expect(selected).toHaveText(/last month/i);
});

test('future includes tomorrow and distant entries while ordinary balances stop today', async ({ page }, info) => {
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const tab = (name: RegExp) => page.getByRole('tab', { name });
  const rows = page.locator('main a.row');
  const balance = page.locator('.balance');
  const transactions = page.getByRole('navigation').getByRole('link', { name: 'Transactions', exact: true });

  async function enter(note: string, amount: string, date?: string, exclude = false) {
    await page.getByRole('navigation').getByRole('link', { name: 'Add transaction' }).click();
    await page.getByLabel('Amount').fill(amount);
    await button('Category').click();
    await button('Other').click();
    const field = page.getByLabel('Date', { exact: true });
    if (date) await field.fill(date);
    else await expect(field).toHaveValue('2026-01-16');
    await page.getByLabel('Note').fill(note);
    if (exclude) await page.getByRole('checkbox').check();
    await button('Save').click();
    await expect(balance).toBeVisible();
  }

  await enter('Today', '10000', '2026-01-15');
  await expect(balance).toHaveText('−10,000 ₫');
  await enter('Distant', '30000', '2032-02-29', true);
  await expect(rows).toHaveCount(1);
  await expect(balance).toHaveText('−10,000 ₫');
  await tab(/future/i).click();
  await expect(rows).toContainText('Cash · Distant');
  await expect(balance).toHaveText('−40,000 ₫');
  await enter('Tomorrow', '20000');
  await expect(rows).toHaveCount(2);
  await page.reload();
  await expect(page.getByText('Projected balance')).toBeVisible();
  await expect(balance).toHaveText('−60,000 ₫');
  await expect(rows).toHaveCount(2);
  await expect(page.locator('app-summary')).toContainText('20,000');
  await page.screenshot({ path: info.outputPath('future.png') });
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(page.locator('.ring')).toHaveText('20,000');
  await tab(/this month/i).click();
  await expect(page.locator('.ring')).toHaveText('10,000');
  await transactions.click();
  await expect(rows).toHaveCount(1);
  await expect(rows).toContainText('Cash · Today');
  await expect(balance).toHaveText('−10,000 ₫');
  await tab(/last month/i).click();
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  await expect(balance).toHaveText('−10,000 ₫');
  await tab(/future/i).click();
  await page.getByRole('link', { name: 'Wallets' }).click();
  await expect(balance).toHaveText('−10,000 ₫');
  await transactions.click();
  await page.getByText('Cash · Distant').click();
  await page.getByLabel('Amount').fill('40000');
  await button('Save').click();
  await expect(balance).toHaveText('−70,000 ₫');
  await page.getByText('Cash · Distant').click();
  await button('Delete transaction').click();
  await button('Delete').click();
  await expect(balance).toHaveText('−30,000 ₫');
  await expect(rows).toHaveCount(1);
  await expect(rows).toContainText('Cash · Tomorrow');

  // Simulate a background tab returning after midnight, while UTC is still January 15.
  await page.clock.setFixedTime(new Date('2026-01-15T17:01:00Z'));
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await expect(page.getByText('No future transactions')).toBeVisible();
  await tab(/this month/i).click();
  await expect(rows).toHaveCount(2);
  await expect(balance).toHaveText('−30,000 ₫');
  await expect(page.locator('app-summary')).toContainText('30,000');
});
