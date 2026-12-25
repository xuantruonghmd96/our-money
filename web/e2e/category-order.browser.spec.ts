import type { Category, CategoryArrangementRequest } from '../src/app/core/api/client';
import { cash, expect, openApp, other, test } from './mock-api';

test('saves a drag into another parent and applies the three-child limit after picker filtering', async ({ page, api }) => {
  const food = { ...other, id: 'food', name: 'Food', systemKey: null };
  const travel = { ...other, id: 'travel', name: 'Travel', systemKey: null, walletIds: ['other-wallet'] };
  const child = (id: string, name: string, parentId: string, hidden = false): Category =>
    ({ ...food, id, name, parentId, hiddenFromCreation: hidden });
  let categories = [
    food, travel,
    child('groceries', 'Groceries', food.id), child('lunch', 'Lunches', food.id), child('snacks', 'Snacks', food.id),
    child('takeout', 'Takeout', food.id), child('bus', 'Bus', travel.id), child('train', 'Train', travel.id),
    child('ferry', 'Ferry', travel.id), child('taxi', 'Taxi', travel.id, true),
  ];
  api.handle('GET /categories', route => route.fulfill({ json: categories }));
  api.handle('PUT /categories/order', async route => {
    const body = route.request().postDataJSON() as CategoryArrangementRequest;
    expect(body.parentChanges).toEqual([{ categoryId: 'groceries', parentId: 'travel' }]);
    categories = categories.map(row => ({
      ...row,
      parentId: row.id === 'groceries' ? 'travel' : row.parentId,
      sortOrder: body.orderedIds.indexOf(row.id),
    }));
    await route.fulfill({ status: 204 });
  });

  await openApp(page, '/categories');
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  await expect(button('Show more... Food')).toBeVisible();
  await expect(button('Snacks')).toBeVisible();
  await expect(button('Takeout')).toBeHidden();
  await button('Show more... Food').click();
  await expect(button('Takeout')).toBeFocused();
  await expect(button('Show more... Food')).toHaveCount(0);
  await expect(button('Show less Food')).toHaveCount(0);
  await button('Reorder categories').click();
  const from = (await button('Move Groceries').boundingBox())!;
  const to = (await page.locator('[data-category="travel"] > .category-entry').boundingBox())!;
  await page.mouse.move(from.x + from.width / 2, from.y + from.height / 2);
  await page.mouse.down();
  await page.mouse.move(to.x + to.width / 2, to.y + to.height / 2, { steps: 8 });
  await expect(page.getByText('New parent', { exact: true })).toBeVisible();
  await page.mouse.up();
  await expect(page.locator('#branch-travel [data-category="groceries"]')).toBeVisible();
  await button('Done').click();
  await expect(button('Reorder categories')).toBeVisible();
  await expect(button('Show more... Food')).toHaveCount(0);

  await page.goto('/transactions/new');
  await expect(button('Category')).toBeVisible();
  await button('Category').click();
  await expect(button('Travel')).toHaveCount(0);
  await expect(page.locator('#branch-travel [data-category]:visible')).toHaveCount(3);
  await expect(button('Taxi')).toHaveCount(0);
  await button('Show more... Travel').click();
  await expect(button('Groceries')).toBeFocused();
  await expect(button('Show more... Travel')).toHaveCount(0);
  await expect(button('Show less Travel')).toHaveCount(0);
  await button('Groceries').click();
  await expect(button('Category')).toHaveText('Groceries');
  await expect(button('Wallet')).toContainText(cash.name);
});
