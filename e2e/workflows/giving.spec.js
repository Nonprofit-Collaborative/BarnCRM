// Giving (Fundraising) journeys: a gift batch entered and posted, a receipt issued for a
// donor's gift, letter thank-yous produced and marked sent, and the runs those make showing in
// Job History. No email is sent: the thank-you test uses a letter rule only and never presses
// Send Emails Now.
//
// The screens whose Apex takes its input as JSON text (a namespaced org fills an Apex-class
// parameter with empty values) each save once here: Quick Gift Entry, the Ask Pipeline's Close
// Ask, New Commitment's preview and save, a gift's fund split, and a stewardship plan template
// with a step.
//
// The Job History tests find each run's row (Core Job_Run__c, labeled Job Run, with
// Kind__c) on the Job History tab in BarnCRM Fundraising and in the list view for its kind.
// They skip when that tab is not in the org.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const {
  ADMIN_APP,
  JOB_HISTORY_TAB,
  RUN_LOG,
  RUN_LOG_APP: APP,
  choose,
  expectInJobHistory,
  frontWorkspaceTab,
  openRecord,
  openSettings,
  pickRecord,
  readSetting,
  sinceNow,
  today,
  typeNumber,
  useSetting,
  waitFor
} = require('../lib/workflow');

/** A thank-you run's Mark Letters Sent button (Pledge Reminders' own names no run). */
const MARK_RUN_SENT = '[data-id="mark-sent"][data-record-id]';

/** Two donors with this last name, each in a household. */
function twoDonors(api, data) {
  data.sweepPeople(data.marker);
  return api.createMany('Contact', [
    { FirstName: 'Ana', LastName: data.marker },
    { FirstName: 'Ben', LastName: data.marker }
  ]);
}

/** A received gift by API, deleted (with its allocations) after the test. */
function gift(api, data, donorId, amount, extra = {}) {
  data.sweep(
    'gift allocations',
    `SELECT Id FROM Gift_Allocation__c WHERE Gift__r.Donor_Contact__c = '${donorId}'`,
    { optional: true }
  );
  return data.create('Gift__c', {
    Donor_Contact__c: donorId,
    Amount__c: amount,
    Gift_Date__c: today(),
    Status__c: 'Received',
    Type__c: 'Check',
    ...extra
  });
}

test('Giving: enter a gift batch with two gifts and create the gifts', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Gift_Batch__c');
  const [ana, ben] = twoDonors(api, data);
  const batch = data.create('Gift_Batch__c', {
    Description__c: data.marker,
    Control_Total__c: 150
  });
  data.sweep(
    'gifts from the batch',
    `SELECT Id FROM Gift__c WHERE Donor_Contact__r.LastName = '${data.marker}'`
  );
  data.sweep('batch lines', `SELECT Id FROM Gift_Batch_Line__c WHERE Gift_Batch__c = '${batch}'`);

  await openRecord(sf, APP, batch);
  const main = sf.main();
  const addLine = main.getByRole('button', { name: 'Add Line' }).first();
  const lines = main.locator('[data-id="line"]');

  for (const [index, name, amount] of [
    [0, 'Ana', '100'],
    [1, 'Ben', '50']
  ]) {
    await addLine.click();
    await expect(lines).toHaveCount(index + 1);
    const line = lines.nth(index);
    await pickRecord(line.locator('[data-id="donor"]'), data.marker, new RegExp(name));
    // Typed and then left with Tab, as people do: the currency box takes its value on leaving.
    const amountBox = line.locator('lightning-input[data-field="amount"] input');
    await amountBox.click();
    await amountBox.pressSequentially(amount);
    await amountBox.press('Tab');
  }
  // Both lines are counted before anything is saved.
  await expect(main.locator('[data-id="entered-total"]')).toContainText('150');

  // Balanced against the control total: save the lines, then create the gifts.
  await main.locator('[data-id="save"]').getByRole('button').click();
  await expect(main.locator('[data-id="unsaved"]')).toHaveCount(0);
  await main.locator('[data-id="post"]').getByRole('button').click();
  await expect(main.locator('[data-id="posted-note"]')).toBeVisible({ timeout: 120_000 });

  const gifts = api.query(
    `SELECT Donor_Contact__c, Amount__c FROM Gift__c WHERE Donor_Contact__c IN ('${ana}', '${ben}')`
  );
  expect(gifts, 'one gift per line').toHaveLength(2);
  expect(gifts.reduce((sum, row) => sum + api.get(row, 'Amount__c'), 0)).toBe(150);
  await expect(main.locator('[data-id="gift-link"]')).toHaveCount(2);
  await sf.expectHealthy(testInfo);
});

test('Giving: issue a receipt for a donor gift', async ({ sf, org, api, data }, testInfo) => {
  skipUnlessInOrg(org, APP, 'Gift__c');
  const [donor] = twoDonors(api, data);
  const giftId = gift(api, data, donor, 125);
  // Receipts go before the gift (a receipted gift is locked), and their PDF files before them.
  data.sweep('receipts', `SELECT Id FROM Receipt__c WHERE Gift__c = '${giftId}'`);
  data.step('receipt files', () => {
    const files = api
      .query(`SELECT Content_Document_Id__c FROM Receipt__c WHERE Gift__c = '${giftId}'`)
      .map((row) => api.get(row, 'Content_Document_Id__c'));
    return api.remove(files);
  });

  // A receipt states who issued it: an org with no legal name gets one for the test.
  await openSettings(sf, 'Organization');
  if (!(await readSetting(sf, 'Organization legal name')).value) {
    await useSetting(sf, data, 'Organization', 'Organization legal name', 'Zze2e Test Nonprofit');
  }

  await openRecord(sf, APP, giftId);
  const main = sf.main();
  await main.locator('[data-id="issue"]').getByRole('button').click();
  await expect(main.locator('[data-id="receipt-row"]')).toHaveCount(1, { timeout: 60_000 });

  const receipt = await waitFor(
    () =>
      api.one(`SELECT Receipt_Number__c, Status__c FROM Receipt__c WHERE Gift__c = '${giftId}'`),
    { timeout: 60_000, message: 'the receipt record' }
  );
  expect(api.get(receipt, 'Receipt_Number__c')).toBeTruthy();
  await expect(main.locator('[data-id="receipt-row"]')).toContainText(
    api.get(receipt, 'Receipt_Number__c')
  );
  await sf.expectHealthy(testInfo);
});

/**
 * Sets up a letter thank-you for one gift (Queue new gifts for thank-yous on, a letter rule matching only this
 * gift's amount, first in order) and presses Download Letters to Merge on the Thank-Yous page.
 * Returns the gift's id. Letters are files to merge and print: nothing is emailed.
 */
async function produceLetters(sf, api, data) {
  await useSetting(sf, data, 'Fundraising', 'Queue new gifts for thank-yous', true);
  const amount = 8000 + (Date.now() % 997) + 0.37;
  data.create('Thank_You_Rule__c', {
    Name: data.marker,
    Order__c: 0,
    Active__c: true,
    Channel__c: 'Letter',
    Minimum_Amount__c: amount,
    Maximum_Amount__c: amount
  });
  const [donor] = twoDonors(api, data);
  const giftId = gift(api, data, donor, amount);
  data.sweep('thank-yous', `SELECT Id FROM Message_Log__c WHERE Gift__c = '${giftId}'`, {
    optional: true
  });

  await sf.open(APP, '/n/Thank_Yous');
  const main = sf.main();
  // The page holds Pledge Reminders inside it, with its own off notice: count only the
  // thank-yous' notice.
  const offNotice = '[data-id="off-notice"]';
  const reminders = main.locator(sf.names.tag('c-pledge-reminders'));
  await expect
    .poll(
      async () =>
        (await main.locator(offNotice).count()) - (await reminders.locator(offNotice).count())
    )
    .toBe(0);
  // Pledge Reminders, further down, has its own produce-letters and mark-sent buttons; a
  // thank-you run's Mark Letters Sent is the one that names its run.
  await main.locator('[data-id="produce-letters"]').first().getByRole('button').click();
  await expect(main.locator(MARK_RUN_SENT).first()).toBeVisible({ timeout: 120_000 });
  return giftId;
}

test('Giving: produce letter thank-yous and mark them sent', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Thank_Yous');
  data.sweep(
    'thank-you runs made by this test',
    `SELECT Id FROM Acknowledgment_Run__c WHERE CreatedDate >= ${sinceNow()} AND Channel__c = 'Letter'`,
    { optional: true }
  );
  const giftId = await produceLetters(sf, api, data);
  const main = sf.main();
  await main.locator(MARK_RUN_SENT).first().getByRole('button').click();

  const status = await waitFor(
    () => {
      const row = api.one(`SELECT Acknowledgment_Status__c FROM Gift__c WHERE Id = '${giftId}'`);
      const value = api.get(row, 'Acknowledgment_Status__c');
      return value === 'Acknowledged' ? value : null;
    },
    { timeout: 60_000, message: 'the gift to read Acknowledged' }
  );
  expect(status).toBe('Acknowledged');
  await sf.expectHealthy(testInfo);
});

/**
 * The gifts a screen makes for this donor, and their allocations, deleted after the test.
 * Cleanup runs in reverse, so the gifts go first: a gift's last allocation cannot be deleted on
 * its own (the allocations must total the gift), and the sweep after it removes any left.
 */
function sweepGifts(data, donorId) {
  data.sweep(
    'gift allocations',
    `SELECT Id FROM Gift_Allocation__c WHERE Gift__r.Donor_Contact__c = '${donorId}'`,
    { optional: true }
  );
  data.sweep('gifts', `SELECT Id FROM Gift__c WHERE Donor_Contact__c = '${donorId}'`);
}

test('Giving: save a gift from Quick Gift Entry in the utility bar', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, APP, 'Gift__c');
  const [donor] = twoDonors(api, data);
  sweepGifts(data, donor);

  await sf.openApp(APP);
  await sf.page.getByRole('button', { name: 'Quick Gift Entry', exact: true }).first().click();
  // The utility bar's panel sits outside the page's main region.
  const entry = sf.page.locator(sf.names.tag('c-quick-gift-entry'));
  const donorPicker = entry.locator('[data-id="donor-person"]');
  await expect(donorPicker).toBeVisible({ timeout: 60_000 });
  await pickRecord(donorPicker, data.marker, /Ana/);
  await typeNumber(entry.locator('[data-id="amount"]'), '42');
  await choose(entry.locator('[data-id="gift-type"]'), /^Check$/);
  await entry.locator('[data-id="save"]').getByRole('button').click();
  await expect(entry.locator('[data-id="saved"]')).toBeVisible({ timeout: 60_000 });

  const gifts = api.query(`SELECT Amount__c FROM Gift__c WHERE Donor_Contact__c = '${donor}'`);
  expect(gifts, 'one gift for the donor').toHaveLength(1);
  expect(api.get(gifts[0], 'Amount__c')).toBe(42);
  await sf.expectHealthy(testInfo);
});

test('Giving: close an ask as won on the Ask Pipeline, which records its gift', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, APP, 'Ask_Pipeline');
  const [donor] = twoDonors(api, data);
  sweepGifts(data, donor);
  // An open ask in the first stage (no stage set), deleted before the gift it records.
  const ask = data.create('Ask__c', { Donor_Contact__c: donor, Amount__c: 250 });

  await sf.open(APP, '/n/Ask_Pipeline');
  const main = sf.main();
  const card = main.locator('li[data-card]').filter({ hasText: data.marker });
  await expect(card).toHaveCount(1, { timeout: 60_000 });
  await card.locator('lightning-button-menu').getByRole('button').first().click();
  await card.getByRole('menuitem', { name: 'Close Ask' }).click();
  // Won and record a gift are the form's defaults; the amount is the ask's.
  const form = main.locator('[data-id="close-dialog"]');
  await expect(form).toBeVisible();
  await choose(form.locator('[data-field="giftType"]'), /^Check$/);
  await main.locator('[data-id="close-save"]').getByRole('button').click();
  await expect(sf.page.getByText('Ask closed.', { exact: true })).toBeVisible({
    timeout: 60_000
  });

  const closed = await waitFor(
    () => {
      const row = api.one(`SELECT Outcome__c, Gift__c FROM Ask__c WHERE Id = '${ask}'`);
      return api.get(row, 'Gift__c') ? row : null;
    },
    { timeout: 60_000, message: 'the ask to hold its gift' }
  );
  expect(api.get(closed, 'Outcome__c')).toBe('Won');
  const made = api.one(
    `SELECT Amount__c, Donor_Contact__c FROM Gift__c WHERE Id = '${api.get(closed, 'Gift__c')}'`
  );
  expect(api.get(made, 'Amount__c')).toBe(250);
  expect(api.get(made, 'Donor_Contact__c')).toBe(donor);
  await sf.expectHealthy(testInfo);
});

test('Giving: preview a pledge schedule on New Commitment and save it', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Commitment__c');
  const [donor] = twoDonors(api, data);
  data.sweep('commitments', `SELECT Id FROM Commitment__c WHERE Donor_Contact__c = '${donor}'`);

  // The Commitments tab's New opens BarnCRM's New Commitment screen (an override), in a
  // workspace tab that a console can open behind the app's home.
  await sf.page.goto(
    `${sf.org.origin}${sf.names.appPath(APP)}/o/${sf.names.object('Commitment__c')}/new`
  );
  await sf.waitLoaded();
  await frontWorkspaceTab(sf, (tabs) => tabs.filter({ hasText: /Commitment/ }));
  const screen = sf.main().locator(sf.names.tag('c-commitment-new'));
  await expect(screen.locator('[data-id="donor-person"]')).toBeVisible({ timeout: 60_000 });

  // A pledge (the default kind) of 1,200 in four monthly payments, starting today.
  await pickRecord(screen.locator('[data-id="donor-person"]'), data.marker, /Ana/);
  await typeNumber(screen.locator('[data-id="total"]'), '1200');
  await typeNumber(screen.locator('[data-id="payments"]'), '4');
  await choose(screen.locator('[data-id="frequency"]'), /^Monthly$/);
  const start = screen.locator('[data-id="start-date"]');
  await start.locator('input').first().click();
  await start.getByRole('button', { name: 'Today' }).click();

  // The schedule is previewed before anything is saved: four payments of 300.
  await expect(screen.locator('[data-id="preview-text"]')).toContainText('300', {
    timeout: 30_000
  });
  expect(api.query(`SELECT Id FROM Commitment__c WHERE Donor_Contact__c = '${donor}'`)).toEqual([]);
  await screen.locator('[data-id="save"]').getByRole('button').click();

  const commitment = await waitFor(
    () =>
      api.one(
        `SELECT Id, Amount__c, Expected_Total__c, Payments_Planned__c FROM Commitment__c WHERE Donor_Contact__c = '${donor}'`
      ),
    { timeout: 60_000, message: 'the saved commitment' }
  );
  expect(api.get(commitment, 'Expected_Total__c')).toBe(1200);
  expect(api.get(commitment, 'Amount__c')).toBe(300);
  expect(api.get(commitment, 'Payments_Planned__c')).toBe(4);
  // Saved, the screen opens the new commitment.
  await sf.page.waitForURL(new RegExp(commitment.Id.slice(0, 15)), { timeout: 60_000 });
  await sf.expectHealthy(testInfo);
});

test('Giving: split a gift across two funds and save the allocations', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, APP, 'Gift__c');
  const [donor] = twoDonors(api, data);
  // The funds go last, once the gift and its allocations are gone.
  const funds = data.track(
    api.createMany('Fund__c', [
      { Name: `${data.marker} Alpha`, Active__c: true },
      { Name: `${data.marker} Beta`, Active__c: true }
    ])
  );
  const giftId = gift(api, data, donor, 100);

  await openRecord(sf, APP, giftId);
  const panel = sf.main().locator(sf.names.tag('c-gift-allocations'));
  await panel.locator('[data-id="edit-funds"]').getByRole('button').click();
  const editor = panel.locator('[data-id="editor"]');
  const rows = editor.locator('[data-id="split-row"]');
  await expect(editor.locator('[data-id="add-row"]')).toBeVisible();

  // Two empty rows: add rows, then remove the first, which holds the gift's allocation to the
  // org's default fund when it has one.
  while ((await rows.count()) < 3) {
    await editor.locator('[data-id="add-row"]').getByRole('button').click();
  }
  await rows.first().locator('[data-id="remove"]').getByRole('button').click();
  await expect(rows).toHaveCount(2);
  for (const [index, name, amount] of [
    [0, 'Alpha', '60'],
    [1, 'Beta', '40']
  ]) {
    const row = rows.nth(index);
    await pickRecord(row.locator('[data-id="fund"]'), data.marker, new RegExp(name));
    await typeNumber(row.locator('[data-id="amount"]'), amount);
  }
  await panel.locator('[data-id="save"]').getByRole('button').click();
  await expect(panel.locator('[data-id="saved"]')).toBeVisible({ timeout: 60_000 });

  const allocations = api.query(
    `SELECT Fund__c, Amount__c FROM Gift_Allocation__c WHERE Gift__c = '${giftId}' ORDER BY Amount__c DESC`
  );
  expect(allocations.map((row) => [api.get(row, 'Fund__c'), api.get(row, 'Amount__c')])).toEqual([
    [funds[0], 60],
    [funds[1], 40]
  ]);
  await sf.expectHealthy(testInfo);
});

test('Giving: create a stewardship plan template with a step', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, ADMIN_APP, 'Fundraising_Settings');
  const name = data.marker;
  // The steps go with their template; swept on their own too, in case they do not.
  data.sweep(
    'stewardship plan templates',
    `SELECT Id FROM Stewardship_Plan_Template__c WHERE Name = '${name}'`
  );
  data.sweep(
    'stewardship plan steps',
    `SELECT Id FROM Stewardship_Plan_Step__c WHERE Stewardship_Plan_Template__r.Name = '${name}'`,
    { optional: true }
  );

  await sf.open(ADMIN_APP, '/n/Fundraising_Settings?c__panel=stewardship');
  const main = sf.main();
  await main.locator('[data-id="new-plan"]').getByRole('button').click();
  const planForm = main.locator('[data-id="plan-form"]');
  await planForm.locator('[data-id="plan-name"] input').fill(name);
  // A minimum amount applies only to the First gift and Gift received events. The template is
  // saved off (the form's default), so it starts no plan for anyone's gift.
  await choose(planForm.locator('[data-id="plan-event-input"]'), /^Gift received$/);
  // Numbers typed, as people do: the template's minimum amount and the step's days.
  await typeNumber(planForm.locator('[data-id="plan-minimum"]'), '500');
  await planForm.locator('[data-id="save-plan"]').getByRole('button').click();
  await expect(planForm).toHaveCount(0, { timeout: 60_000 });

  // Saved, the new template is the one selected: add its first step.
  await main.locator('[data-id="add-step"]').getByRole('button').click();
  const stepForm = main.locator('[data-id="step-form"]');
  await stepForm.locator('[data-id="step-subject-input"] input').fill(`Call ${name}`);
  await typeNumber(stepForm.locator('[data-id="step-days-input"]'), '7');
  await stepForm.locator('[data-id="save-step"]').getByRole('button').click();
  await expect(main.locator('[data-id="step-row"]').filter({ hasText: name })).toHaveCount(1, {
    timeout: 60_000
  });

  const template = api.one(
    `SELECT Id, Minimum_Amount__c FROM Stewardship_Plan_Template__c WHERE Name = '${name}'`
  );
  expect(api.get(template, 'Minimum_Amount__c')).toBe(500);
  const steps = api.query(
    `SELECT Subject__c, Days_After_Start__c FROM Stewardship_Plan_Step__c WHERE Stewardship_Plan_Template__c = '${template.Id}'`
  );
  expect(
    steps.map((row) => [api.get(row, 'Subject__c'), api.get(row, 'Days_After_Start__c')])
  ).toEqual([[`Call ${name}`, 7]]);
  await sf.expectHealthy(testInfo);
});

test.describe('Job History', () => {
  test('Giving: a year end statement run shows in Job History', async ({
    sf,
    org,
    api,
    data
  }, testInfo) => {
    test.slow();
    skipUnlessInOrg(org, APP, JOB_HISTORY_TAB);
    skipUnlessInOrg(org, ADMIN_APP, 'Fundraising_Settings');
    const since = sinceNow();
    data.sweep(
      'Receipt Run rows made by this test',
      `SELECT Id FROM ${RUN_LOG} WHERE Kind__c = 'Receipt Run' AND CreatedDate >= ${since}`
    );

    // A statement year with no gifts in it: the run issues nothing, so no statement is made
    // (statements cannot be deleted).
    await sf.open(ADMIN_APP, '/n/Fundraising_Settings?c__panel=receipts');
    const main = sf.main();
    await main.getByRole('tab', { name: 'Year End Statements' }).click();
    // The box comes filled with last year, shown as "2,025", and a number box cannot be
    // selected: empty it key by key from the end, then type the year.
    const year = main.locator('[data-id="statement-year"] input');
    await year.click();
    await year.press('End');
    for (let key = 0; key < 8; key += 1) {
      await year.press('Backspace');
    }
    await expect(year).toHaveValue('');
    await year.pressSequentially('2001');
    await expect(year).toHaveValue(/^2,?001$/);
    await main.locator('[data-id="generate"]').getByRole('button').click();
    await waitFor(
      async () => {
        await main.locator('[data-id="refresh"]').getByRole('button').click();
        const status = main.locator('[data-id="run"]').first().locator('[data-id="run-status"]');
        return /Completed|Done/.test((await status.innerText().catch(() => '')) || '');
      },
      { timeout: 240_000, interval: 10_000, message: 'the statement run to finish' }
    );

    await expectInJobHistory(sf, api, 'Receipt Run', since);
    await sf.expectHealthy(testInfo);
  });

  test('Giving: a thank-you letter run shows in Job History', async ({
    sf,
    org,
    api,
    data
  }, testInfo) => {
    test.slow();
    skipUnlessInOrg(org, APP, JOB_HISTORY_TAB);
    skipUnlessInOrg(org, APP, 'Thank_Yous');
    const since = sinceNow();
    data.sweep(
      'Acknowledgment Run rows made by this test',
      `SELECT Id FROM ${RUN_LOG} WHERE Kind__c = 'Acknowledgment Run' AND CreatedDate >= ${since}`
    );
    await produceLetters(sf, api, data);
    // Mark the letters sent, so the test's gift leaves the queue before it is deleted.
    await sf.main().locator(MARK_RUN_SENT).first().getByRole('button').click();

    await expectInJobHistory(sf, api, 'Acknowledgment Run', since);
    await sf.expectHealthy(testInfo);
  });
});
