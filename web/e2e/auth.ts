import { expect, type Page } from '@playwright/test';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

export function emailLink(email: string, route: string, previous?: string): string {
  const dir = process.env.OUR_MONEY_E2E_MAIL!;
  for (const file of readdirSync(dir)) {
    const { address, link } = JSON.parse(readFileSync(join(dir, file), 'utf8'));
    if (address === email && link !== previous && new URL(link).pathname === route) return link;
  }
  throw Error('Missing email for ' + route);
}

export async function verifyAndSignIn(page: Page, email: string, previous?: string) {
  await expect(page.getByRole('heading', { name: 'Check your email' })).toBeVisible();
  await page.goto(emailLink(email, '/verify-email', previous));
  await expect(page.getByText(email, { exact: true })).toBeVisible();
  await expect(page).toHaveURL(/\/verify-email$/);
  await page.getByLabel('New password', { exact: true }).fill('a long test passphrase');
  await page.getByRole('button', { name: 'Finish signup' }).click();
}
