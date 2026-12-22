# Browser Smoke and Workflow Tests (Playwright)

A Playwright suite that opens BarnCRM in a real browser, signed in to a scratch
org. The smoke tests check that every page loads clean; the workflow tests click through each
package's main task the way staff do. They catch what Jest and Apex tests cannot: a page that
fails in Lightning itself (a tab that does not open, a component that throws on load, an Apex
call a page makes that fails in a real org, an error toast or "Sorry to interrupt" panel), and a
journey that breaks between the page, Apex and a background job.

It runs locally only, like the org gate. CI never runs it: it needs a signed-in org.

## What It Covers

- `e2e/smoke.spec.js`: for every BarnCRM Lightning app (`packages/*/main/default/applications/`)
  and every tab in it, opens the tab inside that app (`/lightning/app/c__<App>/n/<Tab>` for a
  Lightning page tab, `/o/<Object>/list` for an object tab; names carry the namespace in a
  namespaced org, see below). It checks that the app is the one shown, the main region loads (visible, holds text, no spinner, content stopped changing), no
  error toast, error alert, "Sorry to interrupt", "Something went wrong" or Lightning component
  error panel shows, and no console error names a BarnCRM component. The list comes from the
  metadata, so it never drifts. Skipped, with the reason in the summary: an app or tab not in
  the org (module not deployed), a tab hidden for the running user (feature off), and the
  Salesforce-only Reports and Dashboards tabs.
- `e2e/newer-pages.spec.js`: deeper checks for the newer pages: Advanced Reporting home and
  its dashboards, Advanced Reporting under Data in BarnCRM Settings, Payments Setup,
  and Org Checkup showing Run Remaining Checks exactly when a run left
  checks. Nothing in the smoke tests saves a record; opening pages is the only change they make.
- `e2e/workflows/*.spec.js`: the workflow tests, one file per package or area, about 30
  journeys (a household, an import, a duplicate merge, a gift batch, a volunteer sign-up, a form
  published and filled in, and one main task for every other package). Each makes its own
  records, named with a run marker, and deletes them afterwards. The list, what each covers,
  what is skipped and what a failed cleanup leaves:
  [Browser workflow tests](../testing-guide/browser-workflow-tests.md).

### Automated Accessibility Checks

The smoke tests also run axe-core (`@axe-core/playwright`) on every BarnCRM page they open:
each app's home and every page tab (`/n/`). `e2e/lib/accessibility.js` (`expectAccessible`)
runs only the WCAG 2.1 A and AA rules, and only inside BarnCRM's own components, so
Salesforce's header, navigation and footer are never judged. A serious or critical violation
fails the test, with the rule, impact and element named. Minor and moderate violations do not
fail; they are attached to the test as an `accessibility` annotation. A page with no BarnCRM
component on it (an object list view) is not checked. To check a page in a new spec, call
`await expectAccessible(sf, testInfo)` after the page has loaded. Automated rules catch only
part of what a person with a disability meets: the manual scripts in the
[Testing Guide](../testing-guide/accessibility-and-mobile.md) still apply.

The two suites are Playwright projects in `playwright.config.js`: `smoke` (every spec outside
`e2e/workflows/`) and `workflows` (up to seven minutes a test, for background jobs).

### Writing a Workflow Test

- Take the fixtures from `e2e/fixtures.js`: `sf` (the page), `org` (what the org holds), `api`
  (records through the sf CLI, `e2e/lib/api.js`) and `data` (the test's marker and cleanup list,
  `e2e/lib/workflow.js`). List `sf` before `data`, so cleanup runs while the page is still open.
- Start with `skipUnlessInOrg(org, <app>, <tab>)`. Name every record with `data.marker`.
- Make what the journey needs with `data.create` (deleted afterwards) or `api.create` plus a
  `data.sweep` that finds it by the marker. Register cleanup in the order records were made:
  it runs in reverse, so children go before their parents. Change a setting only with
  `useSetting`, which puts it back.
- Do the step under test through the page: role and label locators where Lightning gives them,
  a component's `data-id` attributes otherwise. Poll background jobs with `waitFor` (a few
  minutes at most); never sleep a fixed time.
- Check the outcome on the page and in the records (`api.query`, `api.get` for a namespaced
  field), then call `sf.expectHealthy(testInfo)`.
- Never send email or call out of the org, and never read or print a session id, token or URL.
  `e2e/lib/api.js` uses only the sf CLI with the run's alias; keep it that way.

Console errors that do not name a BarnCRM component are listed in the summary, not failed.
Salesforce's own noise is dropped first; the list, with the reason for each, is `PLATFORM_NOISE`
in `e2e/lib/lightning.js`. Add to it only for a message seen on a page with no BarnCRM code.

## How to Run

```bash
npm install                                  # once: installs @playwright/test
npx playwright install chromium              # once per machine, if the browser is missing
bash scripts/org/run-e2e.sh barn-sales       # every test: smoke and workflows
bash scripts/org/run-e2e.sh barn-sales --smoke       # smoke tests only
bash scripts/org/run-e2e.sh barn-sales --workflows   # workflow tests only
bash scripts/org/run-e2e.sh barn-sales -g "Fundraising"   # extra arguments go to Playwright
```

The workflow tests create, change and delete records: run them on a scratch org (`barn-ns` for
the namespaced, every package run) and never on a sandbox with real data. The summary also lists
any test data a test could not clean up, with its marker.

The alias is any sf CLI alias for a test org whose default user has the BarnCRM admin permission
sets, where BarnCRM is turned on (Getting Started, Turn On BarnCRM), a default fund is set and
the default user's profile has the Household record type visible (no BarnCRM permission set gives
it, by design; the household merge and rollup tests create households through the API).
`scripts/org/create-scratch-org.sh` does all of this; for an older test org, run
`scripts/org/turn-on-barncrm.apex` and `scripts/org/grant-household-record-type.sh <alias>`.
An org gate deploys with no post-install steps, so an org whose modules arrived through
`run-org-tests.sh` has no starting fund: run `new GivingPostInstall().runSetup(UserInfo.getUserId());`
as anonymous Apex before loading sample data (with sample data already loaded, remove it first). Use `barn-sales` for development runs; never point it at a production org or a sandbox
you have not been cleared to open. The script prints a pass, fail and skip count, the skip
reasons, and each failure. Full results are in `e2e-results/results.json`, with a screenshot of
each failure under `e2e-results/artifacts/`. The smoke tests take a few minutes on `barn-sales`;
the workflow tests take about 30 to 45 minutes.

The same suite runs on a namespaced org (the org that owns the namespace, or one with the
managed packages installed). Global setup reads BarnCRM's namespace from the org (the namespace
of the `NamespaceUtil` class; none for a plain source deploy), or from `E2E_NAMESPACE` when that
is set (an empty value forces none), and `e2e/lib/names.js` turns every repository name into
the org's spelling: `<ns>__<App>` in app URLs, `<ns>__<Tab>` and `<ns>__<Object>__c` in tab and
object paths, `<ns>__` page state keys and `<ns>-` component tags. Specs pass repository names
to `sf.open`, `sf.openApp` and `skipUnlessInOrg`, and qualify anything else with `sf.names`.

A failure is a finding: report it or fix the product. Never weaken an assertion to make a run
pass.

## The Session URL Rule

Sign-in uses `sf org open --url-only` inside the test runner (`e2e/global-setup.js`). That URL
carries a live session id, so:

- never print, log or write it to a file, a test title, a screenshot name or a report;
- traces and video stay off in `playwright.config.js` (a trace records every request);
- the saved browser session, `e2e-results/.auth/<alias>.json`, holds session cookies: it is
  gitignored with the rest of `e2e-results/`; never commit, attach or share it.

Errors from the sign-in step are rethrown with every URL removed. Keep it that way when you
change it.
