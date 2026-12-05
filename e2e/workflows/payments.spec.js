// Payments journey, with no processor call: Payments Setup shows Test mode, and payment
// processing is scheduled from it if it is not already. Nothing here reaches Stripe or PayPal;
// a scratch org holds no processor key.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP } = require('../lib/workflow');

test('Payments: Payments Setup is in Test mode and processing is scheduled', async ({
  sf,
  org
}, testInfo) => {
  skipUnlessInOrg(org, ADMIN_APP, 'Payments_Setup');
  await sf.open(ADMIN_APP, '/n/Payments_Setup');
  const main = sf.main();
  await expect(main.locator('[data-id="mode"]')).toContainText(/Test/);

  // The scheduled processing is part of a working setup, so it is left in place afterwards.
  const notScheduled = main.locator('[data-id="not-scheduled"]');
  if (await notScheduled.isVisible()) {
    await main.locator('[data-id="schedule"]').getByRole('button').click();
  }
  await expect(main.locator('[data-id="scheduled"]')).toBeVisible({ timeout: 60_000 });
  await expect(notScheduled).toHaveCount(0);
  await sf.expectHealthy(testInfo);
});
