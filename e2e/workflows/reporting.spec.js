// Advanced Reporting journey: a list report on people built, run and saved, then found on the
// Reports tab. A saved report is a file; the test deletes it afterwards.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { choose } = require('../lib/workflow');

const APP = 'BarnCRM';

test('Advanced Reporting: build, run and save a report', async ({ sf, org, data }, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Advanced_Reporting');
  const marker = data.marker;
  data.sweep('saved report file', `SELECT Id FROM ContentDocument WHERE Title = '${marker}'`);

  await sf.open(APP, '/n/Advanced_Reporting');
  const main = sf.main();
  await main.locator('[data-id="new-report"] button').click();
  const builder = main.locator(sf.names.tag('c-reporting-builder [data-id="builder"]'));
  await expect(builder).toBeVisible();

  await builder.locator('[data-id="title"] input').fill(marker);
  await choose(builder.locator('[data-id="object"]'), /^Contact\b/);
  // A list report needs a column before Run is offered.
  await choose(builder.locator('[data-id="add-column"]'), /^Last Name$/);
  await expect(builder.locator('[data-id="run"]').getByRole('button')).toBeEnabled();
  await builder.locator('[data-id="run"]').getByRole('button').click();
  await expect(builder.locator('[data-id="preview"]')).toBeVisible({ timeout: 60_000 });

  await builder.locator('[data-id="save"]').getByRole('button').click();
  // The notice component and its inner status line both carry data-id="notice".
  await expect(
    builder
      .locator('[data-id="notice"]')
      .filter({ hasText: `Saved ${marker}` })
      .first()
  ).toBeVisible({ timeout: 60_000 });

  // Back on Advanced Reporting home, the Reports tab lists it.
  await sf.open(APP, '/n/Advanced_Reporting');
  await sf.main().getByRole('tab', { name: 'Reports' }).click();
  await expect(sf.main().getByText(marker).first()).toBeVisible();
  await sf.expectHealthy(testInfo);
});
