import { verifyAndSignIn } from './auth';
import { expectBottomNavInViewport } from './bottom-nav';
import { expect, test, type Locator } from '@playwright/test';
import { randomUUID } from 'node:crypto';

async function expectTextContrast(control: Locator) {
  const ratio = await control.evaluate(element => {
    // These light-theme controls use opaque sRGB text and backgrounds.
    function luminance(color: string) {
      const rgb = /^rgb\((\d+), (\d+), (\d+)\)$/.exec(color);
      if (!rgb) throw new Error(`Expected opaque RGB, got ${color}`);
      const [r, g, b] = rgb.slice(1).map(channel => {
        const value = Number(channel) / 255;
        return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
      });
      return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }
    const style = getComputedStyle(element);
    const text = luminance(style.color);
    const background = luminance(style.backgroundColor);
    return (Math.max(text, background) + 0.05) / (Math.min(text, background) + 0.05);
  });
  expect.soft(ratio, control.toString()).toBeGreaterThanOrEqual(4.5);
}

test('sign up, record five entries in Leather Wallet, reload and verify reports', async ({ page }, info) => {
  const errors: string[] = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()); });
  const email = randomUUID() + '@example.com';
  const password = 'a long test passphrase';
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const dialog = page.getByRole('dialog');
  const nav = page.getByRole('navigation', { name: 'Main' });
  const tab = (name: string) => nav.getByRole('link', { name, exact: true });
  const expectTab = async (name: string) => {
    await expectBottomNavInViewport(nav);
    await expect(nav.locator('[aria-current="page"]')).toHaveText(name);
    await expect(page.getByRole('heading', { name, level: 1, exact: true })).toHaveCSS('clip-path', 'inset(50%)');
  };
  const capture = async (name: string) => {
    await page.evaluate(() => document.fonts.ready);
    await page.screenshot({ animations: 'disabled', path: info.outputPath(name + '.png'), fullPage: true });
  };

  await page.goto('/');
  await expect(page.getByRole('heading', { name: 'Welcome back' })).toBeVisible();
  await expect(nav).toHaveCount(0);
  await capture('login');
  await page.getByRole('link', { name: 'Create account' }).click();
  await page.getByLabel('Email address').fill(email);
  await button('Send verification link').click();
  await verifyAndSignIn(page, email);
  await expect(page.getByText('No transactions this month')).toBeVisible();
  await expectTab('Transactions');
  await capture('empty');

  async function enter(amount: string, category: string, note: string, excluded = false) {
    await tab('Add transaction').click();
    await expect(nav).toHaveCount(0);
    await expect(page.getByRole('heading', { name: 'Add transaction', level: 1 })).toHaveCSS('clip-path', 'none');
    if (category === 'Deposit') await button('Income').click();
    await page.getByLabel('Amount').fill(amount);
    await button('Category').click();
    if (note === 'Lunch') {
      await button('Add category').click();
      await dialog.getByLabel('Category name').fill(category);
      await dialog.getByRole('button', { name: 'Save' }).click();
    } else {
      await dialog.getByRole('button', { name: category, exact: true }).click();
    }
    await expect(dialog).toBeHidden();
    await page.getByLabel('Note').fill(note);
    if (excluded) await page.getByRole('checkbox').check();
    if (note === 'Lunch') {
      await expectTextContrast(button('Expense'));
      await expectTextContrast(page.locator('.date-label'));
      await expectTextContrast(page.locator('.chip'));
      await capture('entry');
    }
    await button('Save').click();
    await expect(page.getByText(note, { exact: false })).toBeVisible();
  }

  await enter('4000000001', 'Deposit', 'Salary');
  await enter('80000', 'Food', 'Lunch');
  await enter('35000', 'Food', 'Breakfast');
  await enter('329000', 'Other', 'Clinic');
  await enter('500000', 'Other', 'Excluded', true);
  await page.reload();
  await expect(page.locator('.balance')).toHaveText('3,999,056,001 ₫');
  await expect(page.locator('app-summary .net b')).toContainText('+3,999,556,001');
  const rows = page.getByRole('tabpanel').locator('a.row');
  await expect(rows).toHaveCount(5);
  const lunch = rows.filter({ hasText: 'Lunch' });
  await expect(lunch.locator('.sub')).toHaveText('Lunch');
  await expect(lunch.locator('.amount > span:not(.sr)')).toHaveText('80,000');
  await expect(lunch.getByRole('img', { name: 'Leather Wallet' }).locator('.avatar')).toHaveCSS('width', '20px');
  const daily = page.locator('.daily');
  await expect(daily).toHaveText('+3,999,056,001');
  await expect(daily).toHaveCSS('color', await page.locator('.balance').evaluate(el => getComputedStyle(el).color));
  await capture('transactions');
  await page.getByRole('link', { name: /View report/ }).click();
  await expect(nav).toHaveCount(0);
  await expect(page.getByRole('link', { name: 'Back' })).toBeVisible();
  await expect(page.locator('app-summary .net b')).toContainText('+3,999,556,001');
  await expect(page.locator('.ring')).toHaveText('444,000');
  const food = page.locator('.breakdown .row').filter({ hasText: 'Food' });
  await expect(food).toContainText('115,000');
  const outflowColor = await page.locator('app-summary .out').evaluate(el => getComputedStyle(el).color);
  await expect(page.locator('.ring b')).toHaveCSS('color', outflowColor);
  await expect(food.locator('.amount')).toHaveCSS('color', outflowColor);
  await capture('report');
  await button('Income').click();
  await expect(page.locator('.ring')).toHaveText('4,000,000,001');
  const inflowColor = await page.locator('app-summary .in').evaluate(el => getComputedStyle(el).color);
  await expect(page.locator('.ring b')).toHaveCSS('color', inflowColor);
  await expect(page.locator('.breakdown .amount')).toHaveCSS('color', inflowColor);
  await expectTextContrast(button('Income'));
  await page.getByRole('link', { name: 'Back' }).click();
  await tab('Account').click();
  await page.getByRole('link', { name: 'Wallets' }).click();
  await expect(nav).toHaveCount(0);
  await expect(page.getByRole('heading', { name: 'Wallets', exact: true })).toBeVisible();
  await expect(page.locator('.balance')).toHaveText('3,999,056,001 ₫');
  await capture('wallets');
  await page.getByRole('button', { name: /Leather Wallet/ }).click();
  await lunch.click();
  await expect(nav).toHaveCount(0);
  await page.getByLabel('Amount').fill('90000');
  await button('Save').click();
  await expect(page.locator('.balance')).toHaveText('3,999,046,001 ₫');
  await lunch.click();
  await button('Delete transaction').click();
  await button('Delete').click();
  await expect(page.locator('.balance')).toHaveText('3,999,136,001 ₫');
  await page.getByRole('link', { name: /View report/ }).click();
  await page.setViewportSize({ width: 320, height: 480 });
  await expect(nav).toHaveCount(0);
  async function scrollPeriod(screen: string) {
    const header = page.locator('main > header');
    const strip = page.getByRole('tablist', { name: 'Period' });
    const summary = page.locator('app-summary');
    await expect.poll(() => header.evaluate(el => el.getBoundingClientRect().top)).toBe(0);
    const bottom = await strip.evaluate(el => el.getBoundingClientRect().bottom);
    expect(await summary.evaluate(el => el.getBoundingClientRect().top)).toBe(bottom);
    await page.evaluate(() => window.scrollTo(0, document.documentElement.scrollHeight));
    await expect.poll(() => page.evaluate(() => window.scrollY)).toBeGreaterThan(0);
    await expect(header).toBeInViewport({ ratio: 1 });
    expect(await strip.evaluate(el => el.getBoundingClientRect().bottom)).toBe(bottom);
    expect(await summary.evaluate(el => el.getBoundingClientRect().top)).toBeLessThan(bottom);
    await page.screenshot({ animations: 'disabled', path: info.outputPath(screen + '-scrolled.png') });
  }
  await scrollPeriod('report');
  await expect(page.getByRole('link', { name: /Debt/ })).toBeInViewport();
  await page.getByRole('link', { name: 'Back' }).click();
  await expectTab('Transactions');
  await scrollPeriod('transactions');
  const lastRow = await page.getByRole('tabpanel').locator('a.row').last().boundingBox();
  const add = await tab('Add transaction').boundingBox();
  expect(lastRow!.y + lastRow!.height).toBeLessThanOrEqual(add!.y);
  await tab('Add transaction').click();
  await expect(page).toHaveURL(/\/transactions\/new$/);
  await expect(nav).toHaveCount(0);
  await page.goBack();
  await expectTab('Transactions');
  await tab('Account').click();
  await expectTab('Account');
  await expect(page.getByText(email, { exact: true })).toBeVisible();
  await page.reload();
  await expectTab('Account');
  await button('Sign out').click();
  await expect(page).toHaveURL(/\/login$/);
  await expect(nav).toHaveCount(0);
  await page.getByLabel('Email address').fill(email);
  await page.getByLabel('Password', { exact: true }).fill(password);
  await button('Sign in').click();
  await expect(page.getByRole('tabpanel').locator('a.row')).toHaveCount(4);
  expect(errors).toEqual([]);
});

test('small-screen validation, multiple currencies, account isolation and expiry', async ({ page }, info) => {
  const errors: string[] = [];
  page.on('pageerror', error => errors.push(error.message));
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const dialog = page.getByRole('dialog');
  const noOverflow = async () => expect(await page.evaluate(() =>
    document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);

  await page.setViewportSize({ width: 320, height: 640 });
  await page.goto('/signup');
  await button('Send verification link').click();
  await expect(page.getByText('Enter a valid email address.')).toBeVisible();
  await noOverflow();
  const email = randomUUID() + '@example.com';
  await page.getByLabel('Email address').fill(email);
  await button('Send verification link').click();
  await verifyAndSignIn(page, email);
  await expect(page.getByText('No transactions this month')).toBeVisible();
  await page.getByRole('link', { name: 'Account' }).click();
  await page.getByRole('link', { name: 'Wallets' }).click();
  await page.getByRole('main').getByRole('button', { name: 'Add wallet' }).click();
  await dialog.getByLabel('Wallet name').fill('Bank');
  await dialog.getByRole('combobox').selectOption('USD');
  await dialog.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByRole('button', { name: /Bank/ })).toBeVisible();
  await page.getByRole('button', { name: /Leather Wallet/ }).click();
  await page.getByRole('navigation').getByRole('link', { name: 'Add transaction' }).click();
  await button('Wallet').click();
  await dialog.getByRole('button', { name: /Bank/ }).click();
  await page.getByLabel('Amount').fill('0.001');
  await button('Save').click();
  await expect(page.getByText('Choose a category.')).toBeVisible();
  await expect(page.getByText(/positive amount/)).toBeVisible();
  await noOverflow();
  await page.getByLabel('Amount').fill('45.20');
  await button('Category').click();
  await button('Other').click();
  await button('Save').click();
  await expect(page.locator('.balance')).toHaveText('−45.20 USD');
  await button('Choose wallet').click();
  await button('All wallets · VND').click();
  await expect(page.locator('app-summary')).toContainText('Excluded currencies USD');
  await expect(page.locator('.balance')).toHaveText('0 ₫');
  await noOverflow();
  await page.screenshot({ animations: 'disabled', path: info.outputPath('small.png'), fullPage: true });
  await page.setViewportSize({ width: 1280, height: 850 });
  await page.reload();
  await expect(page.locator('.balance')).toHaveText('0 ₫');
  await expect(page.getByRole('tabpanel').locator('a.row')).toHaveCount(1);
  await noOverflow();
  await page.screenshot({ animations: 'disabled', path: info.outputPath('wide.png') });
  await page.route('**/api/v1/wallets?*', route => route.fulfill({ status: 401 }));
  await page.reload();
  await expect(page.getByText(/session expired/)).toBeVisible();
  await expect(page).toHaveURL(/\/login$/);
  await page.screenshot({ animations: 'disabled', path: info.outputPath('expired.png') });
  expect(errors).toEqual([]);
});
