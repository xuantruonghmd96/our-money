import { expect, test } from '@playwright/test';
import { randomUUID } from 'node:crypto';
import { verifyAndSignIn } from './auth';

test('Wallets, Categories and Events keep the circular Add action in reach while scrolling', async ({ page }, info) => {
  const email = randomUUID() + '@example.com';
  const link = (name: string) => page.getByRole('link', { name, exact: true });
  await page.goto('/signup');
  await page.getByLabel('Email address').fill(email);
  await page.getByRole('button', { name: 'Send verification link' }).click();
  await verifyAndSignIn(page, email);
  await link('Account').click();

  for (const [screen, item, count, theme] of [
    ['Wallets', 'wallet', 3, 'light'],
    ['Categories', 'category', 0, 'dark'],
    ['Events', 'event', 5, 'image'],
  ] as const) {
    await link(screen).click();
    const header = page.locator('main > header');
    const add = header.getByRole('button', { name: 'Add ' + item, exact: true });
    for (let i = 1; i <= count; i++) {
      const name = screen + ' ' + i;
      await add.click();
      await page.getByLabel(item + ' name').fill(name);
      await page.getByRole('button', { name: 'Save', exact: true }).click();
      await expect(page.getByRole('button', { name })).toBeVisible();
    }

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
    await page.screenshot({ animations: 'disabled', path: info.outputPath(screen + '.png') });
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
