// Territory journey: a territory with a rule that matches only this test's person, an Assign
// run from the Territory Management page that puts the person in it, and Undo. Assign runs
// every active rule in the org, so the test undoes its run before it ends.

const { test, skipUnlessInOrg } = require('../fixtures');
const {
  ADMIN_APP,
  RUN_LOG,
  RUN_LOG_APP,
  confirmDialog,
  expectInRunLog,
  sinceNow,
  waitFor
} = require('../lib/workflow');

const PAGE = '/n/Territory_Management';

/** A territory first in priority whose People rule matches only `lastName`, and that person. */
function territoryFor(api, data) {
  const marker = data.marker;
  data.sweepPeople(marker);
  data.sweep(
    'territory runs made by this test',
    `SELECT Id FROM Territory_Run__c WHERE CreatedDate >= ${sinceNow()}`,
    { optional: true }
  );
  const territory = data.create('Territory__c', {
    Name: marker,
    Priority__c: 1,
    Routing__c: 'Keep Owner',
    Active__c: true
  });
  data.sweep(
    'territory rules',
    `SELECT Id FROM Territory_Rule__c WHERE Territory__c = '${territory}'`
  );
  api.create('Territory_Rule__c', {
    Territory__c: territory,
    Applies_To__c: 'People',
    Active__c: true,
    Filter_JSON__c: JSON.stringify({
      version: 1,
      conditions: [{ id: 1, field: 'LastName', operator: 'equals', value: marker }]
    })
  });
  const person = api.create('Contact', { FirstName: 'Tess', LastName: marker });
  return { territory, person };
}

function territoryOf(api, person) {
  return api.get(
    api.one(`SELECT Territory__c FROM Contact WHERE Id = '${person}'`),
    'Territory__c'
  );
}

test('Territory: run an assignment, see it complete, and undo it', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Territory_Management');
  const { territory, person } = territoryFor(api, data);

  await sf.open(ADMIN_APP, PAGE);
  const main = sf.main();
  await main.locator('[data-id="assign"]').getByRole('button').click();
  await confirmDialog(sf.page, 'Assign');

  // The run is a background job: refresh until the person is in the territory.
  await waitFor(
    async () => {
      await main.locator('[data-id="refresh"]').getByRole('button').click();
      return territoryOf(api, person) === territory;
    },
    {
      timeout: 300_000,
      interval: 10_000,
      message: 'the Assign run to put the person in the territory'
    }
  );
  // The run's own row says Done only once the job has written its counts, which can come after
  // the person moved: the page shows that on a refresh.
  const newest = main.locator('[data-id="run"]').first();
  await waitFor(
    async () => {
      await main.locator('[data-id="refresh"]').getByRole('button').click();
      return /Done/.test(await newest.innerText());
    },
    { timeout: 120_000, interval: 10_000, message: 'the Assign run to show Done' }
  );

  // Undo the run: every record it moved goes back, this person included.
  await newest.getByRole('button', { name: 'Undo', exact: true }).click();
  await confirmDialog(sf.page, 'Undo');
  await waitFor(() => !territoryOf(api, person), {
    timeout: 300_000,
    interval: 10_000,
    message: 'Undo to take the person out of the territory'
  });
  await sf.expectHealthy(testInfo);
});

test.describe('Run Log', () => {
  test('Territory: a Preview run shows in the Run Log', async ({
    sf,
    org,
    api,
    data
  }, testInfo) => {
    test.slow();
    skipUnlessInOrg(org, ADMIN_APP, 'Territory_Management');
    skipUnlessInOrg(org, RUN_LOG_APP, RUN_LOG);
    const since = sinceNow();
    data.sweep(
      'Territory Run rows made by this test',
      `SELECT Id FROM ${RUN_LOG} WHERE Kind__c = 'Territory Run' AND CreatedDate >= ${since}`
    );
    territoryFor(api, data);

    // Preview changes no record, so nothing needs undoing.
    await sf.open(ADMIN_APP, PAGE);
    const main = sf.main();
    await main.locator('[data-id="preview"]').getByRole('button').click();
    await waitFor(
      async () => {
        await main.locator('[data-id="refresh"]').getByRole('button').click();
        await sf.waitLoaded();
        const newest = main.locator('[data-id="run"]').first();
        return /Done/.test(await newest.innerText().catch(() => ''));
      },
      { timeout: 300_000, interval: 10_000, message: 'the Preview run to finish' }
    );

    await expectInRunLog(sf, api, 'Territory Run', since);
    await sf.expectHealthy(testInfo);
  });
});
