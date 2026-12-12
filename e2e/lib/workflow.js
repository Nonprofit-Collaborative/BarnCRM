// What the workflow tests (e2e/workflows/) share: each test's run marker and its cleanup list,
// and the few Lightning moves every journey makes (a standard New form, a combobox, a record
// picker, a confirm dialog, a BarnCRM setting). Locators are by role and label where Lightning
// gives one, and by BarnCRM's data-id attributes inside a component otherwise.

const { expect } = require('@playwright/test');

const ADMIN_APP = 'BarnCRM_Admin_Console';
// Job runs: Core's Job_Run__c (labeled Job Run), one row per receipt or
// thank-you run with Kind__c saying which, listed on the Job History tab in BarnCRM Fundraising
// and in its own list views (the Job Runs object tab, from the App Launcher).
const RUN_LOG = 'Job_Run__c';
const RUN_LOG_APP = 'BarnCRM_Fundraising';
const JOB_HISTORY_TAB = 'Job_History';

/**
 * A short marker unique to one test run, used in every name a test gives a record, so its
 * records are found again (and cleaned up) by name. Letters and digits only, starting with
 * "Zze2e" so a stray record sorts last and reads as test data.
 */
function runMarker() {
  const time = Date.now().toString(36).slice(-6);
  const random = Math.floor(Math.random() * 36 ** 3)
    .toString(36)
    .padStart(3, '0');
  return `Zze2e${time}${random}`;
}

/**
 * One test's data: what it made, to delete afterwards in the reverse order it was made, and
 * anything to put back (a setting). Cleanup never fails the test: what could not be removed is
 * attached to the result as a `cleanup` annotation, which scripts/org/run-e2e.sh prints.
 */
class TestData {
  constructor(api, testInfo) {
    this.api = api;
    this.testInfo = testInfo;
    this.marker = runMarker();
    this.steps = [];
  }

  /** Records to delete after the test. Returns the ids, for chaining. */
  track(...ids) {
    const list = ids.flat().filter(Boolean);
    this.steps.push({ label: `delete ${list.length} record(s)`, run: () => this.api.remove(list) });
    return ids.length === 1 ? ids[0] : list;
  }

  /** Creates a record through the API and deletes it after the test. */
  create(object, values) {
    return this.track(this.api.create(object, values));
  }

  /**
   * Records to find and delete after the test, read when cleanup runs: what a journey made
   * through the page, found by a SOQL query that returns Id.
   */
  sweep(label, soql, { optional = false } = {}) {
    this.steps.push({
      label,
      run: () => {
        let rows;
        try {
          rows = this.api.query(soql);
        } catch (error) {
          // An optional sweep names an object or field that may not be in this org's version.
          if (optional) {
            return [];
          }
          throw error;
        }
        return this.api.remove(rows.map((row) => row.Id));
      }
    });
  }

  /** People with this last name, their household memberships and their households. */
  sweepPeople(lastName) {
    // Registered first, run last: households go once their people are gone.
    this.sweep(
      `households named ${lastName}`,
      `SELECT Id FROM Account WHERE Name LIKE '%${lastName}%' AND IsPersonAccount = false`,
      { optional: true }
    );
    // Run after the test's gifts are gone and before the households: with the Opportunity mirror
    // on, a deleted gift leaves its closed won Opportunity (R-OM9), which keeps its account.
    this.sweep(
      `opportunities of households named ${lastName}`,
      `SELECT Id FROM Opportunity WHERE Account.Name LIKE '%${lastName}%'`,
      { optional: true }
    );
    this.sweep(`people named ${lastName}`, `SELECT Id FROM Contact WHERE LastName = '${lastName}'`);
    this.sweep(
      'household memberships',
      `SELECT Id FROM Household_Member__c WHERE Contact__r.LastName = '${lastName}'`,
      { optional: true }
    );
  }

  /** A cleanup step of the test's own: a function returning what it could not remove. */
  step(label, run) {
    this.steps.push({ label, run });
  }

  /** Something to put back after the test (a setting, a switch), as an async function. */
  restore(label, run) {
    this.steps.push({
      label,
      run: async () => {
        await run();
        return [];
      }
    });
  }

  async cleanup() {
    const left = [];
    for (const step of [...this.steps].reverse()) {
      try {
        const failed = await step.run();
        if (failed && failed.length) {
          left.push(`${step.label}: ${failed.join(', ')}`);
        }
      } catch (error) {
        left.push(`${step.label}: ${String(error.message || error).split('\n')[0]}`);
      }
    }
    if (left.length) {
      this.testInfo.annotations.push({
        type: 'cleanup',
        description: `marker ${this.marker}; left behind: ${left.join(' | ')}`
      });
    }
  }
}

/**
 * A SOQL datetime two minutes before now, for "records made since this test started" (the
 * margin covers a clock that differs from the org's).
 */
function sinceNow() {
  return new Date(Date.now() - 120_000).toISOString().replace(/\.\d+Z$/, 'Z');
}

/** Today in the org's date format for the API (YYYY-MM-DD), by this machine's clock. */
function today(offsetDays = 0) {
  const date = new Date(Date.now() + offsetDays * 86_400_000);
  return date.toISOString().slice(0, 10);
}

/** Polls `read` until it returns something truthy, and returns that. */
async function waitFor(read, { timeout = 180_000, interval = 5_000, message = 'condition' } = {}) {
  const end = Date.now() + timeout;
  for (;;) {
    const value = await read();
    if (value) {
      return value;
    }
    if (Date.now() > end) {
      throw new Error(`Timed out after ${Math.round(timeout / 1000)}s waiting for ${message}`);
    }
    await new Promise((resolve) => setTimeout(resolve, interval));
  }
}

/** Chooses an option in a lightning-combobox: the element or anything holding only it. */
async function choose(combobox, option) {
  await combobox.getByRole('combobox').first().click();
  await combobox.getByRole('option', { name: option }).first().click();
}

/**
 * Types a number into a lightning-input, as people do: emptied key by key from the end (a
 * formatted value is not cleared by fill or select all), typed, then left with Tab, which is
 * when Lightning takes the value. `field` is the lightning-input (or what holds only it).
 */
async function typeNumber(field, value) {
  const input = field.locator('input').first();
  await input.click();
  await input.press('End');
  for (let key = 0; key < 12; key += 1) {
    await input.press('Backspace');
  }
  await input.pressSequentially(String(value));
  await input.press('Tab');
}

/** Types into a lightning-record-picker and picks the suggestion matching `option`. */
async function pickRecord(picker, search, option = search) {
  const input = picker.locator('input').first();
  const choice = picker.getByRole('option', { name: option }).first();
  // Typed key by key, as people do: the picker searches on key presses, not on a pasted value.
  await input.click();
  await input.fill('');
  await input.pressSequentially(search, { delay: 40 });
  const shown = await choice
    .waitFor({ state: 'visible', timeout: 15_000 })
    .then(() => true)
    .catch(() => false);
  if (!shown) {
    // Search again once (a search can start before the record is searchable).
    await input.press('Backspace');
    await input.pressSequentially(search.slice(-1), { delay: 40 });
  }
  await choice.click();
}

/** Presses a button in the open dialog (a BarnCRM confirm box or a Lightning modal). */
async function confirmDialog(page, button) {
  const dialog = page.getByRole('dialog').last();
  await expect(dialog).toBeVisible();
  const exact = typeof button === 'string';
  await dialog.getByRole('button', { name: button, exact }).last().click();
}

/** The id at the end of a record page URL, once the page is a record page. */
async function recordIdFromUrl(page, timeout = 60_000) {
  await page.waitForURL(/\/lightning\/r\/(?:[A-Za-z0-9_]+\/)?[a-zA-Z0-9]{15,18}\/view/, {
    timeout
  });
  return page.url().match(/\/lightning\/r\/(?:[A-Za-z0-9_]+\/)?([a-zA-Z0-9]{15,18})\/view/)[1];
}

/**
 * Creates a record with Salesforce's own New form, as staff do from a tab's New button, and
 * returns its id. `fields` maps each field's label on the form to the text to type. The form
 * opens in a workspace tab in a console app and as a modal in a standard app.
 */
async function newRecord(sf, app, object, fields) {
  sf.leftBarnPage();
  await sf.page.goto(`${sf.org.origin}${sf.names.appPath(app)}/o/${sf.names.object(object)}/new`);
  return fillNewForm(sf, fields);
}

/**
 * Fills the Salesforce New form that is open (from a tab's New button, or a BarnCRM button that
 * opens it), saves, and returns the new record's id.
 */
async function fillNewForm(sf, fields) {
  const form = await newForm(sf);
  // Salesforce's form and the record page it opens: its own toasts and errors are not BarnCRM's.
  sf.leftBarnPage();
  const save = form.getByRole('button', { name: 'Save', exact: true }).last();
  for (const [label, value] of Object.entries(fields)) {
    await form.getByLabel(fieldLabel(label)).first().fill(String(value));
  }
  await save.click();
  return recordIdFromUrl(sf.page);
}

/**
 * The open New form: a modal, or in a console app the "New ..." workspace tab. A console can
 * open that tab behind the app's home tab, so the tab is brought to the front first.
 */
async function newForm(sf) {
  const dialog = sf.page.getByRole('dialog').last();
  const inDialog = dialog.getByRole('button', { name: 'Save', exact: true });
  const tab = sf.page
    .getByRole('tablist', { name: /^Workspace tabs/ })
    .getByRole('tab', { name: /^New / })
    .last();
  await expect(inDialog.or(tab).first()).toBeVisible({ timeout: 60_000 });
  if (await inDialog.first().isVisible()) {
    return dialog;
  }
  if ((await tab.getAttribute('aria-selected')) !== 'true') {
    await tab.click();
  }
  const main = sf.main();
  await expect(main.getByRole('button', { name: 'Save', exact: true }).last()).toBeVisible({
    timeout: 60_000
  });
  return main;
}

/** A form field's label as Lightning reads it out: a required field's starts with "*". */
function fieldLabel(label) {
  return new RegExp(`^\\*?\\s*${label.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`);
}

/**
 * Opens a record page inside an app and waits for it to load. A console app can open the
 * record's workspace tab but leave its home page in front, so that tab is brought forward.
 */
async function openRecord(sf, app, id) {
  sf.leftBarnPage();
  await sf.page.goto(`${sf.org.origin}${sf.names.appPath(app)}/r/${id}/view`);
  await sf.waitLoaded();
  await frontWorkspaceTab(sf, (tabs) => tabs.and(sf.page.locator(`[href*="${id.slice(0, 15)}"]`)));
  await sf.closeWorkspaceTabs({ keepFront: true });
}

/** The console's workspace tabs (none in a standard app). */
function workspaceTabs(sf) {
  return sf.page.getByRole('tablist', { name: /^Workspace tabs/ }).getByRole('tab');
}

/**
 * In a console app, selects the workspace tab `pick(tabs)` finds (or the newest tab when it
 * finds none) if another page is in front, and waits for it to load. Does nothing in a
 * standard app.
 */
async function frontWorkspaceTab(sf, pick) {
  const tabs = workspaceTabs(sf);
  const appeared = await tabs
    .first()
    .waitFor({ timeout: 15_000 })
    .then(() => true)
    .catch(() => false);
  if (!appeared) {
    return;
  }
  let tab = pick(tabs).first();
  if (!(await tab.count())) {
    tab = tabs.last();
  }
  if ((await tab.getAttribute('aria-selected')) !== 'true') {
    await tab.click();
    await sf.waitLoaded();
  }
}

/** Opens one of the tabs on a record page (Builder, Tickets, Registrations). */
async function openRecordTab(sf, name) {
  await sf.main().getByRole('tab', { name, exact: true }).first().click();
}

/**
 * Opens BarnCRM Settings at a section, by the section's link in the left list. A group heading
 * can carry the same words (the Fundraising group holds a Fundraising section), so only the
 * link is matched. Then opens the section's closed boxes (Limits and Retention and its kind), so
 * every setting the section shows can be read and changed.
 */
async function openSettings(sf, section) {
  await sf.open(ADMIN_APP, '/n/BarnCRM_Settings');
  const main = sf.main();
  await main
    .locator('lightning-vertical-navigation')
    .getByRole('link', { name: section, exact: true })
    .first()
    .click();
  // A section made only of panels has no boxes: wait a little for one, then go on.
  await main
    .locator('[data-box]')
    .first()
    .waitFor({ timeout: 30_000 })
    .catch(() => {});
  const closed = main.locator('[data-box-toggle][aria-expanded="false"]');
  for (let count = await closed.count(); count > 0; count = await closed.count()) {
    await closed.first().click();
    await expect(closed).toHaveCount(count - 1);
  }
}

/**
 * The control of one setting on the open section, by its label. The row's group carries the
 * same label, so only form controls are matched.
 */
function settingControl(sf, label) {
  const main = sf.main();
  return main
    .getByLabel(label, { exact: true })
    .and(main.locator('input, textarea, select, button, [role="combobox"]'))
    .first();
}

/**
 * A setting on the open section as shown: its kind (checkbox, combobox or text) and its value
 * (true or false for a box, the option label for a picklist, the text otherwise).
 */
async function readSetting(sf, label) {
  const control = settingControl(sf, label);
  await expect(control).toBeVisible();
  const kind = await control.evaluate((el) => {
    if (el.type === 'checkbox') {
      return 'checkbox';
    }
    return el.getAttribute('role') === 'combobox' ? 'combobox' : 'text';
  });
  if (kind === 'checkbox') {
    return { kind, value: await control.isChecked() };
  }
  if (kind === 'combobox') {
    const value = await control.evaluate((el) =>
      (el.tagName === 'INPUT' ? el.value : el.textContent || '').trim()
    );
    return { kind, value };
  }
  return { kind, value: await control.inputValue() };
}

/**
 * Sets one setting in a BarnCRM Settings section and saves it (the save deploys the value, so
 * it waits up to three minutes for "Your settings are saved."). A boolean ticks or clears a box,
 * `{ option }` chooses a picklist option by its label, anything else is typed. Returns what the
 * setting was and a `putBack` function that sets it back the same way.
 */
async function changeSetting(sf, section, label, value) {
  await openSettings(sf, section);
  const before = await readSetting(sf, label);
  const putBack = () =>
    changeSetting(
      sf,
      section,
      label,
      before.kind === 'combobox' ? { option: before.value } : before.value
    );
  const control = settingControl(sf, label);
  if (typeof value === 'boolean') {
    if (before.value === value) {
      return { before: before.value, putBack: async () => {} };
    }
    // The box itself is hidden behind Lightning's drawn one: click the label, as people do.
    await sf
      .main()
      .getByRole('group', { name: label, exact: true })
      .getByText(label, { exact: true })
      .first()
      .click();
    await expect(control).toBeChecked({ checked: value });
  } else if (value && typeof value === 'object') {
    if (before.value === value.option) {
      return { before: before.value, putBack: async () => {} };
    }
    await control.click();
    await sf.main().getByRole('option', { name: value.option, exact: true }).first().click();
  } else {
    if (before.value === String(value)) {
      return { before: before.value, putBack: async () => {} };
    }
    await control.fill(String(value));
  }
  if ((await saveSettings(sf)) === 'still saving') {
    // The deploy outlasted the page's wait: reopen the section until it shows the new value.
    const wanted = value && typeof value === 'object' ? value.option : value;
    await waitFor(
      async () => {
        await openSettings(sf, section);
        const now = await readSetting(sf, label);
        return typeof wanted === 'boolean' ? now.value === wanted : now.value === String(wanted);
      },
      { timeout: 300_000, interval: 20_000, message: `"${label}" to show its saved value` }
    );
  }
  return { before: before.value, putBack };
}

/**
 * The job run of a kind (API value: Receipt Run, Acknowledgment Run) made since `since`,
 * found in the database, then on the Job History tab in BarnCRM Fundraising, then in the list
 * view for its kind, then on its own page. Returns the row.
 */
async function expectInJobHistory(sf, api, kind, since) {
  // The picklist value is the API value; Job History, the list view and the record page show
  // its label.
  const kindLabel = kind === 'Acknowledgment Run' ? 'Thank-You Run' : kind;
  const row = await waitFor(
    () =>
      api.one(
        `SELECT Id, Name FROM ${RUN_LOG} WHERE Kind__c = '${kind}' AND CreatedDate >= ${since} ` +
          'ORDER BY CreatedDate DESC LIMIT 1'
      ),
    { timeout: 180_000, message: `a ${kind} job run` }
  );
  await sf.open(RUN_LOG_APP, `/n/${JOB_HISTORY_TAB}`);
  // Each job run's title is its number and kind, and opens its record.
  await expect(
    sf
      .main()
      .getByRole('button', { name: `${row.Name}: ${kindLabel}`, exact: true })
      .first()
  ).toBeVisible({ timeout: 60_000 });

  await sf.open(RUN_LOG_APP, `/o/${RUN_LOG}/list`);
  const main = sf.main();
  await main.getByRole('button', { name: /Select a List View/ }).click();
  await sf.page
    // Each kind's list view is the kind's label in the plural: Receipt Runs, Thank-You Runs.
    .getByRole('option', { name: new RegExp(`^${kindLabel}s\\b`) })
    .first()
    .click();
  await sf.waitLoaded();
  // The list view has no search box (Job Run is not a searchable object): the row is listed.
  await expect(
    main.getByRole('grid').getByRole('link', { name: row.Name, exact: true }).first()
  ).toBeVisible();

  await openRecord(sf, RUN_LOG_APP, row.Id);
  await expect(sf.main().getByText(kindLabel, { exact: true }).first()).toBeVisible();
  return row;
}

/** changeSetting for one test: the setting is put back when the test's cleanup runs. */
async function useSetting(sf, data, section, label, value) {
  const { before, putBack } = await changeSetting(sf, section, label, value);
  data.restore(`put setting "${label}" back to ${JSON.stringify(before)}`, putBack);
  return before;
}

/** Presses Save on the settings save bar and waits for the deploy to finish. */
async function saveSettings(sf) {
  await sf
    .main()
    .locator(sf.names.tag('c-barn-save-bar'))
    .getByRole('button', { name: 'Save', exact: true })
    .click();
  const saved = sf.main().getByText('Your settings are saved.');
  const stillSaving = sf.main().getByText(/^Salesforce is still saving your settings\./);
  await expect(saved.or(stillSaving).first()).toBeVisible({ timeout: 180_000 });
  return (await saved.isVisible()) ? 'saved' : 'still saving';
}

module.exports = {
  ADMIN_APP,
  JOB_HISTORY_TAB,
  RUN_LOG,
  RUN_LOG_APP,
  TestData,
  changeSetting,
  choose,
  confirmDialog,
  expectInJobHistory,
  fieldLabel,
  fillNewForm,
  frontWorkspaceTab,
  newRecord,
  openRecord,
  openRecordTab,
  openSettings,
  pickRecord,
  readSetting,
  recordIdFromUrl,
  runMarker,
  saveSettings,
  sinceNow,
  today,
  typeNumber,
  useSetting,
  waitFor
};
