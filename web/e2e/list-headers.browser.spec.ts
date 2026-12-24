import { cash, event, expect, openApp, other, test } from './mock-api';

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
