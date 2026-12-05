// Programs journeys: a person enrolled in a program from its Program Roster panel, and
// attendance logged for the day on the program's Attendance tab and for a session on the
// session's page.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { choose, openRecord, pickRecord, today, typeNumber } = require('../lib/workflow');

const APP = 'BarnCRM_Programs';

test('Programs: enroll a person from the Program Roster', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, APP, 'Program__c');
  const marker = data.marker;
  data.sweepPeople(marker);
  const program = data.create('Program__c', { Name: marker, Status__c: 'Active' });
  data.sweep('enrollments', `SELECT Id FROM Enrollment__c WHERE Program__c = '${program}'`);
  const person = api.create('Contact', { FirstName: 'Pia', LastName: marker });

  await openRecord(sf, APP, program);
  const main = sf.main();
  await main.getByRole('button', { name: 'Enroll Someone' }).first().click();
  const form = main.locator('[data-id="enroll-form"]');
  await pickRecord(form.locator('[data-id="person-picker"]'), marker, /Pia/);
  await form.locator('[data-id="save-button"]').getByRole('button').click();

  await expect(main.locator('[data-id="enrollment"]').filter({ hasText: marker })).toHaveCount(1, {
    timeout: 60_000
  });
  const enrollments = api.query(
    `SELECT Contact__c, Stage__c, Start_Date__c FROM Enrollment__c WHERE Program__c = '${program}'`
  );
  expect(enrollments).toHaveLength(1);
  expect(api.get(enrollments[0], 'Contact__c')).toBe(person);
  expect(api.get(enrollments[0], 'Stage__c')).toBe('Enrolled');
  await sf.expectHealthy(testInfo);
});

test('Programs: log service deliveries for the day, and for a session', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Program__c');
  const marker = data.marker;
  data.sweepPeople(marker);
  // Removed in reverse: the deliveries, then the session and the service they point to.
  const program = data.create('Program__c', { Name: marker, Status__c: 'Active' });
  data.sweep('enrollments', `SELECT Id FROM Enrollment__c WHERE Program__c = '${program}'`);
  const service = data.create('Service__c', { Name: marker, Program__c: program, Active__c: true });
  const session = data.create('Session__c', {
    Service__c: service,
    // A week back: today() is this machine's UTC date, and the session must not fall on the
    // org's today, where the day's log below saves deliveries for the same service.
    Session_Date__c: today(-7),
    Status__c: 'Scheduled'
  });
  data.sweep(
    'service deliveries',
    `SELECT Id FROM Service_Delivery__c WHERE Service__c = '${service}'`
  );
  const [ana, ben] = api.createMany('Contact', [
    { FirstName: 'Ana', LastName: marker },
    { FirstName: 'Ben', LastName: marker }
  ]);
  api.createMany(
    'Enrollment__c',
    [ana, ben].map((person) => ({ Program__c: program, Contact__c: person, Stage__c: 'Enrolled' }))
  );

  // The day's log on the program: Ana present for two units, Ben excused.
  await openRecord(sf, APP, program);
  let main = sf.main();
  await main.getByRole('tab', { name: 'Attendance', exact: true }).click();
  const dayLog = main.locator(sf.names.tag('c-service-delivery-log'));
  await expect(dayLog.locator('[data-id="row"]')).toHaveCount(2, { timeout: 60_000 });
  const anaRow = dayLog.locator('[data-id="row"]').filter({ hasText: `Ana ${marker}` });
  const benRow = dayLog.locator('[data-id="row"]').filter({ hasText: `Ben ${marker}` });
  await choose(anaRow.locator('[data-id="attendance"]'), 'Present');
  await typeNumber(anaRow.locator('[data-id="quantity"]'), '2');
  await choose(benRow.locator('[data-id="attendance"]'), 'Excused Absence');
  await dayLog.locator('[data-id="save"]').getByRole('button').click();
  await expect(dayLog.locator('[data-id="result"]')).toHaveText('2 service deliveries saved.', {
    timeout: 60_000
  });
  const day = api.query(
    `SELECT Contact__c, Attendance__c, Quantity__c FROM Service_Delivery__c WHERE Service__c = '${service}' AND Session__c = null`
  );
  const byPerson = Object.fromEntries(
    day.map((row) => [
      api.get(row, 'Contact__c'),
      [api.get(row, 'Attendance__c'), api.get(row, 'Quantity__c')]
    ])
  );
  expect(byPerson).toEqual({ [ana]: ['Present', 2], [ben]: ['Excused Absence', 0] });

  // The session's log on its page: everyone marked present, saved; the session is Held.
  await openRecord(sf, APP, session);
  main = sf.main();
  const attendanceTab = main.getByRole('tab', { name: 'Attendance', exact: true });
  if (await attendanceTab.count()) {
    await attendanceTab.first().click();
  }
  const sessionLog = main.locator(sf.names.tag('c-service-delivery-log'));
  await expect(sessionLog.locator('[data-id="row"]')).toHaveCount(2, { timeout: 60_000 });
  await sessionLog.locator('[data-id="mark-all-present"]').getByRole('button').click();
  await sessionLog.locator('[data-id="save"]').getByRole('button').click();
  await expect(sessionLog.locator('[data-id="result"]')).toHaveText('2 service deliveries saved.', {
    timeout: 60_000
  });
  const attended = api.query(
    `SELECT Attendance__c FROM Service_Delivery__c WHERE Session__c = '${session}'`
  );
  expect(attended.map((row) => api.get(row, 'Attendance__c'))).toEqual(['Present', 'Present']);
  expect(
    api.get(api.one(`SELECT Status__c FROM Session__c WHERE Id = '${session}'`), 'Status__c')
  ).toBe('Held');
  await sf.expectHealthy(testInfo);
});
