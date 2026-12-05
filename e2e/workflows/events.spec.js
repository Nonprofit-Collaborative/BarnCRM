// Events journey: an event, a ticket type added on its Tickets tab, and an attendee registered
// by hand on its Registrations tab.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { choose, fieldLabel, openRecord, openRecordTab } = require('../lib/workflow');

const APP = 'BarnCRM_Events';

test('Events: create an event with a ticket type and register an attendee', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Event__c');
  const marker = data.marker;
  data.sweepPeople(marker);
  const start = new Date(Date.now() + 14 * 86_400_000);
  start.setUTCHours(17, 0, 0, 0);
  const event = data.create('Event__c', {
    Name: marker,
    Start__c: start.toISOString(),
    End__c: new Date(start.getTime() + 2 * 3_600_000).toISOString(),
    Format__c: 'In Person',
    Status__c: 'Open',
    Capacity__c: 50
  });
  data.sweep('ticket types', `SELECT Id FROM Ticket_Type__c WHERE Event__c = '${event}'`);
  data.sweep('registrations', `SELECT Id FROM Event_Registration__c WHERE Event__c = '${event}'`);
  data.sweep(
    'attendees',
    `SELECT Id FROM Event_Attendee__c WHERE Event_Registration__r.Event__c = '${event}'`
  );

  await openRecord(sf, APP, event);
  const main = sf.main();

  // Tickets: New Ticket Type, General at 25.
  await openRecordTab(sf, 'Tickets');
  await main.locator('[data-id="new-ticket"]').getByRole('button').click();
  const dialog = sf.page.getByRole('dialog').last();
  await dialog.getByLabel(fieldLabel('Ticket Type Name')).first().fill('General');
  await dialog.getByLabel(fieldLabel('Price')).first().fill('25');
  await dialog.getByLabel(fieldLabel('Quantity')).first().fill('10');
  await dialog.locator('[data-id="record-save"]').getByRole('button').click();
  await expect(main.locator('[data-id="ticket-row"]')).toHaveCount(1, { timeout: 60_000 });
  await expect(main.locator('[data-id="ticket-row"]').first()).toContainText('General');

  // Registrations: a new person registered on the General ticket.
  await openRecordTab(sf, 'Registrations');
  await main.locator('[data-id="new-registration"]').getByRole('button').click();
  const form = main.locator('[data-id="registration-form"]');
  await form.locator('lightning-input[data-field="firstName"] input').fill('Eve');
  await form.locator('lightning-input[data-field="lastName"] input').fill(marker);
  await form
    .locator('lightning-input[data-field="email"] input')
    .fill(`${marker.toLowerCase()}@example.org`);
  await choose(form.locator('lightning-combobox[data-field="ticketTypeId"]'), /General/);
  await form.locator('[data-id="form-register"]').getByRole('button').click();

  const attendee = main.locator('[data-id="attendee-row"]').filter({ hasText: marker });
  await expect(attendee).toHaveCount(1, { timeout: 60_000 });
  const registrations = api.query(
    `SELECT Id, Contact__r.LastName FROM Event_Registration__c WHERE Event__c = '${event}'`
  );
  expect(registrations).toHaveLength(1);
  expect(api.get(registrations[0], 'Contact__r.LastName')).toBe(marker);
  await sf.expectHealthy(testInfo);
});
