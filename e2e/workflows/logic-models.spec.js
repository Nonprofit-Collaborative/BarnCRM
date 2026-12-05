// Logic Models journey: a part added to a model's first column (Inputs) in the Logic Model
// Builder, and still there after a reload. An org holds one logic model, so the test uses the
// one there (made only when there is none) and deletes just the part it added.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { openRecord } = require('../lib/workflow');

const APP = 'BarnCRM';

test('Logic Models: add a part to a model in the builder', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, APP, 'Logic_Model__c');
  const marker = data.marker;
  const existing = api.one('SELECT Id FROM Logic_Model__c ORDER BY CreatedDate LIMIT 1');
  const model = existing ? existing.Id : data.create('Logic_Model__c', { Name: marker });
  data.sweep(
    'the part this test added',
    `SELECT Id FROM Logic_Model_Element__c WHERE Logic_Model__c = '${model}' AND Name = '${marker}'`
  );

  await openRecord(sf, APP, model);
  const main = sf.main();
  await main.locator('[data-id="add"]').first().getByRole('button').click();
  const form = main.locator('[data-id="add-form"]');
  await form.locator('[data-id="draft-name"] input').fill(marker);
  await form.locator('[data-id="add-save"]').getByRole('button').click();
  await expect(main.locator('[data-id="part"]').filter({ hasText: marker })).toHaveCount(1, {
    timeout: 60_000
  });

  // Saved: the part is there after the page is opened again.
  await openRecord(sf, APP, model);
  const part = sf.main().locator('[data-id="part"]').filter({ hasText: marker });
  await expect(part).toHaveCount(1);
  const parts = api.query(
    `SELECT Name FROM Logic_Model_Element__c WHERE Logic_Model__c = '${model}' AND Name = '${marker}'`
  );
  expect(parts).toHaveLength(1);
  await sf.expectHealthy(testInfo);
});
