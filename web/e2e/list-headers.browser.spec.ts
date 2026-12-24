import { cash, event, expect, openApp, other, test } from './mock-api';

test('Wallets group active and archived wallets by total inclusion', async ({ page, api }) => {
  const reserve = { ...cash, id: 'reserve', name: 'Reserve', balanceMinor: 30000, excludeFromTotal: true };
  const archived = { ...cash, id: 'old', name: 'Old Wallet', isArchived: true };
  const oldReserve = { ...reserve, id: 'old-reserve', name: 'Old Reserve', balanceMinor: 10000, isArchived: true };
  const includedReserve = { ...reserve, excludeFromTotal: false };
  api.respond('GET /wallets', [cash, reserve, archived, oldReserve]);
  api.handle('PUT /wallets/reserve', async route => {
    expect(route.request().postDataJSON()).toMatchObject({ name: reserve.name, excludeFromTotal: false });
    api.respond('GET /wallets', [cash, includedReserve, archived, oldReserve]);
    await route.fulfill({ json: includedReserve });
  });
  api.handle('PUT /wallets/old-reserve', async route => {
    expect(route.request().postDataJSON()).toMatchObject({
      name: oldReserve.name, excludeFromTotal: false, isArchived: true,
    });
    const updated = { ...oldReserve, excludeFromTotal: false };
    api.respond('GET /wallets', [cash, includedReserve, archived, updated]);
    await route.fulfill({ json: updated });
  });
  await openApp(page, '/wallets');

  const included = page.getByRole('region', { name: 'Include in Total' });
  const excluded = page.getByRole('region', { name: 'Exclude from Total' });
  await expect(included.getByRole('button', { name: /^Leather Wallet/ })).toBeVisible();
  await expect(excluded.getByRole('button', { name: /^Reserve/ })).toBeVisible();
  await expect(page.locator('.totals .balance')).toHaveText('0 ₫');

  const includedArchive = included.locator('details');
  const excludedArchive = excluded.locator('details');
  await expect(includedArchive.locator('summary').getByText('1', { exact: true })).toBeVisible();
  await expect(excludedArchive.locator('summary').getByText('1', { exact: true })).toBeVisible();
  await includedArchive.locator('summary').click();
  await expect(includedArchive.getByRole('button', { name: /^Old Wallet/ })).toBeVisible();
  await expect(excludedArchive.getByRole('button', { name: /^Old Reserve/ })).toBeHidden();

  await excluded.getByRole('button', { name: 'Edit wallet' }).click();
  await page.getByRole('switch', { name: 'Exclude from Total' }).uncheck();
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  await expect(included.getByRole('button', { name: /^Reserve/ })).toBeVisible();
  await expect(page.locator('.totals .balance')).toHaveText('30,000 ₫');
  await excludedArchive.locator('summary').click();
  await excludedArchive.getByRole('button', { name: /^Old Reserve/ }).click();
  await page.getByRole('switch', { name: 'Exclude from Total' }).uncheck();
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  await expect(excluded).toHaveCount(0);
  await expect(includedArchive.locator('summary').getByText('2', { exact: true })).toBeVisible();
  await expect(includedArchive).toContainText('Old Reserve');
  await expect(page.locator('.totals .balance')).toHaveText('40,000 ₫');
});

test('Wallets, Categories and Events keep the circular Add action in reach while scrolling', async ({ page, api }) => {
  api.respond('GET /wallets', Array.from({ length: 4 }, (_, i) => ({ ...cash, id: 'wallet-' + i, name: 'Wallet ' + i })));
  api.respond('GET /categories', Array.from({ length: 5 }, (_, i) => ({ ...other, id: 'category-' + i, name: 'Category ' + i, systemKey: null })));
  api.respond('GET /events', Array.from({ length: 5 }, (_, i) => ({ ...event, id: 'event-' + i, name: 'Event ' + i })));
  api.respond('GET /icon-packs', []);
  const link = (name: string) => page.getByRole('link', { name, exact: true });
  await openApp(page);
  await link('Account').click();

  for (const [screen, item, theme] of [
    ['Wallets', 'wallet', 'light'],
    ['Categories', 'category', 'dark'],
    ['Events', 'event', 'image'],
  ] as const) {
    await link(screen).click();
    const header = page.locator('main > header');
    const add = header.getByRole('button', { name: 'Add ' + item, exact: true });
    await page.evaluate(value => document.documentElement.dataset.theme = value, theme);
    await page.setViewportSize({ width: 390, height: 300 });
    await expect(add).toHaveCSS('border-radius', '50%');
    const before = await add.boundingBox();
    expect(before!.width).toEqual(before!.height);
    expect(before!.x + before!.width).toBeGreaterThanOrEqual(370);
    await page.evaluate(() => window.scrollTo(0, document.documentElement.scrollHeight));
    await expect.poll(() => page.evaluate(() => window.scrollY)).toBeGreaterThan(0);
    await expect.poll(() => add.boundingBox()).toEqual(before);
    await expect(header).toBeInViewport({ ratio: 1 });
    if (screen === 'Wallets') {
      await page.context().setOffline(true);
      const notice = page.getByText(/You’re offline/);
      await expect(notice).toBeVisible();
      const bottom = await notice.evaluate(node => node.getBoundingClientRect().bottom);
      await expect.poll(async () => (await header.boundingBox())?.y).toBe(bottom);
      await page.context().setOffline(false);
      await expect.poll(() => add.boundingBox()).toEqual(before);
    }
    await add.click();
    await expect(page.getByRole('dialog', { name: 'Add ' + item })).toBeVisible();
    await page.getByRole('button', { name: 'Close', exact: true }).click();
    await page.setViewportSize({ width: 390, height: 844 });
    await link('Back').click();
  }
});
