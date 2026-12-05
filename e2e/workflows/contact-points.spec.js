// Contact Point Sync journey: the Contact Point Sync page shows what is copied, and a person
// saved with an email on the Contacts tab gets a matching Contact Point Email on their Individual.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, newRecord, waitFor } = require('../lib/workflow');

test('Contact Point Sync: a saved email is copied to a Contact Point Email', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Contact_Point_Sync');
  const marker = data.marker;
  const email = `${marker.toLowerCase()}@example.org`;
  const made = { individual: null, points: [] };
  // Run last: the Individual once its person and contact points are gone.
  data.step('individual', () => api.remove([made.individual]));
  data.sweepPeople(marker);
  data.step('contact points', () => api.remove(made.points));
  data.sweep(
    'contact point links',
    `SELECT Id FROM Contact_Point_Link__c WHERE Contact__r.LastName = '${marker}'`
  );

  await sf.open(ADMIN_APP, '/n/Contact_Point_Sync');
  const main = sf.main();
  await expect(main.locator('[data-id="kinds"] li')).toHaveCount(3);
  await expect(main.locator('[data-id="counts"]')).toBeVisible();

  const person = await newRecord(sf, 'BarnCRM', 'Contact', {
    'First Name': 'Cam',
    'Last Name': marker,
    Email: email
  });

  const links = await waitFor(
    () => {
      const rows = api.query(
        `SELECT Id, Contact_Point_Id__c, Kind__c FROM Contact_Point_Link__c WHERE Contact__c = '${person}'`
      );
      return rows.length ? rows : null;
    },
    { timeout: 120_000, message: 'the contact point links for the new person' }
  );
  made.points = links.map((row) => api.get(row, 'Contact_Point_Id__c'));
  made.individual = api.one(`SELECT IndividualId FROM Contact WHERE Id = '${person}'`).IndividualId;
  expect(made.individual, 'the person has an Individual').toBeTruthy();

  const emails = api.query(
    `SELECT EmailAddress, ParentId FROM ContactPointEmail WHERE ParentId = '${made.individual}'`
  );
  expect(emails.map((row) => row.EmailAddress)).toContain(email);
  await sf.expectHealthy(testInfo);
});
