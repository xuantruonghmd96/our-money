import { expect, test } from '@playwright/test';
import { randomUUID } from 'node:crypto';
import { verifyAndSignIn } from './auth';

test.beforeEach(async ({ page }) => {
  const email = randomUUID() + '@example.com';
  await page.goto('/signup');
  await page.getByLabel('Email address').fill(email);
  await page.getByRole('button', { name: 'Send verification link' }).click();
  await verifyAndSignIn(page, email);
  await expect(page.getByRole('navigation')).toBeVisible();
});

test('events and participants stay linked across edits and leave the transaction intact on deletion', async ({ page }, info) => {
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  const link = (name: string) => page.getByRole('link', { name, exact: true });
  const snapshot = (name: string) => page.screenshot({ path: info.outputPath(name + '.png'), animations: 'disabled' });
  const trip = page.getByRole('button', { name: /Da Lat/ });
  await link('Account').click();
  await link('Events').click();
  await expect(page.getByText('No events yet.')).toBeVisible();
  await button('Add event').click();
  await page.getByLabel('Event name').fill('Da Lat');
  await page.getByLabel('From', { exact: true }).fill('2026-11-05');
  await page.getByLabel('To', { exact: true }).fill('2026-11-04');
  await button('Save').click();
  await expect(page.getByRole('alert')).toContainText('end date');
  await page.getByLabel('To', { exact: true }).fill('2026-11-08');
  await page.getByLabel('Note', { exact: true }).fill('Family holiday');
  await snapshot('event-form');
  await page.setViewportSize({ width: 320, height: 640 });
  for (const theme of ['dark', 'image', 'light']) {
    await page.evaluate(value => document.documentElement.dataset.theme = value, theme);
    const dialog = page.getByRole('dialog', { name: 'Add event' });
    expect(await dialog.evaluate(node => node.scrollWidth)).toBeLessThanOrEqual(320);
    await expect(button('Save')).toBeInViewport();
    await snapshot('event-form-' + theme);
  }
  await page.setViewportSize({ width: 390, height: 844 });
  await button('Save').click();
  await trip.click();
  await expect(page.getByLabel('Note', { exact: true })).toHaveValue('Family holiday');
  await page.getByLabel('Event name').fill('Da Lat trip');
  await button('Save').click();
  await expect(trip).toContainText('Da Lat trip');
  await link('Back').click();
  await link('Add transaction').click();
  await button('Debt').click();
  await button('Category').click();
  await button('Lend').click();
  await page.getByLabel('Amount', { exact: true }).fill('500');
  await button('With Someone').click();
  await page.getByLabel('Type a name').fill('Minh');
  await page.getByRole('button', { name: /Add “Minh”/ }).click();
  await button('With Minh').click();
  await page.getByLabel('Type a name').fill('mi');
  await expect(button('Minh')).toBeVisible();
  await snapshot('participant-picker');
  await button('Minh').click();
  await button('Select event').click();
  await trip.click();
  await button('Save').click();
  const row = page.locator('main a.row').filter({ hasText: 'Lend' });
  await expect(row).toContainText('Minh');
  await expect(row).toContainText('Da Lat trip');
  await page.reload();
  await row.click();
  await expect(button('With Minh')).toBeVisible();
  await expect(trip).toBeVisible();
  await link('Close').click();
  await link('Account').click();
  await link('Participants').click();
  await button('Minh').click();
  await page.getByLabel('Participant name').fill('Lan');
  await button('Save').click();
  await expect(button('Lan')).toBeVisible();
  await snapshot('participants');
  await button('Lan').click();
  await button('Delete participant').click();
  await expect(page.getByText('1 transaction · Leather Wallet', { exact: true })).toBeVisible();
  await button('Delete').click();
  await expect(page.getByText('No saved participants.')).toBeVisible();
  await link('Back').click();
  await link('Events').click();
  await expect(trip).toContainText('−500 ₫');
  await snapshot('events');
  await trip.click();
  await button('Delete event').click();
  await expect(page.getByText('1 transaction · Leather Wallet', { exact: true })).toBeVisible();
  await button('Delete').click();
  await expect(page.getByText('No events yet.')).toBeVisible();
  await link('Back').click();
  await link('Transactions').click();
  await expect(row).toContainText('Someone');
  await expect(row).not.toContainText('Da Lat');
  await expect(page.locator('.balance')).toHaveText('−500 ₫');
});

test('contact selection requests only a name and reuses a matching participant', async ({ page }) => {
  await page.evaluate(() => {
    Object.defineProperty(navigator, 'contacts', {
      value: {
        select: async (fields: string[], options: { multiple: boolean }) => {
          if (fields.join(',') !== 'name' || options.multiple) throw Error('Unexpected contact request');
          return [{ name: ['  Lan  '] }];
        },
      },
    });
  });
  await page.getByRole('navigation').getByRole('link', { name: 'Add transaction' }).click();
  const withPerson = page.getByRole('button', { name: /^With/ });
  for (let i = 0; i < 2; i++) {
    await withPerson.click();
    await page.getByRole('button', { name: /Pick from contacts/ }).click();
    await expect(withPerson).toContainText('Lan');
  }
  await withPerson.click();
  await expect(page.getByRole('button', { name: 'Lan', exact: true })).toHaveCount(1);
});
