// Address Verification journey, with no lookup: Address Verification Setup shows each
// provider and that it is not connected, Verify Waiting Addresses is unavailable, and an address
// saved on a household waits as Unverified. With no provider connected nothing calls Smarty or
// Google; if one is connected the test skips rather than make a live lookup.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, openRecord } = require('../lib/workflow');

test('Address Verification: an address saved with no provider connected waits as Unverified', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, ADMIN_APP, 'Address_Verification_Setup');
  await sf.open(ADMIN_APP, '/n/Address_Verification_Setup');
  const main = sf.main();
  await expect(main.locator('[data-id="provider"]')).toBeVisible();
  test.skip(
    (await main.getByRole('button', { name: 'Disconnect' }).count()) > 0,
    'a provider is connected: saving an address would make a live lookup'
  );
  await expect(main.getByText('Not connected', { exact: true })).toHaveCount(2);
  await expect(main.locator('[data-id="verify"]').getByRole('button')).toBeDisabled();

  const marker = data.marker;
  data.sweepPeople(marker);
  const person = api.create('Contact', { FirstName: 'Al', LastName: marker });
  const household = api.one(`SELECT AccountId FROM Contact WHERE Id = '${person}'`).AccountId;
  test.skip(!household, 'households are not made for new people in this org');
  data.sweep('addresses', `SELECT Id FROM Address__c WHERE Account__c = '${household}'`);
  const address = api.create('Address__c', {
    Account__c: household,
    Street__c: '1 Zztest Way',
    City__c: 'Springfield',
    State__c: 'IL',
    Postal_Code__c: '62701'
  });

  expect(
    api.get(
      api.one(`SELECT Verification_Status__c FROM Address__c WHERE Id = '${address}'`),
      'Verification_Status__c'
    )
  ).toBe('Unverified');
  await openRecord(sf, 'BarnCRM', address);
  await expect(sf.main().getByText('Unverified', { exact: true }).first()).toBeVisible();
  await sf.expectHealthy(testInfo);
});
