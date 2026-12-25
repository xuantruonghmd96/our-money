import { expect, type Locator } from '@playwright/test';

export async function expectBottomNavInViewport(nav: Locator) {
  await expect(nav).toBeVisible();
  for (const control of await nav.locator(':scope > *').all()) {
    await expect(control).toBeVisible();
  }

  // Compare CSS bounds because Chromium can round sticky intersections to whole pixels.
  await expect.poll(() => nav.evaluate(bar => {
    const { clientWidth, clientHeight } = document.documentElement;
    return Math.max(...[bar, ...bar.children].map(element => {
      const { top, bottom, left, right } = element.getBoundingClientRect();
      return Math.max(-top, bottom - clientHeight, -left, right - clientWidth);
    }));
  })).toBeLessThan(1);
}
