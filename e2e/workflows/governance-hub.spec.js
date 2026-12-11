// Governance Hub journey: a draft policy published from its Library Document panel.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { openRecord, waitFor } = require('../lib/workflow');

const APP = 'BarnCRM_Members_Partners';

test('Governance Hub: publish a policy document', async ({ sf, org, api, data }, testInfo) => {
  skipUnlessInOrg(org, APP, 'Library_Document__c');
  const marker = data.marker;
  const document = data.create('Library_Document__c', {
    Name: marker,
    Type__c: 'Policy',
    Status__c: 'Draft',
    Version__c: 0
  });
  data.sweep(
    'acknowledgment requests',
    `SELECT Id FROM Policy_Acknowledgment__c WHERE Document__c = '${document}'`,
    { optional: true }
  );

  await openRecord(sf, APP, document);
  await sf.main().locator('[data-id="publish"]').getByRole('button').click();

  const published = await waitFor(
    () => {
      const row = api.one(
        `SELECT Status__c, Version__c, Effective_Date__c FROM Library_Document__c WHERE Id = '${document}'`
      );
      return api.get(row, 'Status__c') === 'Active' ? row : null;
    },
    { timeout: 60_000, message: 'the document to be Active' }
  );
  expect(api.get(published, 'Version__c')).toBe(1);
  expect(api.get(published, 'Effective_Date__c')).toBeTruthy();
  await sf.expectHealthy(testInfo);
});
