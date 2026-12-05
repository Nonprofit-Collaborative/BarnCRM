// Org Optimizer journeys: a Health Check run from the Health Check section, and its report; and
// Field Utilization's counts for Contacts, counted and saved. A run reads the org and stores its
// result; it changes no record and no setting. The saved counts are deleted after the test.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, choose, sinceNow } = require('../lib/workflow');

test('Org Optimizer: count Field Utilization for Contacts and save the counts', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Data_Hygiene');
  const since = sinceNow();
  data.sweep(
    'Contact counts saved by this test',
    `SELECT Id FROM Field_Utilization_Snapshot__c WHERE Object_Name__c = 'Contact' AND CreatedDate >= ${since}`
  );
  // A new org may hold no people, and there is nothing to count then: the test adds one.
  data.sweepPeople(data.marker);
  api.create('Contact', { FirstName: 'Fay', LastName: data.marker });

  await sf.open(ADMIN_APP, '/n/Data_Hygiene?c__section=fieldUtilization');
  const panel = sf.main().locator(sf.names.tag('c-field-utilization'));
  await choose(panel.locator('[data-id="object"]'), /^Contact$/);
  // Choosing the object counts its fields; Save is ready once counting is done.
  const save = panel.locator('[data-id="save"]').getByRole('button');
  await expect(save).toBeEnabled({ timeout: 240_000 });
  await save.click();
  // The notice (c-barn-notice) holds a box with the same data-id: the outer one is first.
  const notice = panel.locator('[data-id="notice"]').first();
  await expect(notice).toContainText(/Saved [1-9]\d* counts\./, { timeout: 60_000 });

  const saved = api.query(
    `SELECT Field_Name__c FROM Field_Utilization_Snapshot__c WHERE Object_Name__c = 'Contact' AND CreatedDate >= ${since}`
  );
  expect(saved.length, 'the counts are saved as snapshots').toBeGreaterThan(0);
  await sf.expectHealthy(testInfo);
});

test('Org Optimizer: run Health Check and read its findings', async ({ sf, org }, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Data_Hygiene');
  await sf.open(ADMIN_APP, '/n/Data_Hygiene?c__section=healthCheck');
  const main = sf.main();
  const panel = main.locator(sf.names.tag('c-health-check-panel'));
  const runFirst = main.locator('[data-id="run-health-check"]');
  const runAgain = panel.locator('[data-id="rerun"]');
  await expect(runFirst.or(runAgain).first()).toBeVisible();

  if (await runFirst.isVisible()) {
    await runFirst.getByRole('button').click();
  } else {
    await runAgain.getByRole('button').click();
  }

  // The report: findings in groups (or the no-findings line), no loading line, a new run time.
  await expect(panel.locator('[data-id="loading"]')).toHaveCount(0, { timeout: 180_000 });
  await expect(
    panel.locator('[data-id="group"]').first().or(panel.locator('[data-id="no-findings"]'))
  ).toBeVisible();
  await expect(panel.locator('[data-id="finding-title"]').first()).toBeVisible();

  // The report replaces the last-run summary while it is on screen; opened again, the page
  // shows the summary with a run time. (A run in the same minute as the one before shows the
  // same time, so the time is not compared.)
  await sf.open(ADMIN_APP, '/n/Data_Hygiene?c__section=healthCheck');
  const reopened = sf.main().locator(sf.names.tag('c-health-check-panel'));
  await expect(reopened.locator('[data-id="last-run-at"]')).toBeVisible({ timeout: 60_000 });
  await sf.expectHealthy(testInfo);
});
