import { expect, test } from '@playwright/test';
import { randomUUID } from 'node:crypto';
import { emailLink, verifyAndSignIn } from './auth';

test('verify, restore from the cookie, sign out, reset password and sign back in', async ({ page }) => {
  const email = randomUUID() + '@example.com';
  const button = (name: string) => page.getByRole('button', { name, exact: true });
  await page.goto('/signup');
  await page.getByLabel('Email address').fill(email);
  await button('Send verification link').click();
  await verifyAndSignIn(page, email);
  await expect(page).toHaveURL(/\/transactions$/);
  await page.reload();
  await page.getByRole('link', { name: 'Account' }).click();
  await expect(page.getByText(email)).toBeVisible();
  const logout = page.waitForResponse('**/auth/logout');
  await button('Sign out').click();
  await logout;
  expect((await page.context().cookies()).some(cookie => cookie.name === 'our-money.refresh')).toBe(false);
  await page.getByRole('link', { name: 'Forgot password?' }).click();
  await page.getByLabel('Email address').fill(email);
  await button('Send reset link').click();
  await expect(page.getByRole('status')).toContainText('password reset link');
  await page.goto(emailLink(email, '/reset-password'));
  await page.getByLabel('New password', { exact: true }).fill('another long test passphrase');
  await expect(page).toHaveURL(/\/reset-password$/);
  await button('Reset password').click();
  await expect(page.getByRole('status')).toContainText('Password changed');
  await page.getByRole('link', { name: 'Sign in' }).click();
  await page.getByLabel('Email address').fill(email);
  await page.getByLabel('Password', { exact: true }).fill('another long test passphrase');
  await button('Sign in').click();
  await expect(page).toHaveURL(/\/transactions$/);
});

test('closed registration still allows Google sign-in and prompts for email proof', async ({ page }) => {
  await page.route('**/api/v1/auth/options', route => route.fulfill({
    json: { googleClientId: 'test.apps.googleusercontent.com', registrationEnabled: false },
  }));
  await page.route('https://accounts.google.com/gsi/client', route => route.fulfill({
    contentType: 'application/javascript',
    body: `
      window.google = { accounts: { id: {
        initialize(options) { this.options = options; },
        renderButton(host) {
          const button = document.createElement('button');
          button.textContent = 'Continue with Google';
          button.onclick = () => this.options.callback({ credential: 'test-id-token' });
          host.append(button);
        }
      } } };
    `,
  }));
  await page.route('**/api/v1/auth/google', route => route.fulfill({ status: 428 }));
  await page.goto('/login');
  const google = page.getByRole('button', { name: 'Continue with Google' });
  await expect(google).toBeVisible();
  await expect(page.getByRole('link', { name: 'Create account' })).toHaveCount(0);
  const request = page.waitForRequest('**/api/v1/auth/google');
  await google.click();
  expect((await request).postDataJSON()).toEqual({ idToken: 'test-id-token' });
  await expect(page.getByRole('status')).toContainText('follow the link');
  await page.goto('/login#proof=mail-proof');
  await expect(page.getByText('Choose the same Google account to confirm your email.')).toBeVisible();
  const retry = page.waitForRequest('**/api/v1/auth/google');
  await google.click();
  expect((await retry).postDataJSON()).toEqual({ idToken: 'test-id-token', emailProof: 'mail-proof' });
});

test('signup only requests email and an invalid link offers another verification email', async ({ page }) => {
  const email = randomUUID() + '@example.com';
  await page.goto('/signup');
  await page.getByLabel('Email address').fill(email);
  await expect(page.locator('input[type=password]')).toHaveCount(0);
  const request = page.waitForRequest('**/api/v1/auth/signup');
  await page.getByRole('button', { name: 'Send verification link' }).click();
  expect((await request).postDataJSON()).toEqual({ email });
  await expect(page.getByRole('heading', { name: 'Check your email' })).toBeVisible();
  const first = emailLink(email, '/verify-email');
  await page.goto('/verify-email#token=invalid');
  await expect(page.getByRole('alert')).toContainText('invalid');
  await expect(page.locator('input[type=password]')).toHaveCount(0);
  await page.getByRole('link', { name: 'Resend verification email' }).click();
  await page.getByLabel('Email address').fill(email);
  await page.getByRole('button', { name: 'Resend verification email' }).click();
  await verifyAndSignIn(page, email, first);
  await expect(page).toHaveURL(/\/transactions$/);
});

test('recovery controls fit a narrow screen across all three themes', async ({ page }, info) => {
  await page.setViewportSize({ width: 320, height: 640 });
  await page.goto('/forgot-password');
  const heading = page.getByRole('heading', { name: 'Forgot password?' });
  await expect(heading).toBeVisible();
  await page.evaluate(() => document.fonts.ready);
  for (const theme of ['light', 'dark', 'image']) {
    await page.evaluate(value => document.documentElement.dataset.theme = value, theme);
    await expect(page.getByRole('button', { name: 'Send reset link' })).toBeInViewport();
    expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320);
    await page.screenshot({ path: info.outputPath('recovery-' + theme + '.png'), fullPage: true });
  }
});
