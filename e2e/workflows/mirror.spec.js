// Mirror journeys (the Salesforce-object mirrors in Giving): Campaign Sync copies an appeal to a
// Campaign, and the Opportunity mirror copies a gift to an Opportunity. Each test switches its
// feature on in BarnCRM Settings, Fundraising, and puts the setting back at the end. Gift
// Transaction Mirror needs Nonprofit Cloud and is not tested here.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, today, useSetting, waitFor } = require('../lib/workflow');

/** The Fundraising Settings section that holds the sync tools. */
const CONNECTIONS = 'connections';

/**
 * One tool in the Connections section of Fundraising Settings. The page shows a tool only where
 * it applies, so the test skips when this org or user has no such tool.
 */
async function connectionTool(main, id, name) {
  await main
    .locator('lightning-tabset, [data-id="no-access"]')
    .first()
    .waitFor({ state: 'attached', timeout: 60_000 });
  const tool = main.locator(`[data-id="${id}"]`);
  await tool.waitFor({ state: 'attached', timeout: 10_000 }).catch(() => {});
  test.skip((await tool.count()) === 0, `${name} does not apply in this org or for this user`);
  return tool;
}

/** Skips when the mirror page says this org or user cannot use it, naming why. */
async function skipIfUnavailable(main) {
  for (const [id, reason] of [
    ['unavailable', 'the Salesforce object is not available in this org'],
    [
      'no-access',
      'the running user has no access to the Salesforce object (Marketing User for Campaigns)'
    ],
    ['not-ready', 'the mirror says it is not ready in this org']
  ]) {
    test.skip(await main.locator(`[data-id="${id}"]`).isVisible(), `${reason}`);
  }
}

test('Mirror: Campaign Sync copies a new appeal to a Campaign', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Fundraising_Settings');
  const marker = data.marker;
  await useSetting(sf, data, 'Fundraising', 'Keep a Campaign for every appeal', true);

  await sf.open(ADMIN_APP, `/n/Fundraising_Settings?c__panel=${CONNECTIONS}`);
  const tool = await connectionTool(sf.main(), 'campaign-sync', 'Campaign Sync');
  await skipIfUnavailable(tool);
  await expect(tool.locator('[data-id="on"]')).toBeVisible();

  const appeal = data.create('Appeal__c', { Name: marker, Active__c: true });
  data.sweep('campaign', `SELECT Id FROM Campaign WHERE Name = '${marker}'`);
  const campaignId = await waitFor(
    () =>
      api.get(
        api.one(`SELECT Campaign_Id__c FROM Appeal__c WHERE Id = '${appeal}'`),
        'Campaign_Id__c'
      ),
    { timeout: 120_000, message: 'the appeal to get its Campaign' }
  );
  const campaign = api.one(`SELECT Name FROM Campaign WHERE Id = '${campaignId}'`);
  expect(campaign && campaign.Name).toBe(marker);
  await sf.expectHealthy(testInfo);
});

test('Mirror: the Opportunity mirror copies a new gift to an Opportunity', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Fundraising_Settings');
  const marker = data.marker;
  await useSetting(sf, data, 'Fundraising', 'Opportunity sync direction', {
    option: 'Copy each gift to an Opportunity'
  });

  await sf.open(ADMIN_APP, `/n/Fundraising_Settings?c__panel=${CONNECTIONS}`);
  const tool = await connectionTool(sf.main(), 'opportunity-sync', 'Opportunity Sync');
  await skipIfUnavailable(tool);
  await expect(tool.locator('[data-id="direction"]')).toContainText(
    'Copy each gift to an Opportunity'
  );

  data.sweepPeople(marker);
  const donor = api.create('Contact', { FirstName: 'Oli', LastName: marker });
  const gift = data.create('Gift__c', {
    Donor_Contact__c: donor,
    Amount__c: 75,
    Gift_Date__c: today(),
    Status__c: 'Received',
    Type__c: 'Check'
  });
  let opportunity = null;
  data.step('opportunity', () => api.remove([opportunity]));

  opportunity = await waitFor(
    () =>
      api.get(
        api.one(`SELECT Opportunity_Id__c FROM Gift__c WHERE Id = '${gift}'`),
        'Opportunity_Id__c'
      ),
    { timeout: 120_000, message: 'the gift to get its Opportunity' }
  );
  const row = api.one(`SELECT Amount, IsWon FROM Opportunity WHERE Id = '${opportunity}'`);
  expect(row.Amount).toBe(75);
  expect(row.IsWon).toBe(true);
  await sf.expectHealthy(testInfo);
});
