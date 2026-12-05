// Volunteers journey: a job made on the Volunteer Jobs tab, a shift on it, and a person signed
// up from the shift's Sign-Ups panel.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { newRecord, openRecord, pickRecord } = require('../lib/workflow');

const APP = 'BarnCRM_Volunteers';

test('Volunteers: create a job and a shift, and sign a person up', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, APP, 'Volunteer_Job__c');
  const marker = data.marker;
  data.sweep('volunteer job', `SELECT Id FROM Volunteer_Job__c WHERE Name = '${marker}'`);
  data.sweepPeople(marker);
  const person = api.create('Contact', { FirstName: 'Vic', LastName: marker });

  // The job, as staff make it on the Volunteer Jobs tab.
  const job = await newRecord(sf, APP, 'Volunteer_Job__c', {
    'Job Name': marker,
    Location: 'Warehouse'
  });

  // A shift next week. Its date and time boxes are made through the API: the journey is the
  // sign-up, and a date picker typed into differs by locale.
  const start = new Date(Date.now() + 7 * 86_400_000);
  start.setUTCHours(15, 0, 0, 0);
  const end = new Date(start.getTime() + 3 * 3_600_000);
  const shift = data.create('Volunteer_Shift__c', {
    Name: `${marker} shift`,
    Volunteer_Job__c: job,
    Start_Time__c: start.toISOString(),
    End_Time__c: end.toISOString(),
    Volunteers_Needed__c: 2,
    Status__c: 'Open'
  });
  data.sweep(
    'sign-ups',
    `SELECT Id FROM Volunteer_Signup__c WHERE Volunteer_Shift__c = '${shift}'`
  );

  await openRecord(sf, APP, shift);
  const main = sf.main();
  await main.getByRole('button', { name: 'Add Sign-Up' }).first().click();
  const form = main.locator('[data-id="add-form"]');
  await pickRecord(form.locator('[data-id="person-picker"]'), marker, /Vic/);
  await form.locator('[data-id="save-button"]').getByRole('button').click();

  await expect(main.locator('[data-id="signup"]')).toHaveCount(1, { timeout: 60_000 });
  await expect(main.locator('[data-id="signup"]').first()).toContainText(marker);
  const signups = api.query(
    `SELECT Contact__c, Status__c FROM Volunteer_Signup__c WHERE Volunteer_Shift__c = '${shift}'`
  );
  expect(signups).toHaveLength(1);
  expect(api.get(signups[0], 'Contact__c')).toBe(person);
  await sf.expectHealthy(testInfo);
});
