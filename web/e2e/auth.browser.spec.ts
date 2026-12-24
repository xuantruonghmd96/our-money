import { expect, test } from './mock-api';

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

test('signup validates email and an invalid link offers another verification email', async ({ page, api }) => {
  const email = 'browser@example.com';
  api.handle('POST /auth/signup', async route => {
    expect(route.request().postDataJSON()).toEqual({ email });
    await route.fulfill({ status: 204 });
  });
  api.handle('POST /auth/verify-email/preview', route => route.fulfill({ status: 400 }));
  api.handle('POST /auth/resend-verification', async route => {
    expect(route.request().postDataJSON()).toEqual({ email });
    await route.fulfill({ status: 204 });
  });
  await page.goto('/signup');
  const send = page.getByRole('button', { name: 'Send verification link' });
  await send.click();
  await expect(page.getByText('Enter a valid email address.')).toBeVisible();
  await expect(page.locator('input[type=password]')).toHaveCount(0);
  await page.getByLabel('Email address').fill(email);
  await send.click();
  await expect(page.getByRole('heading', { name: 'Check your email' })).toBeVisible();

  await page.goto('/verify-email#token=invalid');
  await expect(page.getByRole('alert')).toContainText('invalid');
  await expect(page.locator('input[type=password]')).toHaveCount(0);
  await page.getByRole('link', { name: 'Resend verification email' }).click();
  await page.getByLabel('Email address').fill(email);
  await page.getByRole('button', { name: 'Resend verification email' }).click();
  await expect(page.getByRole('status')).toBeVisible();
});

test('recovery controls fit a narrow screen across all three themes', async ({ page }) => {
  await page.setViewportSize({ width: 320, height: 640 });
  await page.goto('/forgot-password');
  const heading = page.getByRole('heading', { name: 'Forgot password?' });
  await expect(heading).toBeVisible();
  await page.evaluate(() => document.fonts.ready);
  for (const theme of ['light', 'dark', 'image']) {
    await page.evaluate(value => document.documentElement.dataset.theme = value, theme);
    await expect(page.getByRole('button', { name: 'Send reset link' })).toBeInViewport();
    expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320);
  }
});
