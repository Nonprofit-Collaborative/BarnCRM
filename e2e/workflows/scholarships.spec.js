// Scholarships and Outbound Grants journey: a new award program started from Scholarships Home.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { fillNewForm } = require('../lib/workflow');

const APP = 'BarnCRM';

test('Scholarships: start a new award program from Scholarships Home', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, APP, 'Scholarships');
  const marker = data.marker;
  data.sweep('award program', `SELECT Id FROM Award_Program__c WHERE Name = '${marker}'`);

  await sf.open(APP, '/n/Scholarships');
  await sf.main().getByRole('button', { name: 'New Award Program' }).first().click();
  const id = await fillNewForm(sf, { 'Program Name': marker });

  const program = api.one(`SELECT Id, Type__c FROM Award_Program__c WHERE Name = '${marker}'`);
  expect(program, 'the award program is saved').toBeTruthy();
  expect(program.Id.slice(0, 15)).toBe(id.slice(0, 15));
  expect(api.get(program, 'Type__c')).toBe('Scholarship');
  await sf.waitLoaded();
  // The new program's own page: its name is the page heading.
  await expect(sf.main().getByRole('heading', { name: marker, exact: true })).toBeVisible();
  await sf.expectHealthy(testInfo);
});
