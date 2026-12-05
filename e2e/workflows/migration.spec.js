// Migration journey: the Migration Assistant lists a kit for each app it found to move from,
// and a kit opens on its steps in order. An org with none of those apps (a scratch org without
// NPSP, DLRS or Nonprofit Cloud) shows no kits, and BarnCRM Settings, Integrations offers no
// Start Migration button. Opening a kit changes nothing; no step is run.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, openSettings } = require('../lib/workflow');

test('Migration: the Migration Assistant lists the kits this org can use', async ({
  sf,
  org
}, testInfo) => {
  skipUnlessInOrg(org, ADMIN_APP, 'Migration_Assistant');
  await sf.open(ADMIN_APP, '/n/Migration_Assistant');
  const main = sf.main();
  const kits = main.locator('[data-id="start-kit"]');
  const none = main.locator('[data-id="no-kits"]');
  await expect(kits.first().or(none)).toBeVisible();

  if (await none.isVisible()) {
    // Nothing to move from: no kit anywhere, and none offered from Integrations.
    await openSettings(sf, 'Integrations');
    await sf.waitLoaded();
    await expect(sf.main().getByRole('button', { name: 'Start Migration' })).toHaveCount(0);
  } else {
    const label = (await main.locator('[data-id="kit-label"]').first().innerText()).trim();
    await kits.first().getByRole('button').click();
    const assistant = main.locator('[data-id="assistant"]');
    await expect(assistant.locator('[data-id="steps-heading"]')).toBeVisible({ timeout: 60_000 });
    await expect(assistant.locator('[data-id="step-label"]').first()).toBeVisible();
    await expect(assistant.locator('[data-id="title"]')).toContainText(label);
    await assistant.locator('[data-id="back"]').getByRole('button').click();
    await expect(kits.first()).toBeVisible();
  }
  await sf.expectHealthy(testInfo);
});
