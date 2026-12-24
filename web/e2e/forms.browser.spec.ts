import { cash, event, expect, expense, openApp, other, test } from './mock-api';

const bank = { ...cash, id: 'bank', name: 'Bank', currency: 'USD' };

test('switching a new transaction to Debt selects Lend for an eligible wallet', async ({ page, api }) => {
  const lend = { ...other, id: 'debt.lend', systemKey: 'debt.lend', type: 'debt', walletIds: [cash.id] };
  const borrow = { ...other, id: 'debt.borrow', systemKey: 'debt.borrow', type: 'debt' };
  api.respond('GET /wallets', [cash, bank]);
  api.respond('GET /categories', [other, lend, borrow]);

  await openApp(page, '/transactions/new');
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const category = button('Category');
  await button('Debt').click();
  await expect(category).toHaveText('Lend');
  await expect(page.getByRole('checkbox', { name: 'Exclude from reports' })).toBeChecked();

  await category.click();
  await button('Borrow').click();
  await button('Debt').click();
  await expect(category).toHaveText('Borrow');

  await button('Expense').click();
  await button('Wallet').click();
  await button('Bank · USD').click();
  await button('Debt').click();
  await expect(category).toHaveText('Select category');
});

for (const { action, otherAction, balanceMinor } of [
  { action: 'Repay', otherAction: 'Borrow', balanceMinor: -123456 },
  { action: 'Collect', otherAction: 'Lend', balanceMinor: 123456 },
]) {
  test(`${action} prefills the outstanding debt and allows a partial payment`, async ({ page, api }) => {
    const person = { id: 'lan', name: 'Lan' };
    const categoryId = `debt.${action.toLowerCase()}`;
    const otherCategoryId = `debt.${otherAction.toLowerCase()}`;
    api.respond('GET /wallets', [cash, bank]);
    api.respond('GET /categories', [other, ...[otherCategoryId, categoryId].map(id => ({
      ...other, id, systemKey: id, type: 'debt',
    }))]);
    api.respond('GET /transactions/participants', [person]);
    api.respond('GET /reports/settings', { baseCurrency: bank.currency, weekStartsOn: 1 });
    api.respond('GET /reports/debts', {
      currency: bank.currency,
      totals: {
        theyOweYouMinor: Math.max(0, balanceMinor), youOweMinor: Math.max(0, -balanceMinor), netMinor: balanceMinor,
      },
      omittedCurrencies: [],
      people: [{
        participantId: person.id, participantName: person.name, avatar: null,
        balanceMinor, lastCategoryId: otherCategoryId, lastLocalDate: '2026-01-15',
      }],
    });
    api.handle('POST /transactions', async route => {
      expect(route.request().postDataJSON()).toMatchObject({
        walletId: bank.id, categoryId, participantId: person.id, amountMinor: 2500,
      });
      await route.fulfill({ status: 201, json: expense });
    });

    await openApp(page, '/debt/lan');
    const amount = page.getByLabel('Amount', { exact: true });
    await page.getByRole('link', { name: otherAction, exact: true }).click();
    await expect(amount).toHaveValue('');
    await page.getByRole('link', { name: 'Close' }).click();
    await page.getByRole('link', { name: action, exact: true }).click();
    await expect(amount).toHaveValue('1,234.56');
    await page.reload();
    await expect(amount).toHaveValue('1,234.56');
    await amount.fill('25.00');
    await page.getByRole('button', { name: 'Save', exact: true }).click();
    await expect(page).toHaveURL(/\/debt\/lan$/);
  });
}

test('a cross-currency transfer requires both amounts and sends the fee separately', async ({ page, api }) => {
  api.respond('GET /wallets', [cash, bank]);
  api.handle('POST /transfers', async route => {
    expect(route.request().postDataJSON()).toMatchObject({
      fromWalletId: cash.id, toWalletId: bank.id, amountMinor: 25000, receivedAmountMinor: 100, feeMinor: 700,
    });
    await route.fulfill({ status: 201, json: expense });
  });
  await openApp(page, '/transactions/transfer');
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const input = (name: string) => page.getByLabel(name, { exact: true });
  await expect(input('Note')).toHaveValue('Transfer to Bank');
  await input('Amount').fill('25000');
  await button('Save').click();
  await expect(page.getByRole('alert')).toBeVisible();
  await input('Received amount').fill('1.00');
  await page.getByRole('checkbox', { name: 'Add transfer fee' }).check();
  await input('Transfer fee').fill('700');
  await expect(page.getByRole('checkbox', { name: 'Exclude from reports' })).toBeChecked();
  await button('Save').click();
  await expect(page).toHaveURL(/\/transactions$/);
});

test('paired transfer deletion shows the fee and sends the selected scope', async ({ page, api }) => {
  const transfer = { ...expense, id: 'transfer-out', note: 'Transfer to Bank', pairedTransactionId: 'transfer-in' };
  api.respond('GET /wallets', [cash, bank]);
  api.respond('GET /transactions/transfer-out', transfer);
  api.respond('GET /transactions/transfer-out/impact', {
    transactionCount: 3, walletIds: [cash.id, bank.id], feeWalletId: cash.id, feeMinor: 700, pairedAmountMinor: 100,
  });
  api.handle('DELETE /transactions/transfer-out', async (route, url) => {
    expect(url.searchParams.get('applyToPair')).toBe('true');
    await route.fulfill({ status: 204 });
  });
  await openApp(page, '/transactions/transfer-out');
  await page.getByRole('button', { name: 'Delete transaction' }).click();
  const confirmation = page.getByRole('dialog');
  await expect(confirmation).toContainText('3 transactions');
  await expect(confirmation).toContainText('Transfer fee · Leather Wallet · 700 ₫');
  await confirmation.getByRole('button', { name: 'Delete transfer and fee' }).click();
  await expect(page).toHaveURL(/\/transactions$/);
});

test('credit wallet saves an amount owed and distinguishes available credit', async ({ page, api }) => {
  const card = {
    ...cash, id: 'card', name: 'Visa', type: 'credit', icon: 'ewallet.momo',
    excludeFromTotal: true,
    balanceMinor: -2300000, projectedBalanceMinor: -2300000, creditLimitMinor: 10000000,
    amountOwedMinor: 2300000, availableCreditMinor: 7700000, transactionCount: 1,
  };
  api.respond('GET /icon-packs', ['ewallets']);
  api.handle('POST /wallets', async route => {
    expect(route.request().postDataJSON()).toMatchObject({
      name: 'Visa', type: 'credit', currency: 'VND', creditLimitMinor: 10000000, openingBalanceMinor: -2300000,
      icon: card.icon, excludeFromTotal: true,
    });
    api.respond('GET /wallets', [cash, card]);
    await route.fulfill({ status: 201, json: card });
  });
  await openApp(page, '/wallets');
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  await button('Add wallet').click();
  await page.getByLabel('Wallet name').fill('Visa');
  await button('Credit').click();
  await page.getByLabel('Credit limit').fill('10000000');
  await page.getByLabel('Amount owed now').fill('2300000');
  const exclusion = page.getByRole('switch', { name: 'Exclude from Total' });
  await expect(exclusion).not.toBeChecked();
  await exclusion.check();
  await button('Choose icon').click();
  const search = page.getByRole('searchbox');
  await search.fill('Camping');
  await expect(button('Camping')).toBeDisabled();
  await search.fill('MoMo');
  await button('MoMo').click();
  await button('Save').click();
  const row = page.getByRole('button', { name: /^Visa Credit/ });
  await expect(row).toContainText('7,700,000 available');
  await expect(row).toContainText('−2,300,000');
});

test('category merge shows the affected wallet and keeps the source category', async ({ page, api }) => {
  const meals = { ...other, id: 'meals', name: 'Meals out', systemKey: null, walletIds: [cash.id] };
  const bakery = { ...meals, id: 'bakery', name: 'Bakery', parentId: meals.id };
  api.respond('GET /categories', [meals, bakery]);
  api.respond('GET /categories/meals/impact', { transactionCount: 1, childCount: 1, walletIds: [cash.id] });
  api.handle('POST /categories/meals/merge', async route => {
    expect(route.request().postDataJSON()).toEqual({ destinationId: bakery.id });
    await route.fulfill({ status: 204 });
  });
  await openApp(page, '/categories');
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  await button('Meals out').click();
  await expect(button('Delete category 1 transaction')).toBeDisabled();
  await button('Merge into another category').click();
  await page.getByRole('dialog', { name: 'Merge into another category' }).getByRole('button', { name: 'Bakery' }).click();
  await expect(page.getByText('1 transaction · Leather Wallet')).toBeVisible();
  await button('Merge').click();
  await expect(page.getByRole('dialog', { name: 'Edit category' })).toBeHidden();
  await expect(button('Meals out')).toBeVisible();
});

test('transaction entry links an event and uses an existing participant from contacts', async ({ page, api }) => {
  const person = { id: 'minh', name: 'Minh' };
  api.respond('GET /events', [event]);
  api.respond('GET /transactions/participants', [person]);
  api.handle('POST /transactions', async route => {
    expect(route.request().postDataJSON()).toMatchObject({
      amountMinor: 500, categoryId: other.id, eventId: event.id, participantId: person.id,
    });
    await route.fulfill({ status: 201, json: expense });
  });
  await page.addInitScript(() => {
    Object.defineProperty(navigator, 'contacts', { value: {
      select: async (fields: string[], options: { multiple: boolean }) => {
        if (fields.join(',') !== 'name' || options.multiple) throw Error('Unexpected contact request');
        return [{ name: ['  Minh  '] }];
      },
    } });
  });
  await openApp(page, '/transactions/new');
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  await button('Save').click();
  await expect(page.getByText('Choose a category.')).toBeVisible();
  await page.getByLabel('Amount', { exact: true }).fill('500');
  await button('Category').click();
  await button('Other').click();
  await button('With').click();
  await page.getByRole('button', { name: /Pick from contacts/ }).click();
  await expect(button('With Minh')).toBeVisible();
  await button('Select event').click();
  await button(event.name).click();
  await button('Save').click();
  await expect(page).toHaveURL(/\/transactions$/);
});

test('participant avatars use colored backgrounds across themes', async ({ page, api }) => {
  const initials = Array.from({ length: 30 }, (_, index) => ({
    id: index.toString(16).padStart(2, '0'), name: index === 4 ? 'Nam' : `Participant ${index}`, avatar: null,
  }));
  const nam = initials[4];
  api.respond('GET /participants', [
    ...initials,
    { id: '30', name: 'Lan', avatar: 'expense.other' },
    { id: '31', name: 'Minh', avatar: 'bank.vcb' },
  ]);
  api.respond('GET /transactions/participants', [nam]);
  api.respond('GET /categories', [other, { ...other, id: 'lend', systemKey: 'debt.lend', type: 'debt' }]);
  api.respond('GET /reports/debts', {
    currency: cash.currency,
    totals: { theyOweYouMinor: 500, youOweMinor: 0, netMinor: 500 },
    omittedCurrencies: [],
    people: [{
      participantId: null, participantName: null, avatar: null,
      balanceMinor: 500, lastCategoryId: 'lend', lastLocalDate: '2026-01-15',
    }],
  });

  await openApp(page, '/participants');
  const avatar = (name: string) => page.getByRole('button', { name, exact: true }).locator('.avatar');
  const initialAvatars = page.locator('app-person-avatar > .avatar');
  await expect(initialAvatars).toHaveCount(30);
  const illustration = avatar('Lan');
  await expect(illustration).toHaveAttribute('src', '/icons/ellipsis.svg');
  await illustration.scrollIntoViewIfNeeded();
  const svgBackground = await illustration.evaluate(async (image: HTMLImageElement) => {
    await image.decode();
    const response = await fetch(image.currentSrc);
    const asset = new DOMParser().parseFromString(await response.text(), 'image/svg+xml');
    return asset.documentElement.querySelector(':scope > circle')?.getAttribute('fill');
  });
  expect(svgBackground).toBe('#FFE28A');
  for (const theme of ['light', 'dark', 'image']) {
    await page.evaluate(value => document.documentElement.dataset.theme = value, theme);
    const palette = await initialAvatars.evaluateAll(avatars => avatars.map(avatar => {
      const { backgroundColor } = getComputedStyle(avatar);
      const channels = backgroundColor.match(/\d+/g)!.slice(0, 3).map(Number);
      const [red, green, blue] = channels.map(channel => {
        const value = channel / 255;
        return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
      });
      const luminance = 0.2126 * red + 0.7152 * green + 0.0722 * blue;
      return { backgroundColor, chromatic: new Set(channels).size > 1, contrast: 1.05 / (luminance + 0.05) };
    }));
    expect(new Set(palette.map(swatch => swatch.backgroundColor)).size).toBe(30);
    expect(palette.every(swatch => swatch.chromatic && swatch.contrast >= 4.5)).toBe(true);
    await expect(avatar('Nam')).toHaveCSS('background-color', 'rgb(166, 83, 16)');
    await expect(avatar('Nam')).toHaveCSS('color', 'rgb(255, 255, 255)');
    await expect(illustration).toHaveCSS('background-color', 'rgba(0, 0, 0, 0)');
    await expect(avatar('Minh')).toHaveCSS('background-color', 'rgb(212, 245, 233)');
  }

  await page.goto('/transactions/new');
  await page.getByRole('button', { name: 'With', exact: true }).click();
  await expect(avatar('Nam')).toHaveCSS('background-color', 'rgb(166, 83, 16)');

  await page.goto('/debt');
  await expect(page.getByRole('link', { name: /Someone/ }).locator('.avatar'))
    .toHaveCSS('background-color', 'rgb(15, 122, 120)');
});
