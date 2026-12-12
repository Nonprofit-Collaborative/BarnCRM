// Project Management journeys: a new project from a shipped template on Projects Home, and a
// week of hours entered on the Timesheet and saved (Approve timesheets before time counts turned on for the
// test and put back after).

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { choose, typeNumber, useSetting, waitFor } = require('../lib/workflow');

const APP = 'BarnCRM_Projects';

test('Project Management: create a project from a template on Projects Home', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Projects_Home');
  const marker = data.marker;
  // The project last; its tasks and phases first, in case they do not go with it.
  data.sweep('project', `SELECT Id FROM Project__c WHERE Name = '${marker}'`);
  const optional = { optional: true };
  data.sweep(
    'project phases',
    `SELECT Id FROM Project_Phase__c WHERE Project__r.Name = '${marker}'`,
    optional
  );
  data.sweep(
    'project tasks',
    `SELECT Id FROM Project_Task__c WHERE Project__r.Name = '${marker}'`,
    optional
  );

  await sf.open(APP, '/n/Projects_Home');
  const form = sf.main().locator('[data-id="new-project"]');
  await choose(
    form.locator('lightning-combobox[data-field="templateKey"]'),
    /Salesforce Implementation/
  );
  await form.locator('lightning-input[data-field="name"] input').fill(marker);
  await form.locator('[data-id="create"]').getByRole('button').click();

  const project = await waitFor(
    () => api.one(`SELECT Id, Template_Key__c, Status__c FROM Project__c WHERE Name = '${marker}'`),
    { timeout: 120_000, message: 'the new project' }
  );
  expect(api.get(project, 'Template_Key__c')).toMatch(/salesforce/i);
  expect(api.get(project, 'Status__c')).toBe('Planned');
  const phases = api.query(`SELECT Id FROM Project_Phase__c WHERE Project__c = '${project.Id}'`);
  expect(phases.length, 'the template laid out its phases').toBeGreaterThan(0);
  await sf.expectHealthy(testInfo);
});

test('Project Management: enter hours for a week on the Timesheet and save them', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Projects_Timesheet');
  const marker = data.marker;
  // The Timesheet needs Approve timesheets before time counts, which shows once Allow
  // professional services tools is on. Put back in reverse order: approvals first.
  await useSetting(sf, data, 'Projects', 'Allow professional services tools', true);
  await useSetting(sf, data, 'Projects', 'Approve timesheets before time counts', true);
  const project = data.create('Project__c', {
    Name: marker,
    Status__c: 'Active',
    Type__c: 'Program'
  });
  data.sweep('time entries', `SELECT Id FROM Time_Entry__c WHERE Project__c = '${project}'`);

  await sf.open(APP, '/n/Projects_Timesheet');
  const main = sf.main();
  // Add Row: the test's project, then hours on its first two days of this week.
  const addRow = main.locator('[data-id="add-row"]');
  await choose(addRow.locator('[data-id="row-project"]'), marker);
  await addRow.locator('[data-id="add-row-button"]').getByRole('button').click();
  const row = main.locator('[data-id="row"]').filter({ hasText: marker });
  await expect(row).toHaveCount(1);
  const cells = row.locator('[data-id="cell"]');
  await typeNumber(cells.nth(0), '2');
  await typeNumber(cells.nth(1), '3.5');
  await main.locator('[data-id="save"]').getByRole('button').click();
  // The notice (c-barn-notice) holds a box with the same data-id: the outer one is first.
  await expect(main.locator('[data-id="notice"]').first()).toContainText('Saved.', {
    timeout: 60_000
  });

  const entries = api.query(`SELECT Hours__c FROM Time_Entry__c WHERE Project__c = '${project}'`);
  expect(entries.map((entry) => api.get(entry, 'Hours__c')).sort()).toEqual([2, 3.5]);
  await expect(row.locator('[data-id="row-total"]')).toContainText('5.5');
  await sf.expectHealthy(testInfo);
});
