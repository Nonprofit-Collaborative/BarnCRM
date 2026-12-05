// Memberships journey: a current membership renewed by hand from its panel.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { openRecord, today, waitFor } = require('../lib/workflow');

const APP = 'BarnCRM_Members_Partners';

test('Memberships: renew a membership by hand', async ({ sf, org, api, data }, testInfo) => {
  skipUnlessInOrg(org, APP, 'Membership_Term__c');
  const marker = data.marker;
  data.sweepPeople(marker);
  const level = data.create('Membership_Level__c', {
    Name: marker,
    Dues__c: 50,
    Term_Months__c: 12,
    Active__c: true
  });
  data.sweep('membership terms', `SELECT Id FROM Membership_Term__c WHERE Level__c = '${level}'`);
  const member = api.create('Contact', { FirstName: 'Mo', LastName: marker });
  const term = api.create('Membership_Term__c', {
    Contact__c: member,
    Level__c: level,
    Start_Date__c: today(-350),
    End_Date__c: today(15),
    Status__c: 'Current',
    Dues__c: 50
  });

  await openRecord(sf, APP, term);
  const main = sf.main();
  const renew = main.locator('[data-id="renew"]').getByRole('button');
  await expect(renew).toBeEnabled();
  await renew.click();

  // A new term follows the old one, starting the day after it ends, and Renew opens it.
  const next = await waitFor(
    () =>
      api.one(
        `SELECT Id, Status__c, Start_Date__c FROM Membership_Term__c WHERE Previous_Term__c = '${term}'`
      ),
    { timeout: 60_000, message: 'the renewed term' }
  );
  expect(api.get(next, 'Start_Date__c')).toBe(today(16));
  await sf.page.waitForURL(new RegExp(next.Id.slice(0, 15)), { timeout: 60_000 });
  await sf.expectHealthy(testInfo);
});
