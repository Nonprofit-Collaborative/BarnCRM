// Advanced Reporting journey: the first dashboard on the home opens, runs its widgets and comes
// back. Nothing is saved.

const { test, expect, skipUnlessInOrg } = require('../fixtures');

const APP = 'BarnCRM';

test('Advanced Reporting: open and run a dashboard', async ({ sf, org }, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Advanced_Reporting');

  await sf.open(APP, '/n/Advanced_Reporting');
  const main = sf.main();
  const card = main.locator('[data-id="template"]').first();
  test.skip(
    (await main.locator('[data-id="templates"]').count()) === 0,
    'No dashboard applies: no module with one is installed'
  );
  const title = (await card.locator('.template__title').textContent()).trim();
  await card.click();

  const dashboard = main.locator(sf.names.tag('c-reporting-dashboard [data-id="dashboard"]'));
  await expect(dashboard).toBeVisible();
  await expect(dashboard.locator('h2[data-id="heading"]')).toHaveText(title);
  await expect(dashboard.locator('[data-id="widget"]').first()).toBeVisible({ timeout: 60_000 });
  await sf.expectHealthy(testInfo);

  await dashboard.locator('[data-id="back"]').click();
  await expect(main.locator('[data-id="templates"]')).toBeVisible();
});
