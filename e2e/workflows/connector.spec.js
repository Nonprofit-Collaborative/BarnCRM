// BarnCRM Integration Builder journey: a Bearer Token connection created on Integration Builder, then
// deleted. Its base URL is on the reserved .invalid domain and its callouts stay off (they are
// turned on only in Setup), and the test never presses Check: nothing leaves the org.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, choose, confirmDialog } = require('../lib/workflow');

/** Integration Builder's Connections tab (the page opens on Recipes, which has its own New). */
async function openConnections(sf) {
  await sf.open(ADMIN_APP, '/n/Integration_Builder');
  await sf.main().getByRole('tab', { name: 'Connections', exact: true }).click();
  const panel = sf.main().getByRole('tabpanel', { name: 'Connections', exact: true });
  await expect(panel).toBeVisible();
  return panel;
}

test('Connector: create a connection and delete it', async ({ sf, org, data }, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Integration_Builder');
  const marker = data.marker;
  let deleted = false;
  data.restore(`delete connection ${marker} on Integration Builder`, async () => {
    if (deleted) {
      return;
    }
    const row = (await openConnections(sf))
      .locator('li')
      .filter({ has: sf.page.getByRole('heading', { name: marker }) });
    if (await row.count()) {
      await row.getByRole('button', { name: 'Delete', exact: true }).click();
      await confirmDialog(sf.page, 'Delete');
      await expect(row).toHaveCount(0, { timeout: 60_000 });
    }
  });

  const main = await openConnections(sf);
  await main.locator('[data-id="new"]').getByRole('button').click();
  const form = main.locator('[data-id="form"]');
  await form.locator('[data-id="label"] input').fill(marker);
  await choose(form.locator('[data-id="kind"]'), /Bearer Token/);
  await form.locator('[data-id="base-url"] input').fill('https://barncrm-e2e.example.invalid');
  await form.locator('[data-id="secret"] input').fill('e2e-placeholder-key');
  await form.locator('[data-id="save"]').getByRole('button').click();

  await expect(main.getByText(/^Connection created/).first()).toBeVisible({ timeout: 120_000 });
  const row = main.locator('li').filter({ has: sf.page.getByRole('heading', { name: marker }) });
  await expect(row).toHaveCount(1);
  await expect(row).toContainText(/Bearer Token/);

  await row.getByRole('button', { name: 'Delete', exact: true }).click();
  await confirmDialog(sf.page, 'Delete');
  await expect(main.getByText('Connection deleted.').first()).toBeVisible({ timeout: 120_000 });
  await expect(row).toHaveCount(0);
  deleted = true;
  await sf.expectHealthy(testInfo);
});
