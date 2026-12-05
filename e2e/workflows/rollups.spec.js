// Rollup Builder journey: a rollup defined in the five step builder (the number of people in a
// household, shown in its Employees field), saved and calculated, then recalculated from its row.
// "Only for some records" limits it to this test's household, so no other record is written.

const { test, expect, skipUnlessInOrg } = require('../fixtures');
const { ADMIN_APP, choose, waitFor } = require('../lib/workflow');

test('Rollup Builder: define a rollup, calculate it and recalculate it', async ({
  sf,
  org,
  api,
  data
}, testInfo) => {
  test.slow();
  skipUnlessInOrg(org, ADMIN_APP, 'Rollup_Builder');
  const marker = data.marker;
  const household = api.recordTypeId('Account', 'Household');
  test.skip(!household, 'the Household record type is not in this org');
  data.sweepPeople(marker);
  data.sweep('rollup', `SELECT Id FROM Rollup_Definition__c WHERE Name = '${marker}'`);
  const account = api.create('Account', { Name: `${marker} Household`, RecordTypeId: household });
  api.createMany('Contact', [
    { FirstName: 'Rae', LastName: marker, AccountId: account },
    { FirstName: 'Roy', LastName: marker, AccountId: account }
  ]);
  const accountName = api.one(`SELECT Name FROM Account WHERE Id = '${account}'`).Name;

  await sf.open(ADMIN_APP, '/n/Rollup_Builder');
  const main = sf.main();
  await main.locator('[data-id="new-rollup"]').getByRole('button').click();
  const next = main.locator('[data-id="next"]').getByRole('button');

  // 1. Where should the number appear? Account, Employees.
  await choose(main.locator('[data-id="target-object"]'), /^Account\b/);
  await choose(main.locator('[data-id="target-field"]'), /Employees/);
  await next.click();
  // 2. What should be counted? Contacts by their Account.
  await choose(main.locator('[data-id="source"]'), /Contact, by Account ID/);
  await next.click();
  // 3. How should it be calculated? Count.
  await choose(main.locator('[data-id="aggregate"]'), /^Count/);
  await next.click();
  // 4. Which records count? Every contact; only this test's household is written.
  const onlyFor = main.locator('[data-name="targetFilterJson"]');
  await onlyFor.locator('[data-id="add-condition"]').getByRole('button').click();
  const condition = onlyFor.locator('[data-id="condition"]');
  await expect(condition).toHaveCount(1);
  await choose(condition.locator('lightning-combobox[data-role="field"]'), /^Account Name$/);
  // Choosing a field sets the comparison to its first, "equals": only the value is typed.
  await expect(condition, 'the condition stays after its field is chosen').toHaveCount(1);
  const value = condition.locator('lightning-input[data-role="value"] input');
  await value.fill(accountName);
  await value.press('Tab');
  await expect(onlyFor.locator('[data-id="sentence"]')).toContainText(accountName);
  await next.click();
  // 5. Check and save.
  await expect(main.locator('[data-id="maintains"]')).toBeVisible();
  await main.locator('[data-id="name"] input').fill(marker);
  await main.locator('[data-id="save-and-calculate"]').getByRole('button').click();
  await expect(main.getByText(/Rollup saved/).first()).toBeVisible({ timeout: 60_000 });

  const employees = () =>
    api.one(`SELECT NumberOfEmployees FROM Account WHERE Id = '${account}'`).NumberOfEmployees;
  await waitFor(() => employees() === 2, {
    timeout: 240_000,
    interval: 10_000,
    message: 'the household to show 2 people'
  });

  // A third person, then Recalculate on the rollup's row.
  api.create('Contact', { FirstName: 'Ria', LastName: marker, AccountId: account });
  const row = main.locator('[data-id="rollup-row"]').filter({ hasText: marker });
  await expect(row).toHaveCount(1);
  await row.getByRole('button', { name: 'Recalculate', exact: true }).click();
  await expect(main.getByText(/Recalculation started/).first()).toBeVisible({ timeout: 60_000 });
  await waitFor(() => employees() === 3, {
    timeout: 240_000,
    interval: 10_000,
    message: 'the recalculated household to show 3 people'
  });
  await sf.expectHealthy(testInfo);
});
