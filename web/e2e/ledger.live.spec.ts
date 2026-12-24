import { randomUUID } from 'node:crypto';
import { expect, test } from '@playwright/test';
import activity from '../../shared/fixtures/reports/activity.json';
import type { Category, Session, Wallet } from '../src/app/core/api/client';
import { money } from '../src/app/shared/money';
import { emailLink } from './auth';

test.use({ timezoneId: 'Asia/Ho_Chi_Minh' });

test('saves a transaction and displays the shared ledger totals after reload', async ({ page }) => {
  const { asOf, baseCurrency, localTime, transactions, transfer, expected } = activity;
  const instant = (date: string) => new Date(date + 'T' + localTime).toISOString();
  await page.clock.setFixedTime(new Date(instant(asOf)));

  const email = randomUUID() + '@example.com';
  const signUp = await page.request.post('/api/v1/auth/signup', { data: { email } });
  await expect(signUp).toBeOK();
  const token = new URLSearchParams(new URL(emailLink(email, '/verify-email')).hash.slice(1)).get('token');
  const verify = await page.request.post('/api/v1/auth/verify-email', {
    data: { token, password: 'a long test passphrase' },
  });
  await expect(verify).toBeOK();
  const session: Session = await verify.json();
  const headers = { Authorization: 'Bearer ' + session.accessToken };
  const create = async (path: string, data: object) => {
    const response = await page.request.post('/api/v1/' + path, { headers, data });
    await expect(response, 'Seed ' + path).toBeOK();
    return response.json();
  };

  const initialWallets = await page.request.get('/api/v1/wallets', { headers });
  await expect(initialWallets).toBeOK();
  const [cash]: Wallet[] = await initialWallets.json();
  const bank: Wallet = await create('wallets', { name: 'Bank', currency: transfer.toCurrency });
  const catalog = await page.request.get('/api/v1/categories?includeDebt=true', { headers });
  await expect(catalog).toBeOK();
  const categories = new Map((await catalog.json() as Category[]).map(category => [category.systemKey, category.id]));

  const entry = transactions.find(item => item.category === 'expense.other' && item.includeInReports)!;
  const participants = new Map<string, string>();
  for (const item of transactions) {
    if (item === entry) continue;
    if (item.participant && !participants.has(item.participant)) {
      const person = await create('participants', { name: item.participant });
      participants.set(item.participant, person.id);
    }
    await create('transactions', {
      walletId: item.currency === cash.currency ? cash.id : bank.id,
      categoryId: categories.get(item.category), amountMinor: item.amountMinor,
      occurredAt: instant(item.localDate), localDate: item.localDate, includeInReports: item.includeInReports,
      participantId: item.participant ? participants.get(item.participant) : undefined,
    });
  }
  await create('transfers', {
    fromWalletId: cash.id, toWalletId: bank.id, amountMinor: transfer.amountMinor,
    receivedAmountMinor: transfer.receivedAmountMinor, feeMinor: transfer.feeMinor,
    occurredAt: instant(transfer.localDate), localDate: transfer.localDate,
  });

  // The account marker lets the app restore its session from the verification cookie.
  await page.addInitScript(userId => localStorage.setItem('our-money.account', userId), session.userId);
  await page.goto('/transactions');
  await page.getByRole('navigation').getByRole('link', { name: 'Add transaction' }).click();
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const amount = (minor: number) => money(BigInt(minor), baseCurrency);
  await button('Wallet').click();
  await button(cash.name + ' · ' + cash.currency).click();
  await page.getByLabel('Amount', { exact: true }).fill(amount(entry.amountMinor));
  await page.getByLabel('Date', { exact: true }).fill(entry.localDate);
  await page.getByLabel('Note', { exact: true }).fill('Groceries saved through the web');
  await button('Category').click();
  await button('Other').click();
  await button('Save').click();
  const entryRow = page.getByRole('tabpanel').getByRole('link', { name: /Groceries saved through the web/ });
  await expect(entryRow).toBeVisible();

  await page.reload();
  await expect(entryRow).toBeVisible();
  await expect(page.locator('.balance')).toHaveText(amount(expected.balancesMinor.VND) + ' ₫');
  await page.getByRole('link', { name: /View report/ }).click();
  const signed = (minor: number) => money(BigInt(minor), baseCurrency, false, true);
  await expect(page.locator('.report-balances dd')).toHaveText([
    signed(expected.report.openingBalanceMinor), signed(expected.report.endingBalanceMinor), signed(expected.report.netIncomeMinor),
  ]);
  await expect(page.locator('.report-notice')).toContainText('Excluded currencies ' + expected.report.omittedCurrencies.join(', '));

  const editWallet = (name: string) => page.getByRole('button', { name: 'Edit wallet', description: name });
  const exclusion = page.getByRole('switch', { name: 'Exclude from Total' });
  await button('Choose wallet').click();
  await editWallet(cash.name).click();
  await exclusion.check();
  await button('Save').click();
  await expect(button('All wallets')).toContainText(money(BigInt(expected.balancesMinor.USD), bank.currency, true));

  await page.reload();
  await editWallet(cash.name).click();
  await expect(exclusion).toBeChecked();
  await button('Close').click();
  await editWallet(bank.name).click();
  await exclusion.check();
  await button('Save').click();
  await expect(button('All wallets')).toContainText('0 ₫');
  await button('All wallets').click();
  await expect(page.locator('.report-balances dd')).toHaveText(['0', '0', '0']);
  await expect(page.locator('.report-notice')).toHaveCount(0);

  await page.getByRole('link', { name: 'Back', exact: true }).click();
  await expect(page.locator('.balance')).toHaveText('0 ₫');
  await expect(entryRow).toHaveCount(0);
  await page.getByRole('tab', { name: 'Future' }).click();
  await expect(page.locator('.hero')).toContainText('Projected balance');
  await expect(page.locator('.balance')).toHaveText('0 ₫');
  await page.getByRole('tab', { name: 'This month' }).click();
  await button('Choose wallet').click();
  await page.getByRole('button', { name: new RegExp('^' + cash.name) }).click();
  await expect(entryRow).toBeVisible();
  await expect(page.locator('.balance')).toHaveText(amount(expected.balancesMinor.VND) + ' ₫');
});
