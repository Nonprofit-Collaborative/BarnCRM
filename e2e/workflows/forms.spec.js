// Forms journey: a simple draft form published from the Form Builder, then filled in and sent
// from the form's Fill In tab, which writes the person. The public form page is not used: it
// needs a Salesforce Site, which a scratch org does not have by default.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, openRecord, openRecordTab, waitFor } = require('../lib/workflow');

/** One step asking a person's name and email, written to a person matched by email. */
function definition() {
  const field = (key, label, type, required, target) => ({
    key,
    label,
    type,
    required,
    target: { record: 'person', field: target }
  });
  return {
    schemaVersion: 1,
    steps: [
      {
        key: 'you',
        title: 'You',
        fields: [
          field('first', 'First Name', 'text', false, 'FirstName'),
          field('last', 'Last Name', 'text', true, 'LastName'),
          field('email', 'Email', 'email', false, 'Email')
        ]
      }
    ],
    records: [{ key: 'person', kind: 'person' }]
  };
}

test('Forms: publish a simple form and submit it', async ({ sf, org, api, data }, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Form__c');
  const marker = data.marker;
  const email = `${marker.toLowerCase()}@example.org`;
  data.sweepPeople(marker);
  const form = data.create('Form__c', {
    Name: marker,
    Status__c: 'Draft',
    Definition__c: JSON.stringify(definition())
  });
  data.sweep('form versions', `SELECT Id FROM Form_Version__c WHERE Form__c = '${form}'`);
  data.sweep('saved drafts', `SELECT Id FROM Form_Draft__c WHERE Form__c = '${form}'`, {
    optional: true
  });
  data.sweep('submissions', `SELECT Id FROM Form_Submission__c WHERE Form__c = '${form}'`);

  // Publish from the Form Builder (the record page opens on it).
  await openRecord(sf, ADMIN_APP, form);
  const main = sf.main();
  const publish = main.locator('[data-id="publish"]').getByRole('button');
  await expect(publish).toBeEnabled();
  await publish.click();
  await expect(main.locator('[data-id="status"]')).toContainText(/Published/, { timeout: 60_000 });
  expect(api.get(api.one(`SELECT Status__c FROM Form__c WHERE Id = '${form}'`), 'Status__c')).toBe(
    'Published'
  );

  // Fill it in as staff would for a caller, and send it.
  await openRecordTab(sf, 'Fill In');
  const runner = main.locator(sf.names.tag('c-form-runner')).last();
  await runner.getByLabel('First Name', { exact: false }).fill('Fay');
  await runner.getByLabel('Last Name', { exact: false }).fill(marker);
  await runner.getByLabel('Email', { exact: false }).fill(email);
  await runner.locator('[data-id="submit"]').getByRole('button').click();
  await expect(runner.locator('[data-id="outcome"]')).toBeVisible({ timeout: 60_000 });

  const submission = await waitFor(
    () => api.one(`SELECT Status__c, Person__c FROM Form_Submission__c WHERE Form__c = '${form}'`),
    { timeout: 60_000, message: 'the submission record' }
  );
  const person = api.one(`SELECT Id, Email FROM Contact WHERE LastName = '${marker}'`);
  expect(person, 'the form added the person').toBeTruthy();
  expect(person.Email).toBe(email);
  expect(api.get(submission, 'Person__c')).toBe(person.Id);
  await sf.expectHealthy(testInfo);
});
