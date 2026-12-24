import { expect, test } from '@playwright/test';
import { randomUUID } from 'node:crypto';
import { verifyAndSignIn } from './auth';
import activity from '../../shared/fixtures/reports/activity.json';
import { money } from '../src/app/shared/money';

test.use({ timezoneId: 'Asia/Ho_Chi_Minh' });

test('shared ledger keeps transfers, report activity and all-time balances distinct after reload', async ({ page }) => {
  await page.clock.setFixedTime(new Date(`${activity.asOf}T${activity.localTime}`));
  const email = randomUUID() + '@example.com';
  await page.goto('/signup');
  await page.getByLabel('Email address').fill(email);
  await page.getByRole('button', { name: 'Send verification link' }).click();
  await verifyAndSignIn(page, email);
  await expect(page.getByText('No transactions this month')).toBeVisible();

  const { baseCurrency, transactions, transfer, expected } = activity;
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const input = (name: string) => page.getByLabel(name, { exact: true });
  const amount = (minor: number, currency = baseCurrency) => money(BigInt(minor), currency);
  const categories: Record<string, string> = {
    'income.deposit': 'Deposit', 'expense.withdraw': 'Withdraw', 'expense.other': 'Other',
    'debt.lend': 'Lend', 'debt.collect': 'Collect', 'debt.borrow': 'Borrow', 'debt.repay': 'Repay',
  };
  // Navigation refreshes the wallet list. Finish that read before saving a new wallet.
  const refreshed = page.waitForResponse('**/api/v1/reports?*');
  await button('Choose wallet').click();
  await refreshed;
  await button('Add wallet').click();
  await input('Wallet name').fill('Bank');
  await page.getByRole('combobox', { name: 'Currency' }).selectOption(transfer.toCurrency);
  await button('Save').click();
  await button('All wallets · ' + baseCurrency).click();

  const people = new Set<string>();
  for (const item of transactions) {
    await page.getByRole('navigation').getByRole('link', { name: 'Add transaction' }).click();
    await button('Wallet').click();
    await button((item.currency === baseCurrency ? 'Leather Wallet' : 'Bank') + ' · ' + item.currency).click();
    if (item.category.startsWith('income.')) await button('Income').click();
    if (item.category.startsWith('debt.')) await button('Debt').click();
    await button('Category').click();
    await button(categories[item.category]).click();
    await input('Amount').fill(amount(item.amountMinor, item.currency));
    await input('Date').fill(item.localDate);
    if (item.participant) {
      await button('With Someone').click();
      if (people.has(item.participant)) {
        await button(item.participant).click();
      } else {
        await input('Type a name').fill(item.participant);
        await page.getByRole('button', { name: 'Add “' + item.participant + '”' }).click();
        people.add(item.participant);
      }
    }
    await page.getByRole('checkbox').setChecked(!item.includeInReports);
    await button('Save').click();
    await expect(page.getByRole('navigation')).toBeVisible();
  }

  await button('More options').click();
  await button('Transfer money').click();
  await page.getByRole('link', { name: 'Leather Wallet · ' + transfer.fromCurrency }).click();
  await input('Amount').fill(amount(transfer.amountMinor));
  await input('Received amount').fill(amount(transfer.receivedAmountMinor, transfer.toCurrency));
  await input('Date').fill(transfer.localDate);
  await page.getByRole('checkbox', { name: 'Add transfer fee' }).check();
  await input('Transfer fee').fill(amount(transfer.feeMinor));
  await expect(page.getByRole('checkbox', { name: /Exclude from reports/ })).toBeChecked();
  await button('Save').click();
  await expect(page.getByRole('navigation')).toBeVisible();
  await page.reload();

  const { report, debts } = expected;
  await expect(page.locator('.balance')).toHaveText(amount(expected.balancesMinor.VND) + ' ₫');
  for (const [category, flow] of [['Collect', 'in'], ['Lend', 'out']]) {
    const color = await page.locator('app-summary .' + flow).evaluate(el => getComputedStyle(el).color);
    const debtAmount = page.locator('a.row').filter({ hasText: category }).locator('.amount');
    await expect(debtAmount).toHaveCSS('color', color);
  }
  await button('Choose wallet').click();
  await expect(button('All wallets · USD')).toContainText(amount(expected.balancesMinor.USD, 'USD') + ' USD');
  await button('All wallets · VND').click();
  await page.getByRole('tab', { name: /future/i }).click();
  await expect(page.locator('.balance')).toHaveText(amount(expected.projectedBalancesMinor.VND) + ' ₫');
  await page.getByRole('tab', { name: /this month/i }).click();
  await page.getByRole('link', { name: /View report/ }).click();
  const summary = page.locator('app-summary');
  await expect(summary.locator('.in')).toHaveText(amount(report.inflowMinor));
  await expect(summary.locator('.out')).toHaveText(amount(report.outflowMinor));
  await expect(summary.locator('.net b')).toContainText(amount(report.netMinor));
  await expect(summary).toContainText('Excluded currencies ' + report.omittedCurrencies.join(', '));
  for (const type of ['expense', 'income']) {
    await button(type === 'expense' ? 'Expense' : 'Income').click();
    const rows = page.locator('.breakdown .row');
    const totals = Object.entries(report.categories).filter(([key]) => key.startsWith(type + '.'));
    await expect(rows).toHaveCount(totals.length);
    for (const [key, minor] of totals)
      await expect(rows.filter({ hasText: categories[key] })).toContainText(amount(minor));
  }
  const debt = page.getByRole('link', { name: /They owe you/ });
  await expect(debt).toContainText(`They owe you ${amount(report.debt.theyOweYouMinor)} · You owe ${amount(report.debt.youOweMinor)}`);
  await debt.click();
  await expect(page.locator('.totals .in')).toHaveText(amount(debts.totals.theyOweYouMinor) + ' ₫');
  await expect(page.locator('.totals .out')).toHaveText(amount(debts.totals.youOweMinor) + ' ₫');
  await expect(page.locator('.totals .net')).toContainText(amount(debts.totals.netMinor) + ' ₫');
  await expect(page.locator('.omitted')).toContainText(debts.omittedCurrencies.join(', '));
  for (const person of debts.people) {
    const row = page.getByRole('link', { name: person.participant ?? 'Someone' });
    await expect(row).toContainText(money(BigInt(person.balanceMinor), baseCurrency, true, true));
  }
});
