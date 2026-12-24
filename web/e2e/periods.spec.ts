import { verifyAndSignIn } from './auth';
import { expect, test, type Locator, type Page } from '@playwright/test';
import { randomUUID } from 'node:crypto';

test.use({ hasTouch: true, timezoneId: 'Asia/Ho_Chi_Minh' });

test.beforeEach(async ({ page }) => {
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  // One minute before local midnight on January 15.
  await page.clock.setFixedTime(new Date('2026-01-15T16:59:00Z'));
  await page.goto('/signup');
  const email = randomUUID() + '@example.com';
  await page.getByLabel('Email address').fill(email);
  await button('Send verification link').click();
  await verifyAndSignIn(page, email);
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
    // At 200% text size Chromium rounds the sticky bar's intersection to whole pixels.
    // Check its actual edges and require every control to be fully visible.
    await expect.poll(() => nav.evaluate(bar => {
      const { top, bottom, left, right } = bar.getBoundingClientRect();
      return Math.max(-top, bottom - innerHeight, -left, right - innerWidth);
    })).toBeLessThan(1);
    for (const control of await nav.locator(':scope > *').all())
      await expect(control).toBeInViewport({ ratio: 1 });
    for (const controls of [nav, tabs, page.getByRole('button', { name: 'Choose wallet' })]) {
      const clipped = await controls.evaluate(bar => Array.from(bar.children)
        .filter(item => item.scrollWidth > item.clientWidth || item.scrollHeight > item.clientHeight)
        .map(item => item.textContent?.trim()));
      expect.soft(clipped).toEqual([]);
    }
    expect.soft(await nav.evaluate(bar => bar.scrollWidth <= bar.clientWidth)).toBe(true);
  }

  await page.getByRole('link', { name: /View report/ }).tap();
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
  const rows = page.getByRole('tabpanel').locator('a.row');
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
      if (url.searchParams.has('period')) {
        reads.push([url.pathname, url.searchParams.get('period'), url.searchParams.get('anchor')].join(':'));
        return;
      }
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
  expect(reads.sort()).toEqual(['/api/v1/reports:month:2025-12-01', '/api/v1/transactions:2025-12-01:2026-01-01']);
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
  expect(reads.sort()).toEqual(['/api/v1/reports:month:2025-01-01', '/api/v1/transactions:2025-01-01:2025-02-01']);
  await page.screenshot({ animations: 'disabled', path: info.outputPath('past-report.png') });
  await page.getByRole('link', { name: 'Back' }).click();
  await expect(selected).toHaveText('01/2025');
  await expect(page.locator('.balance')).toHaveText('−43,000 ₫');
  await expect(rows).toHaveCount(0);
  await page.setViewportSize({ width: 320, height: 640 });
  await expect(earlier).toBeInViewport({ ratio: 0.98 });
  await page.screenshot({ animations: 'disabled', path: info.outputPath('past-transactions.png') });
  await button('Jump to this month').click();
  await expect(rows).toContainText('January groceries');
  await expect(page.getByRole('tabpanel')).toHaveAttribute('data-motion', 'fade');
  await expect(current).toBeInViewport({ ratio: 0.98 });
  await expect(current).toBeFocused();
  reads.length = 0;
  await tab(/future/i).click();
  await expect(page.getByText('No future transactions')).toBeVisible();
  await expect(selected).toHaveText(/future/i);
  expect(reads.sort()).toEqual(['/api/v1/reports:2026-01-16:', '/api/v1/transactions:2026-01-16:']);
  expect(errors).toEqual([]);
});

async function touchSwipes(page: Page) {
  // Send real touch sequences so Chrome also handles scrolling, link activation and cancellation.
  const session = await page.context().newCDPSession(page);
  return async (area: Locator, dx: number, dy = 0, startY?: number) => {
    const box = (await area.boundingBox())!;
    const x = box.x + (box.width - dx) / 2;
    const y = startY ?? box.y + box.height / 2;
    await session.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
    for (let i = 1; i <= 6; i++) {
      await session.send('Input.dispatchTouchEvent', {
        type: 'touchMove', touchPoints: [{ x: x + dx * i / 6, y: y + dy * i / 6 }],
      });
    }
    await session.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  };
}

async function waitForPeriodPanel(page: Page) {
  await expect(page.getByRole('tabpanel')).toHaveAttribute('aria-busy', 'false');
  // Chromium paints a snapshot over the live panel during a scoped view transition.
  await expect(page.locator('#period-panel:is(:active-view-transition)')).toHaveCount(0);
}

async function openReportAfterSwipe(page: Page) {
  await waitForPeriodPanel(page);
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(page).toHaveURL(/\/report$/);
}

test('the pinned strip leaves the loading message visible after scrolling the report', async ({ page }, info) => {
  await page.getByRole('link', { name: /View report/ }).tap();
  await expect(page.locator('.ring')).toBeVisible();
  await page.setViewportSize({ width: 390, height: 460 });
  await page.evaluate(() => window.scrollTo(0, document.documentElement.scrollHeight));
  await expect.poll(() => page.evaluate(() => window.scrollY)).toBeGreaterThan(0);
  const pending = Promise.withResolvers<void>();
  await page.route('**/api/v1/reports?*', async route => {
    await pending.promise;
    await route.continue();
  }, { times: 1 });
  try {
    await page.getByRole('tab', { name: /last month/i }).tap();
    const status = page.getByRole('tabpanel').getByRole('status');
    await expect(status).toBeVisible();
    const strip = page.getByRole('tablist');
    const bottom = await strip.evaluate(el => el.getBoundingClientRect().bottom);
    expect(await status.evaluate(el => el.getBoundingClientRect().top)).toBeGreaterThanOrEqual(bottom);
    await expect(status).toBeInViewport({ ratio: 1 });
    await page.screenshot({ animations: 'disabled', path: info.outputPath('loading.png') });
  } finally {
    pending.resolve();
  }
  await expect(page.getByRole('tabpanel')).toHaveAttribute('aria-busy', 'false');
});

test('swipe below the last card, including while a period is loading', async ({ page }) => {
  const swipe = await touchSwipes(page);
  const panel = page.getByRole('tabpanel');
  const nav = page.getByRole('navigation');
  const selected = page.getByRole('tab', { selected: true });
  const content = panel.locator('.period-content');
  async function swipeBlank(dx: number) {
    const y = (await nav.isVisible() ? (await nav.boundingBox())!.y : page.viewportSize()!.height) - 48;
    expect(y).toBeGreaterThan(await content.evaluate(el => el.getBoundingClientRect().bottom));
    await swipe(panel, dx, 0, y);
  }

  await page.setViewportSize({ width: 320, height: 900 });
  const pending = Promise.withResolvers<void>();
  await page.route('**/api/v1/reports?*', async route => {
    await pending.promise;
    await route.continue();
  }, { times: 1 });
  try {
    await swipeBlank(150);
    await expect(selected).toHaveText(/last month/i);
    await expect(panel.getByRole('status')).toBeVisible();
    await expect(content).toBeHidden();
    await swipeBlank(150);
    await expect(selected).toHaveText('11/2025');
    await expect(panel).toHaveAttribute('aria-busy', 'false');
  } finally {
    pending.resolve();
  }
  await expect(content).toHaveCSS('opacity', '1');
  await expect(panel).toHaveAttribute('data-motion', 'previous');
  await openReportAfterSwipe(page);
  await expect(page.locator('.ring')).toBeVisible();
  await expect(page.locator('app-report')).toHaveCSS('animation-name', 'tab-enter');
  await swipeBlank(-150);
  await expect(selected).toHaveText(/last month/i);
  await expect(panel).toHaveAttribute('data-motion', 'next');
  await expect(content).toHaveCSS('opacity', '1');
  await expect(nav).toHaveCount(0);
});

test('list and strip track the finger before release and snap back on a short drag', async ({ page }) => {
  const session = await page.context().newCDPSession(page);
  const content = page.locator('.period-content');
  const strip = page.getByRole('tablist');
  const indicator = page.locator('app-period-tabs .indicator');
  const selected = page.getByRole('tab', { selected: true });
  const point = (x: number) => [{ x, y: 410 }];

  for (const screen of ['Transactions', 'Report']) {
    if (screen === 'Report') {
      await page.getByRole('link', { name: /View report/ }).tap();
      await expect(page.locator('app-report .ring')).toBeVisible();
    }
    await expect(selected).toHaveText(/this month/i);
    const initial = await strip.evaluate(el => el.scrollLeft);
    const width = (await selected.boundingBox())!.width;
    const middle = (await selected.boundingBox())!.x + width / 2;
    const panelWidth = (await content.boundingBox())!.width;
    await session.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: point(160) });
    for (const dx of [100, 150, -80, 30]) {
      await session.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: point(160 + dx) });
      await expect.poll(async () => Math.round((await content.boundingBox())!.x)).toBe(dx);
      const scroll = await strip.evaluate(el => el.scrollLeft);
      expect(Math.abs(initial - scroll - width * dx / panelWidth)).toBeLessThan(2);
      const marker = (await indicator.boundingBox())!;
      expect(Math.abs(marker.x + marker.width / 2 - middle)).toBeLessThan(1);
      expect(await selected.evaluate(el => getComputedStyle(el, '::after').content)).toBe('none');
      await expect(content).toHaveCSS('opacity', '1');
      await expect(selected).toHaveText(/this month/i);
    }
    await session.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    await expect.poll(async () => (await content.boundingBox())!.x).toBe(0);
    await expect.poll(() => strip.evaluate(el => el.scrollLeft)).toBe(initial);
    await expect(indicator).toBeVisible();
    await expect(selected).toHaveText(/this month/i);
    await strip.hover();
    await page.mouse.wheel(0, -width);
    await expect(indicator).toBeHidden();
    await expect.poll(() => strip.evaluate(el => el.scrollLeft)).toBeLessThan(initial - width / 2);
    expect(await selected.evaluate(el => getComputedStyle(el, '::after').content)).not.toBe('none');
    await expect(selected).toHaveText(/this month/i);
  }
});

test('reduced motion keeps period navigation, report controls and sheets usable', async ({ page }) => {
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.getByRole('button', { name: 'More options' }).tap();
  await page.getByRole('button', { name: 'Edit balance' }).tap();
  const dialog = page.getByRole('dialog');
  await expect(dialog).toHaveCSS('transition-duration', '0s');
  await page.keyboard.press('Escape');
  await expect(dialog).toBeHidden();
  await page.getByRole('link', { name: /View report/ }).tap();
  await expect(page.locator('app-report')).toHaveCSS('animation-name', 'none');
  await page.getByRole('tab', { name: /last month/i }).tap();
  await expect(page.getByRole('tabpanel')).toHaveAttribute('aria-busy', 'false');
  await expect(page.locator('.period-content')).toHaveCSS('animation-name', 'none');
  await page.getByRole('button', { name: 'Income' }).tap();
  await expect(page.getByText('No income in this report')).toBeVisible();
  await expect(page.locator('.ring')).toHaveCSS('view-transition-name', 'none');
});

test('swiping the content changes one period on Transactions and Report', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', error => errors.push(error.message));
  const swipe = await touchSwipes(page);
  const selected = page.getByRole('tab', { selected: true });
  const summary = page.getByRole('link', { name: /View report/ });
  const row = page.getByRole('tabpanel').locator('a.row');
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
  await openReportAfterSwipe(page);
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
  await expect(selected).toHaveText(/last month/i);
  await swipe(panel, 180);
  await expect(selected).toHaveText('11/2025');
  await waitForPeriodPanel(page);
  await expect(ring).toHaveText('0');
  await page.getByRole('link', { name: 'Back', exact: true }).click();
  await expect(page).toHaveURL(/\/transactions$/);
  await expect(selected).toHaveText('11/2025');
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  await swipe(panel, -180);
  await expect(selected).toHaveText(/last month/i);
  expect(errors).toEqual([]);
});

test('future includes tomorrow and distant entries while ordinary balances stop today', async ({ page }, info) => {
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const tab = (name: RegExp) => page.getByRole('tab', { name });
  const rows = page.getByRole('tabpanel').locator('a.row');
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
  await expect(rows.locator('.sub')).toHaveText('Not in reports · Distant');
  await expect(balance).toHaveText('−40,000 ₫');
  await enter('Tomorrow', '20000');
  await expect(rows).toHaveCount(2);
  await page.reload();
  await expect(page.getByText('Projected balance')).toBeVisible();
  await expect(balance).toHaveText('−60,000 ₫');
  await expect(rows).toHaveCount(2);
  await expect(page.locator('app-summary .net b')).toContainText('−20,000');
  await page.screenshot({ animations: 'disabled', path: info.outputPath('future.png') });
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(page.locator('.ring')).toHaveText('20,000');
  await expect(page.locator('app-summary .net b')).toContainText('−20,000');
  await tab(/this month/i).click();
  await expect(page.locator('.ring')).toHaveText('10,000');
  await page.getByRole('link', { name: 'Back' }).click();
  await expect(rows).toHaveCount(1);
  await expect(rows.locator('.sub')).toHaveText('Today');
  await expect(balance).toHaveText('−10,000 ₫');
  await tab(/last month/i).click();
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  await expect(balance).toHaveText('−10,000 ₫');
  await tab(/future/i).click();
  await page.getByRole('link', { name: 'Account' }).click();
  await page.getByRole('link', { name: 'Wallets' }).click();
  await expect(balance).toHaveText('−10,000 ₫');
  await page.getByRole('link', { name: 'Back' }).click();
  await transactions.click();
  await page.getByText('Not in reports · Distant', { exact: true }).click();
  await page.getByLabel('Amount').fill('40000');
  await button('Save').click();
  await expect(balance).toHaveText('−70,000 ₫');
  await page.getByText('Not in reports · Distant', { exact: true }).click();
  await button('Delete transaction').click();
  await button('Delete').click();
  await expect(balance).toHaveText('−30,000 ₫');
  await expect(rows).toHaveCount(1);
  await expect(rows.locator('.sub')).toHaveText('Tomorrow');

  // Simulate a background tab returning after midnight, while UTC is still January 15.
  await page.clock.setFixedTime(new Date('2026-01-15T17:01:00Z'));
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await expect(page.getByText('No future transactions')).toBeVisible();
  await tab(/this month/i).click();
  await expect(rows).toHaveCount(2);
  await expect(balance).toHaveText('−30,000 ₫');
  await expect(page.locator('app-summary')).toContainText('30,000');
});
