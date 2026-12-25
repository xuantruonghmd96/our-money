import { type Locator, type Page } from '@playwright/test';
import { emptyReport, expect, openApp, test } from './mock-api';
import { expectBottomNavInViewport } from './bottom-nav';

test.use({ hasTouch: true });

test.beforeEach(async ({ page }) => {
  await openApp(page);
  await expect(page.getByText('No transactions this month')).toBeVisible();
});

test('compact bottom navigation stays flush with the viewport and clears the safe area', async ({ page }) => {
  const nav = page.getByRole('navigation');
  const add = nav.getByRole('link', { name: 'Add transaction' });
  const viewportHeight = 360;
  for (const width of [320, 390]) {
    await page.setViewportSize({ width, height: viewportHeight });
    await expect(nav).toHaveCSS('height', '56px');
    await expect(add).toHaveCSS('height', '56px');
    await expectBottomNavInViewport(nav);
    const bounds = (await nav.boundingBox())!;
    expect(bounds.y + bounds.height).toBe(viewportHeight);
    expect((await add.boundingBox())!.y).toBeLessThan(bounds.y);
  }

  await nav.getByRole('link', { name: 'Account' }).tap();
  const lastRow = page.getByRole('button', { name: 'Sign out' });
  await expect(lastRow).toBeAttached();
  await page.addStyleTag({ content: '.bottom-nav { --nav-bottom-inset: 24px; }' });
  await expect(nav).toHaveCSS('height', '80px');
  const bounds = (await nav.boundingBox())!;
  expect(bounds.y + bounds.height).toBe(viewportHeight);
  for (const control of await nav.locator(':scope > *').all()) {
    const { y, height } = (await control.boundingBox())!;
    expect(height).toBeGreaterThanOrEqual(48);
    expect(y + height).toBeLessThanOrEqual(viewportHeight - 24);
  }

  await page.evaluate(() => window.scrollTo(0, document.documentElement.scrollHeight));
  await expect.poll(() => page.evaluate(() => window.scrollY)).toBeGreaterThan(0);
  await expect.poll(() => nav.boundingBox()).toEqual(bounds);
  await expect(lastRow).toBeInViewport({ ratio: 1 });
  await expect.poll(async () => {
    const row = (await lastRow.boundingBox())!;
    return row.y + row.height;
  }).toBeLessThanOrEqual((await add.boundingBox())!.y);
  await add.tap();
  await expect(page).toHaveURL(/\/transactions\/new$/);
  await expect(nav).toHaveCount(0);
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
    await expectBottomNavInViewport(nav);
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

test('the pinned strip leaves the loading message visible after scrolling the report', async ({ page, api }) => {
  await page.getByRole('link', { name: /View report/ }).tap();
  await expect(page.locator('.ring')).toBeVisible();
  await page.setViewportSize({ width: 390, height: 460 });
  await page.evaluate(() => window.scrollTo(0, document.documentElement.scrollHeight));
  await expect.poll(() => page.evaluate(() => window.scrollY)).toBeGreaterThan(0);
  const pending = Promise.withResolvers<void>();
  api.handle('GET /reports', async (route, url) => {
    if (url.searchParams.get('anchor') === '2025-12-01') await pending.promise;
    await route.fulfill({ json: emptyReport });
  });
  try {
    await page.getByRole('tab', { name: /last month/i }).tap();
    const status = page.getByRole('tabpanel').getByRole('status');
    await expect(status).toBeVisible();
    const strip = page.getByRole('tablist');
    const bottom = await strip.evaluate(el => el.getBoundingClientRect().bottom);
    expect(await status.evaluate(el => el.getBoundingClientRect().top)).toBeGreaterThanOrEqual(bottom);
    await expect(status).toBeInViewport({ ratio: 1 });
  } finally {
    pending.resolve();
  }
  await expect(page.getByRole('tabpanel')).toHaveAttribute('aria-busy', 'false');
});

test('swipe below the last card, including while a period is loading', async ({ page, api }) => {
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
  api.handle('GET /reports', async (route, url) => {
    if (url.searchParams.get('anchor') === '2025-12-01') await pending.promise;
    await route.fulfill({ json: emptyReport });
  });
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

test('browsing with the keyboard leaves the period alone until selection', async ({ page }) => {
  const tabs = page.getByRole('tablist', { name: 'Period' });
  const current = tabs.getByRole('tab', { name: /this month/i });
  const previous = tabs.getByRole('tab', { name: /last month/i });
  const reads: string[] = [];
  page.on('request', request => {
    if (new URL(request.url()).pathname === '/api/v1/reports') reads.push(request.url());
  });

  await current.focus();
  await page.keyboard.press('ArrowLeft');
  await expect(previous).toBeFocused();
  await expect(current).toHaveAttribute('aria-selected', 'true');
  expect(reads).toEqual([]);

  await page.keyboard.press('Enter');
  await expect(page.getByText('No transactions for the selected month')).toBeVisible();
  expect(reads.map(url => new URL(url).searchParams.get('anchor'))).toEqual(['2025-12-01']);
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(page.getByRole('tab', { selected: true })).toHaveText(/last month/i);
});
