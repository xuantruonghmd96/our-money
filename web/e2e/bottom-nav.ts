import { expect, type Locator } from '@playwright/test';

export async function expectBottomNavInViewport(nav: Locator) {
  await expect(nav).toBeVisible();
  // Chromium can round the sticky bar's intersection to whole pixels.
  await expect.poll(() => nav.evaluate(bar => {
    const { top, bottom, left, right } = bar.getBoundingClientRect();
    return Math.max(-top, bottom - innerHeight, -left, right - innerWidth);
  })).toBeLessThan(1);
  for (const control of await nav.locator(':scope > *').all()) {
    await expect(control).toBeInViewport({ ratio: 1 });
  }
}
