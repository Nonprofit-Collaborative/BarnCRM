// The `sf` fixture: one signed-in browser context per worker, reused by every test in it so
// Lightning's scripts load from the browser cache instead of afresh for each page. Each test
// gets the same page with console listening reset, and a screenshot when it fails.

const fs = require('fs');
const base = require('@playwright/test');
const { OrgApi } = require('./lib/api');
const { Lightning } = require('./lib/lightning');
const { namer } = require('./lib/names');
const { orgFile, stateFile } = require('./lib/paths');
const { TestData } = require('./lib/workflow');

const test = base.test.extend({
  org: [
    // eslint-disable-next-line no-empty-pattern
    async ({}, use) => {
      await use(JSON.parse(fs.readFileSync(orgFile(), 'utf8')));
    },
    { scope: 'worker' }
  ],

  sfContext: [
    async ({ browser }, use) => {
      const context = await browser.newContext({
        storageState: stateFile(),
        viewport: { width: 1440, height: 900 }
      });
      await use(context);
      await context.close();
    },
    { scope: 'worker' }
  ],

  sf: async ({ sfContext, org }, use, testInfo) => {
    const open = sfContext.pages().filter((page) => !page.isClosed());
    const page = open[0] || (await sfContext.newPage());
    const sf = new Lightning(page, org);
    sf.listen();
    await use(sf);
    sf.stopListening();
    if (testInfo.status !== testInfo.expectedStatus && !page.isClosed()) {
      const file = testInfo.outputPath('failure.png');
      await page.screenshot({ path: file }).catch(() => {});
      testInfo.attachments.push({ name: 'screenshot', path: file, contentType: 'image/png' });
    }
  },

  // Records through the sf CLI (e2e/lib/api.js), for the workflow tests' setup, checks and
  // cleanup. Uses the run's alias; never reads a session id or token.
  api: [
    async ({ org }, use) => {
      await use(new OrgApi(org.alias, org.namespace));
    },
    { scope: 'worker' }
  ],

  // One test's run marker and cleanup list (e2e/lib/workflow.js). Declared after `sf` in a
  // test's arguments, it is torn down first, so a setting can be put back through the page.
  data: async ({ api }, use, testInfo) => {
    const data = new TestData(api, testInfo);
    await use(data);
    await data.cleanup();
  }
});

/** The switch each tool tab's tool turns on with; its page shows an off panel while it is off. */
const TOOL_SWITCH_OF_TAB = {
  Record_Finder: 'Data_Manager_Enabled',
  Super_Importer: 'Data_Manager_Enabled',
  Bulk_Editor: 'Data_Manager_Enabled',
  Data_Manager: 'Data_Manager_Enabled',
  Duplicate_Manager: 'Duplicate_Manager_Enabled'
};

/**
 * Skips the test when the org lacks the app or the tab, or the tab's tool is turned off,
 * saying which and why. Takes the repository's names and compares them as the org spells them
 * (namespace included).
 */
function skipUnlessInOrg(org, app, tab) {
  const names = namer(org.namespace);
  test.skip(!org.apps.includes(names.app(app)), `app ${app} is not in this org`);
  if (!tab) {
    return;
  }
  test.skip(
    !tab.startsWith('standard-') && !org.allTabs.includes(names.tab(tab)),
    `module not installed: tab ${tab} is not in this org`
  );
  test.skip(
    !org.visibleTabs.includes(names.tab(tab)),
    `tab ${tab} is hidden for this user (no permission set grants it)`
  );
  const toolSwitch = TOOL_SWITCH_OF_TAB[tab];
  test.skip(
    Boolean(toolSwitch) && !(org.switchesOn || []).includes(toolSwitch),
    `tab ${tab} opens a tool that is turned off in BarnCRM Settings (${toolSwitch})`
  );
}

module.exports = { test, expect: base.expect, skipUnlessInOrg };
