// Portal Builder journey: a new portal started from Portal Builder Home. It is saved Inactive
// (the default), so nobody can sign in to it, and deleted afterwards.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, fillNewForm } = require('../lib/workflow');

test('Portal Builder: create a portal from Portal Builder Home', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, ADMIN_APP, 'Portal_Builder_Home');
  const marker = data.marker;
  data.sweep('portal', `SELECT Id FROM Portal__c WHERE Name = '${marker}'`);

  await sf.open(ADMIN_APP, '/n/Portal_Builder_Home');
  await sf.main().getByRole('button', { name: 'New Portal' }).first().click();
  const id = await fillNewForm(sf, { 'Portal Name': marker, Key: marker.toLowerCase() });

  const portal = api.one(
    `SELECT Id, Status__c, Access_Mode__c FROM Portal__c WHERE Name = '${marker}'`
  );
  expect(portal, 'the portal is saved').toBeTruthy();
  expect(portal.Id.slice(0, 15)).toBe(id.slice(0, 15));
  expect(api.get(portal, 'Status__c')).toBe('Inactive');

  // Back on Portal Builder Home, the new portal is listed.
  await sf.open(ADMIN_APP, '/n/Portal_Builder_Home');
  await expect(sf.main().locator('[data-id="row"]').filter({ hasText: marker })).toHaveCount(1);
  await sf.expectHealthy(testInfo);
});
