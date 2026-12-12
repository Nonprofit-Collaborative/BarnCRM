// Core journeys: a person and their household, an import, a duplicate pair merged, a setting
// changed and put back, a custom metadata row and a match source saved and then turned off, and
// a document loaded with Import Files and undone. Each test makes its own records, named with its
// run marker, and deletes them afterwards (e2e/lib/workflow.js TestData). A custom metadata row
// cannot be deleted: the two tests that save one archive it (turn it off) instead.

const zlib = require('zlib');
const { test, expect, skipUnlessInOrg } = require('../fixtures');
const {
  ADMIN_APP,
  changeSetting,
  choose,
  newRecord,
  openRecord,
  openSettings,
  readSetting,
  waitFor
} = require('../lib/workflow');

const STAFF_APP = 'BarnCRM';

test('Core: a new person saved on the Contacts tab gets a household', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  skipUnlessInOrg(org, STAFF_APP, 'standard-Contact');
  const lastName = data.marker;
  data.sweepPeople(lastName);

  const id = await newRecord(sf, STAFF_APP, 'Contact', {
    'First Name': 'Ada',
    'Last Name': lastName
  });

  const person = await waitFor(
    () => {
      const row = api.one(
        `SELECT AccountId, Account.Name, Account.RecordType.DeveloperName FROM Contact WHERE Id = '${id}'`
      );
      return row && row.AccountId ? row : null;
    },
    { timeout: 60_000, message: 'the household to be made for the new person' }
  );
  expect(person.Account.RecordType.DeveloperName).toBe('Household');
  expect(person.Account.Name).toContain(lastName);

  // The person's page shows the household in its Household panel.
  await openRecord(sf, STAFF_APP, id);
  await expect(sf.main().getByText(person.Account.Name).first()).toBeVisible();
  await sf.expectHealthy(testInfo);
});

test('Core: import a small contact list with the Super Importer', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, STAFF_APP, 'Super_Importer');
  const lastName = data.marker;
  const fileName = `${lastName}.csv`;
  data.sweepPeople(lastName);
  data.sweep(
    'stored import files',
    `SELECT Id FROM ContentDocument WHERE Title LIKE '${lastName}%'`
  );
  data.sweep('import batch', `SELECT Id FROM Data_Job__c WHERE File_Name__c = '${fileName}'`);
  data.sweep(
    'import rows',
    `SELECT Id FROM Import_Row__c WHERE Data_Job__r.File_Name__c = '${fileName}'`
  );

  const csv = [
    'First Name,Last Name,Email,City,State,Postal Code',
    `Ana,${lastName},${lastName.toLowerCase()}.ana@example.org,Springfield,IL,62701`,
    `Ben,${lastName},${lastName.toLowerCase()}.ben@example.org,Springfield,IL,62702`,
    `Cy,${lastName},${lastName.toLowerCase()}.cy@example.org,Springfield,IL,62703`
  ].join('\n');

  await sf.open(STAFF_APP, '/n/Super_Importer');
  const main = sf.main();

  // What You Are Importing: People and Organizations, the shipped contact list template.
  await main
    .locator('[data-id="kind-picker"]')
    .getByText('People and Organizations', { exact: true })
    .click();
  const template = main.locator('[data-id="template"]');
  await template.getByRole('combobox').click();
  await template
    .getByRole('option', { name: /People and Organizations List|Generic contact list/ })
    .first()
    .click();
  await main.locator('[data-id="next"]').getByRole('button').click();

  // Upload File, then Check Columns.
  await main
    .locator('[data-id="file"] input[type="file"]')
    .setInputFiles({ name: fileName, mimeType: 'text/csv', buffer: Buffer.from(csv, 'utf8') });
  await expect(main.locator('[data-id="columns-table"]')).toBeVisible({ timeout: 60_000 });
  await expect(main.locator('[data-id="column-row"]')).toHaveCount(6);
  await main.locator('[data-id="next"]').getByRole('button').click();

  // Match Rows, then Preview: nothing is written yet.
  await main.locator('[data-id="dry-run"]').getByRole('button').click();
  const commit = main.locator('[data-id="commit"]').getByRole('button');
  await expect(commit).toBeEnabled({ timeout: 180_000 });
  expect(api.query(`SELECT Id FROM Contact WHERE LastName = '${lastName}'`)).toHaveLength(0);

  // Import All Rows, then Results.
  await commit.click();
  await expect(main.locator('[data-id="start-over"]')).toBeVisible({ timeout: 300_000 });
  await expect(main.locator('[data-id="results"]')).toBeVisible();

  // Results opens as the import starts and fills in while it runs: wait for the rows to land.
  let people = [];
  await expect
    .poll(
      () => {
        people = api.query(`SELECT Id, AccountId FROM Contact WHERE LastName = '${lastName}'`);
        return people.length;
      },
      { timeout: 300_000, message: 'one person per row in the file' }
    )
    .toBe(3);
  expect(
    people.every((row) => row.AccountId),
    'each person is in a household'
  ).toBe(true);
  await sf.expectHealthy(testInfo);
});

test('Core: find a duplicate pair of households and merge them', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Duplicate_Manager');
  const lastName = data.marker;
  data.sweepPeople(lastName);
  const household = api.recordTypeId('Account', 'Household');
  test.skip(!household, 'the Household record type is not in this org');

  // Two households at the same address with the same name, one with a member. The address is
  // this run's own: at an address every run shared, a household another run left behind (named
  // like this one but for the marker) joined the scan's group as a third record, and Duplicate
  // Matching offers Merge for a pair of households only.
  const number = [...lastName].reduce((sum, char) => (sum * 31 + char.charCodeAt(0)) % 90000, 7);
  const address = {
    BillingStreet: `${10000 + number} ${lastName} Way`,
    BillingCity: `Zztest ${lastName}`,
    BillingState: 'IL',
    BillingPostalCode: String(10000 + number)
  };
  const kept = api.create('Account', {
    Name: `${lastName} Household`,
    RecordTypeId: household,
    ...address
  });
  const member = api.create('Contact', { FirstName: 'Pat', LastName: lastName, AccountId: kept });
  // Naming may have renamed the household once Pat joined it: the twin takes the name it has now.
  const name = api.one(`SELECT Name FROM Account WHERE Id = '${kept}'`).Name;
  // The org's duplicate rule alerts on this twin (that is the point): save it anyway, as a
  // person would after the alert.
  const twin = api.create(
    'Account',
    { Name: name, RecordTypeId: household, ...address },
    { allowDuplicates: true }
  );
  data.track(twin);

  await sf.open(ADMIN_APP, '/n/Duplicate_Manager');
  const main = sf.main();
  await main.locator('[data-id="scan-button"]').getByRole('button').click();

  // The scan runs in the background: refresh until the pair is listed.
  // A pair of households: a group with a third record offers no Merge here.
  const pair = main
    .locator('[data-id="suggestion"]')
    .filter({ hasText: lastName })
    .filter({ has: sf.page.locator('[data-id="merge-button"]') });
  await waitFor(
    async () => {
      await main.locator('[data-id="refresh-button"]').getByRole('button').click();
      await sf.waitLoaded();
      return (await pair.count()) > 0;
    },
    { timeout: 300_000, interval: 15_000, message: 'the duplicate scan to list the pair' }
  );

  await pair.first().locator('[data-id="merge-button"]').getByRole('button').click();
  const dialog = main.locator('[data-id="merge-dialog"]');
  await expect(dialog).toBeVisible();
  await dialog.locator('[data-id="merge-confirm"]').getByRole('button').click();
  await expect(pair).toHaveCount(0, { timeout: 120_000 });

  const left = api.query(`SELECT Id FROM Account WHERE Id IN ('${kept}', '${twin}')`);
  expect(left, 'one of the two households is left').toHaveLength(1);
  const person = api.one(`SELECT AccountId FROM Contact WHERE Id = '${member}'`);
  expect(person.AccountId, 'the member is in the household that was kept').toBe(left[0].Id);
  await sf.expectHealthy(testInfo);
});

test('Core: change a setting in BarnCRM Settings, save it, and put it back', async ({
  sf,
  org,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'BarnCRM_Settings');
  // Core's keep-for-days values sit in General's Limits and Retention box.
  const section = 'General';
  const label = 'Days to keep Error Log entries';

  await openSettings(sf, section);
  const before = (await readSetting(sf, label)).value;
  expect(before).toMatch(/^\d+$/);
  const changed = String(Number(before) === 365 ? 364 : 365);
  const { putBack } = await changeSetting(sf, section, label, changed);
  let restored = false;
  data.restore(`put "${label}" back to ${before}`, async () => {
    if (!restored) {
      await putBack();
    }
  });

  // The saved value is there when the page is opened again.
  await openSettings(sf, section);
  expect((await readSetting(sf, label)).value).toBe(changed);

  // Put it back the way it was, and see that it holds.
  await changeSetting(sf, section, label, before);
  restored = true;
  await openSettings(sf, section);
  expect((await readSetting(sf, label)).value).toBe(before);
  await sf.expectHealthy(testInfo);
});

/**
 * Waits until the custom metadata row with this label is active or archived. Salesforce applies
 * a custom metadata save in the background, which takes a minute or more.
 */
function waitForMetadataRow(api, type, label, active) {
  return waitFor(
    () => {
      const row = api.one(`SELECT Active__c FROM ${type} WHERE Label = '${label}'`);
      return row && api.get(row, 'Active__c') === active ? row : null;
    },
    {
      timeout: 300_000,
      interval: 10_000,
      message: `the ${type} row ${label} to be ${active ? 'active' : 'archived'}`
    }
  );
}

/**
 * Archives a custom metadata row the test saved, unless it is already archived (or was never
 * saved), and waits for that to apply. A test calls it at its end; its cleanup calls it again in
 * case the test stopped first.
 */
async function archiveWhenActive(api, type, label, archive) {
  if (api.one(`SELECT Id FROM ${type} WHERE Label = '${label}' AND Active__c = true`)) {
    await archive();
    await waitForMetadataRow(api, type, label, false);
  }
}

const HISTORY_FIELD = 'History_Field__mdt';

/** Archive on the History Fields row with this label, in BarnCRM Settings, General. */
async function archiveHistoryField(sf, label) {
  await openSettings(sf, 'General');
  const ownRows = sf
    .main()
    .locator(sf.names.tag('c-custom-metadata-manager'))
    .locator(`section[data-type$="${HISTORY_FIELD}"] [data-id="own-rows"]`);
  const row = ownRows.getByRole('row').filter({ hasText: label });
  await row.getByRole('button', { name: /actions/i }).click();
  await sf.page.getByRole('menuitem', { name: 'Archive', exact: true }).click();
}

test('Core: add a History Fields row in the Lists You Can Add To panel, then archive it', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'BarnCRM_Settings');
  // History Fields: a row names one field Field History and Restore keeps. A seldom used field of a
  // Core object, kept only while the row is active.
  const label = data.marker;
  const archive = () =>
    archiveWhenActive(api, HISTORY_FIELD, label, () => archiveHistoryField(sf, label));
  data.restore(`archive the History Fields row ${label}`, archive);

  await openSettings(sf, 'General');
  const manager = sf.main().locator(sf.names.tag('c-custom-metadata-manager'));
  // The Settings console loads this panel with a dynamic import; when that fails the row says
  // the panel's module is not installed (a product fault, not a test one).
  await expect(
    manager,
    'BarnCRM Settings, General, Lists You Can Add To shows the manager (not "not installed")'
  ).toBeVisible({ timeout: 60_000 });
  const section = manager.locator(`section[data-type$="${HISTORY_FIELD}"]`);
  await section.locator('[data-id="add"]').getByRole('button').click();
  const form = section.locator('[data-id="form"]');
  await form.locator('[data-id="name"] input').fill(label);
  await form.locator('[data-field="Field_Name__c"] input').fill('Address__c.Seasonal_End_Day__c');
  await form.locator('[data-id="save"]').getByRole('button').click();
  await expect(manager.locator('[data-id="status"]')).toHaveText(/Saving|Saved\.|Still saving/, {
    timeout: 60_000
  });
  await waitForMetadataRow(api, HISTORY_FIELD, label, true);

  // Archived from its row's menu: the row stays, turned off.
  await archive();
  await sf.expectHealthy(testInfo);
});

const MATCH_SOURCE = 'Match_Source__mdt';

/** Duplicate Manager, Matching Logic: the match source manager. */
async function openMatchingLogic(sf) {
  await sf.open(ADMIN_APP, '/n/Duplicate_Manager');
  const main = sf.main();
  await main.getByRole('tab', { name: 'Matching Logic', exact: true }).click();
  const manager = main.locator(sf.names.tag('c-match-source-manager'));
  await expect(manager.locator('[data-id="add"]')).toBeVisible({ timeout: 60_000 });
  return manager;
}

/** Turns off the match source with this label with its switch. */
async function turnOffMatchSource(sf, label) {
  const manager = await openMatchingLogic(sf);
  const source = manager.locator('[data-id="source"]').filter({ hasText: label });
  await source.locator('[data-id="toggle"] label').first().click();
}

test('Core: add a match source in Duplicate Manager, then turn it off', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Duplicate_Manager');
  // A source on a field no record of the test fills (Contact's assistant phone), so it finds
  // nothing while it is on.
  const label = data.marker;
  const turnOff = () =>
    archiveWhenActive(api, MATCH_SOURCE, label, () => turnOffMatchSource(sf, label));
  data.restore(`turn off the match source ${label}`, turnOff);

  const manager = await openMatchingLogic(sf);
  await manager.locator('[data-id="add"]').getByRole('button').click();
  // The form is a Lightning modal, outside the page's main region: found by its heading, since
  // the modal's own element is not the component's tag.
  const modal = sf.page
    .getByRole('dialog')
    .filter({ has: sf.page.getByRole('heading', { name: 'New Match Source' }) });
  await expect(modal).toBeVisible();
  await modal.getByRole('textbox', { name: 'Name', exact: true }).fill(label);
  await modal.getByRole('textbox', { name: 'Object', exact: true }).fill('Contact');
  await modal.locator('[data-id="find-fields"]').getByRole('button').click();
  await choose(modal.locator('[data-id="form-value"]'), /\(AssistantPhone\)/);
  await choose(modal.locator('[data-id="form-parent"]'), /\(AccountId\)/);
  await choose(modal.locator('[data-id="form-normalization"]'), /^Phone:/);
  await modal.locator('[data-id="form-save"]').getByRole('button').click();
  await expect(modal).toHaveCount(0, { timeout: 60_000 });
  await waitForMetadataRow(api, MATCH_SOURCE, label, true);

  // Listed once applied, and turned off with its switch.
  await turnOff();
  await sf.expectHealthy(testInfo);
});

/** CRC-32 of a buffer (zip's checksum). */
function crc32(buffer) {
  return zlib.crc32(buffer) >>> 0;
}

/**
 * A zip of these [name, text] files, stored without compression, as any zip tool can make one:
 * a local header and the data for each file, then the central directory and its end record.
 */
function storedZip(files) {
  const locals = [];
  const centrals = [];
  let offset = 0;
  for (const [name, text] of files) {
    const nameBytes = Buffer.from(name, 'utf8');
    const data = Buffer.from(text, 'utf8');
    const crc = crc32(data);
    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0x0800, 6);
    local.writeUInt16LE(0, 8);
    local.writeUInt16LE(0, 10);
    local.writeUInt16LE(0x21, 12);
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(data.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(nameBytes.length, 26);
    local.writeUInt16LE(0, 28);
    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(0x0800, 8);
    central.writeUInt16LE(0, 10);
    central.writeUInt16LE(0, 12);
    central.writeUInt16LE(0x21, 14);
    central.writeUInt32LE(crc, 16);
    central.writeUInt32LE(data.length, 20);
    central.writeUInt32LE(data.length, 24);
    central.writeUInt16LE(nameBytes.length, 28);
    central.writeUInt32LE(offset, 42);
    locals.push(local, nameBytes, data);
    centrals.push(central, nameBytes);
    offset += local.length + nameBytes.length + data.length;
  }
  const directory = Buffer.concat(centrals);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(files.length, 8);
  end.writeUInt16LE(files.length, 10);
  end.writeUInt32LE(directory.length, 12);
  end.writeUInt32LE(offset, 16);
  return Buffer.concat([...locals, directory, end]);
}

test('Core: load a document from a zip with Import Files, then undo the load', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Data_Manager');
  const lastName = data.marker;
  const zipName = `${lastName}.zip`;
  data.sweepPeople(lastName);
  const person = api.create('Contact', { FirstName: 'Ida', LastName: lastName });
  const filesOnPerson = () =>
    api
      .query(`SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = '${person}'`)
      .map((row) => row.ContentDocumentId);
  data.step('files loaded onto the person', () => api.remove(filesOnPerson()));
  data.sweep('the load', `SELECT Id FROM Data_Job__c WHERE File_Name__c = '${zipName}'`);

  // A manifest naming one small text file and the person it goes on, made in the test.
  const zip = storedZip([
    ['manifest.csv', `File,Record Id,Title\nnote.txt,${person},${lastName} note\n`],
    ['note.txt', `A test document for ${lastName}.\n`]
  ]);

  await sf.open(ADMIN_APP, '/n/Data_Manager');
  const main = sf.main();
  await main
    .locator('[data-id="tile"]')
    .filter({ has: sf.page.getByText('Import Files', { exact: true }) })
    .click();
  const panel = main.locator(sf.names.tag('c-files-import'));
  await panel
    .locator('[data-id="zip"] input[type="file"]')
    .setInputFiles({ name: zipName, mimeType: 'application/zip', buffer: zip });
  await expect(panel.locator('[data-id="manifest"]')).toBeVisible({ timeout: 30_000 });

  // Dry Run checks the rows and the record ids; nothing is loaded yet.
  await panel.locator('[data-id="dry-run"]').getByRole('button').click();
  const load = panel.locator('[data-id="load"]').getByRole('button');
  await expect(load).toBeEnabled({ timeout: 60_000 });
  expect(filesOnPerson()).toEqual([]);

  // The panel's notice (c-barn-notice) holds a box with the same data-id: the outer one is first.
  const notice = panel.locator('[data-id="notice"]').first();
  await load.click();
  await expect(notice).toContainText('Saved 1 files to Files; 0 were refused.', {
    timeout: 120_000
  });
  const loaded = filesOnPerson();
  expect(loaded, 'one file on the person').toHaveLength(1);
  expect(api.one(`SELECT Title FROM ContentDocument WHERE Id = '${loaded[0]}'`).Title).toBe(
    `${lastName} note`
  );

  // Undo the load from Recent loads: type the number of files to confirm.
  const job = api.one(`SELECT Id FROM Data_Job__c WHERE File_Name__c = '${zipName}'`);
  await panel.locator(`[data-id="${job.Id}"]`).getByRole('button').click();
  const confirm = panel.locator('[data-id="undo-confirm"]');
  await confirm.locator('[data-id="undo-text"] input').fill('1');
  await confirm.locator('[data-id="undo-button"]').getByRole('button').click();
  await expect(notice).toContainText('The load is undone.', {
    timeout: 120_000
  });
  expect(filesOnPerson(), 'the undo removed the file').toEqual([]);
  await sf.expectHealthy(testInfo);
});
