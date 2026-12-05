// Funders (Grants) journey: a grant moved along the Grant Pipeline board from its card menu.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { today, waitFor } = require('../lib/workflow');

const APP = 'BarnCRM_Funders';

test('Funders: move a grant to Applied on the Grant Pipeline', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, APP, 'Grant_Pipeline');
  const marker = data.marker;
  const organization = api.recordTypeId('Account', 'BarnCRM_Organization');
  const funder = data.create('Account', {
    Name: `${marker} Foundation`,
    ...(organization ? { RecordTypeId: organization } : {})
  });
  const grant = data.create('Grant__c', {
    Name: marker,
    Funder__c: funder,
    Stage__c: 'Prospect',
    Amount_Requested__c: 5000,
    Application_Deadline__c: today(30)
  });

  await sf.open(APP, '/n/Grant_Pipeline');
  const main = sf.main();
  const card = main.locator('li[data-card]').filter({ hasText: marker });
  await expect(card).toHaveCount(1);
  await card.locator('lightning-button-menu').getByRole('button').click();
  await card.getByRole('menuitem', { name: 'Move to Applied' }).click();
  // The toast's title: toasts show above the page, outside its main region.
  await expect(sf.page.getByText('Moved to Applied.', { exact: true }).first()).toBeVisible();

  const stage = await waitFor(
    () => {
      const value = api.get(
        api.one(`SELECT Stage__c FROM Grant__c WHERE Id = '${grant}'`),
        'Stage__c'
      );
      return value === 'Applied' ? value : null;
    },
    { timeout: 30_000, message: 'the grant to be Applied' }
  );
  expect(stage).toBe('Applied');
  await sf.expectHealthy(testInfo);
});
