import { test, expect } from '@playwright/test';

test.describe('Shady Meadows B&B — High-Value Automated Checks', () => {
  test('TC-10: Guest can submit the public Contact form and see confirmation', async ({ page }) => {
    const guestName = `Test Guest ${Date.now()}`;
    await page.goto('/');

    await page.getByTestId('ContactName').fill(guestName);
    await page.getByTestId('ContactEmail').fill('testguest@example.com');
    await page.getByTestId('ContactPhone').fill('01234567890');
    await page.getByTestId('ContactSubject').fill('Booking Question');
    await page.getByTestId('ContactDescription').fill('Testing automated contact submission with valid length.');

    const responsePromise = page.waitForResponse(
      (res) => res.url().includes('/ui-api/message') && res.request().method() === 'POST'
    );
    await page.getByRole('button', { name: 'Submit' }).click();
    const res = await responsePromise;
    expect(res.status()).toBe(200);

    await expect(page.getByText(`Thanks for getting in touch ${guestName}`)).toBeVisible();
  });

  test('TC-12: Reservation Price Summary calculates nights plus cleaning and service fees', async ({ page }) => {
    await page.goto('/reservation/1?checkin=2026-12-10&checkout=2026-12-12');

    await expect(page.getByRole('heading', { name: 'Price Summary' })).toBeVisible();
    await expect(page.getByText('£100 x 2 nights', { exact: true })).toBeVisible();
    await expect(page.getByText('£200', { exact: true })).toBeVisible();
    await expect(page.getByText('Cleaning fee', { exact: true })).toBeVisible();
    await expect(page.getByText('£25', { exact: true })).toBeVisible();
    await expect(page.getByText('Service fee', { exact: true })).toBeVisible();
    await expect(page.getByText('£15', { exact: true })).toBeVisible();
    await expect(page.getByText('£240', { exact: true })).toBeVisible();
  });

  test('TC-16: Admin can log in using environment credentials and view Rooms', async ({ page }) => {
    const username = process.env.ADMIN_USERNAME;
    const password = process.env.ADMIN_PASSWORD;
    test.skip(!username || !password, 'Set ADMIN_USERNAME and ADMIN_PASSWORD environment variables to run admin login test.');

    await page.goto('/admin');
    await page.getByRole('textbox', { name: 'Username' }).fill(username!);
    await page.getByRole('textbox', { name: 'Password' }).fill(password!);

    const loginPromise = page.waitForResponse(
      (res) => res.url().includes('/ui-api/auth/login') && res.request().method() === 'POST'
    );
    await page.getByRole('button', { name: 'Login' }).click();
    const loginRes = await loginPromise;
    expect(loginRes.status()).toBe(200);

    await expect(page).toHaveURL(/\/admin\/rooms/);
    await expect(page.getByRole('link', { name: 'Rooms' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Create' })).toBeVisible();
  });
});
