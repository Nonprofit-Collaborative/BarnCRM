// Mirror journeys (the Salesforce-object mirrors in Giving): Campaign Sync copies an appeal to a
// Campaign, and the Opportunity mirror copies a gift to an Opportunity. Each test switches its
// feature on in BarnCRM Settings, Fundraising, and puts the setting back at the end. Gift
// Transaction Mirror needs Nonprofit Cloud and is not tested here.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, today, useSetting, waitFor } = require('../lib/workflow');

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
  skipUnlessInOrg(org, ADMIN_APP, 'Campaign_Sync');
  const marker = data.marker;
  await useSetting(sf, data, 'Fundraising', 'Copy appeals to campaigns', true);

  await sf.open(ADMIN_APP, '/n/Campaign_Sync');
  const main = sf.main();
  await skipIfUnavailable(main);
  await expect(main.locator('[data-id="on"]')).toBeVisible();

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
  skipUnlessInOrg(org, ADMIN_APP, 'Opportunity_Mirror');
  const marker = data.marker;
  await useSetting(sf, data, 'Fundraising', 'Opportunity mirror direction', {
    option: 'Gifts to Opportunities'
  });

  await sf.open(ADMIN_APP, '/n/Opportunity_Mirror');
  const main = sf.main();
  await skipIfUnavailable(main);
  await expect(main.locator('[data-id="direction"]')).toContainText('Gifts to Opportunities');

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
