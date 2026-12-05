// Component Builder (LWC Builder) journey: a new component for Contact with one section, saved
// as version 1.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { waitFor } = require('../lib/workflow');

const APP = 'BarnCRM';

test('LWC Builder: build a component and save it', async ({ sf, org, api, data }, testInfo) => {
  skipUnlessInOrg(org, APP, 'LWC_Builder');
  const marker = data.marker;
  data.sweep('built component', `SELECT Id FROM Built_Component__c WHERE Name = '${marker}'`);

  await sf.open(APP, '/n/LWC_Builder');
  const main = sf.main();
  await main.locator('[data-id="new"]').getByRole('button').click();
  await main.locator('[data-id="name"] input').fill(marker);
  const key = main.locator('[data-id="key"] input');
  if (!(await key.inputValue())) {
    await key.fill(marker);
  }
  await main.locator('[data-id="object"] input').fill('Contact');
  await main.locator('[data-id="add-section"]').getByRole('button').click();
  await expect(main.locator('[data-id="section"]')).toHaveCount(1);
  await main.locator('[data-id="save"]').getByRole('button').click();

  const component = await waitFor(
    () =>
      api.one(
        `SELECT Key__c, Object_Name__c, Version__c FROM Built_Component__c WHERE Name = '${marker}'`
      ),
    { timeout: 60_000, message: 'the saved component' }
  );
  expect(api.get(component, 'Object_Name__c')).toBe('Contact');
  expect(api.get(component, 'Version__c')).toBe(1);
  await expect(main.locator('[data-id="problems"]')).toHaveCount(0);
  await sf.expectHealthy(testInfo);
});
