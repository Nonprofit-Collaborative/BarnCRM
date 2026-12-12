# Browser Workflow Tests

Automated journeys that click through each package's main task the way staff do, in a real
browser signed in to a test org. They sit beside the browser smoke tests
(every page opens clean) and before the manual scripts in this guide: a journey that fails here
needs fixing before its manual scripts are worth running.

The tests are in `e2e/workflows/`, one file per package or area. They run on a scratch org with
every package deployed, such as a scratch org (Enterprise Edition, namespace `barn`), as a user who
holds every BarnCRM permission set. The same tests run with or without a namespace: every name
goes through `e2e/lib/names.js`.

## Setting Up the Test Org

Once per org, before the first run, give the test user what an admin gives staff:

- **In an org that installed the packages** (rather than deployed the source): click **Start
  BarnCRM** in Getting Started, give the test user the BarnCRM Admin role in its **Access** step,
  and add each module's pages to the BarnCRM apps as the Module Manager lists. Without
  the role, the account record types are refused and the module pages stay hidden; without the
  app entries, a module page with no app of its own opens BarnCRM Home instead.

- **The BarnCRM Account record types.** BarnCRM's role permission sets give only the Organization Account record type
  (see [Households](../admin-guide/households.md) and
  [BarnCRM Settings](../admin-guide/barncrm-settings.md)), and the tests make household and
  organization accounts. Assign a permission set of the org's own that grants Household and the
  record type chosen for organizations (in that scratch org, `E2E_Account_Record_Types`, which grants
  Household and BarnCRM_Organization).
- **Campaign Sync and the Opportunity Sync.** Assign the permission set Salesforce Records Sync
  (`Salesforce_Records_Sync`, which shows Campaign Sync and Opportunity Sync in the Connections
  section of Fundraising Settings), then
  in BarnCRM Settings, Fundraising, turn on Keep a Campaign for every appeal and set Opportunity sync direction to Gifts to Opportunities. Without these, the two Mirror tests skip.

The receipt test fills in Organization legal name (BarnCRM Settings, Organization) when it is
blank, because a receipt states who issued it, and empties it again afterwards.

## How to Run

```bash
bash scripts/org/run-e2e.sh <alias>               # smoke and workflow tests
bash scripts/org/run-e2e.sh <alias> --workflows   # workflow tests only
bash scripts/org/run-e2e.sh <alias> --smoke       # smoke tests only
bash scripts/org/run-e2e.sh <alias> --workflows -g "Giving"   # one area (Playwright -g)
```

`--smoke` and `--workflows` pick a Playwright project (`smoke`, `workflows`) from
`playwright.config.js`; anything after them goes to Playwright. A workflow test may take up to
seven minutes (background jobs are polled, never waited on blind); the whole set takes about
45 to 70 minutes. The summary lists failures, skips with their reasons, and any test data a test
could not delete.

Only point it at a scratch or test org: the tests create, change and delete records there.

## The Rules Every Test Follows

- **Its own data.** Each test makes what it needs, through the page for the step being tested
  and through the API for the rest, and names every record with a run marker (`Zze2e` and a few
  letters and digits) so its records are found again.
- **Clean up.** Each test deletes what it made after it runs, pass or fail, and puts back any
  setting it changed. What it could not delete is listed in the summary with the marker, under
  "Test data not cleaned up".
- **Independent.** No test needs another to have run first. Each skips, with the reason, when
  its package, tab or permission is not in the org.
- **No email, no callouts.** No test sends an email or calls a service outside the org. The
  thank-you test uses a letter rule only; Payments, Address Verification and the Integration Builder
  tests never press a button that would reach a processor, provider or endpoint, and Address
  Verification skips if a provider is connected.
- **Records through the sf CLI.** Setup, checks and cleanup use `e2e/lib/api.js`, which runs the
  sf CLI with the run's org alias. It never reads, prints or stores a session id, token or URL.

## What Each Test Covers

| File | Test | Journey |
|---|---|---|
| `core.spec.js` | A new person gets a household | New contact on the Contacts tab; a household is made and shows on the person's page. |
| | Import a small contact list | Super Importer: People and Organizations, the contact list template, a three row CSV made in the test, Check Columns, Preview (nothing written), Import; three people, each in a household. |
| | Find and merge a duplicate pair | Two households with the same name and address; Duplicate Manager, Scan for Duplicates, Refresh until the pair is listed, Merge Households; one household left, holding the member. |
| | Change a setting and put it back | BarnCRM Settings, General, Limits and Retention, Days to keep Error Log entries: change, save, see it after reopening, put it back and see that hold. |
| | Custom metadata row | BarnCRM Settings, General, Custom Metadata: Add a History Fields row (named with the marker) for `Address__c.Seasonal_End_Day__c`, Save; once Salesforce applies it, Archive it from its row menu. |
| | Match source | Duplicate Manager, Matching Logic, Add: a source on Contact (Asst. Phone, Account ID, Phone), Save; once applied, turn it off with its switch. |
| | Import Files and Undo | Data Manager, Import Files: a zip made in the test (a manifest and one text file for the test person), Dry Run, Load; one file on the person; Undo from Recent loads; the file is gone. |
| `giving.spec.js` | Gift batch | A batch with a control total; two lines (Add Line, donor picker, amount), Save, Create Gifts; two gifts for the total. |
| | Issue a receipt | Issue Receipt on a gift; the receipt row and number. |
| | Letter thank-yous | Queue new gifts for thank-yous on, a letter rule matching only the test gift's amount; Download Letters to Merge, Mark as Sent; the gift reads Acknowledged. |
| | Quick Gift Entry | The Quick Gift Entry utility in BarnCRM Fundraising: donor, amount typed, Check, Save; one gift of 42. |
| | Close an ask as won | Ask Pipeline card menu, Close Ask, Won with a gift (the defaults), Check, Save; the ask is Won and holds a gift of its amount. |
| | New Commitment | New on Commitments: donor, a 1,200 pledge in 4 monthly payments from today; the preview shows the payments before saving; Save opens the commitment. |
| | Gift allocations | Edit Funds on a gift of 100: two of the test's funds at 60 and 40, Save; two allocations. |
| | Stewardship plan template | Fundraising Settings, Stewardship Plans: New Plan (name, minimum amount typed), Save; Add Step (subject, days after start typed), Save; the template and its step. |
| | Job History: statement run | A year end statement run for 2001 (no gifts, so no statement is issued); the run appears on the Job History tab and in its Job Runs list view as Receipt Run. |
| | Job History: thank-you run | A letter run as above; the run appears in Job History as Thank-You Run. |
| `volunteers.spec.js` | Job, shift, sign-up | New Volunteer Job on its tab, a shift on it, Add Sign-Up on the shift; one sign-up for the person. |
| `forms.spec.js` | Publish and submit | A draft form asking name and email; Publish in the Form Builder; Fill In tab, Submit; a submission and the person it added. |
| `events.spec.js` | Ticket type and attendee | An event; Tickets, New Ticket Type; Registrations, New Registration on that ticket; one registration for the person. |
| `programs.spec.js` | Enroll | Enroll Someone on a program's Program Roster; one Enrolled enrollment. |
| | Service delivery log | A program with a service and two enrolled people. Attendance tab: one Present for 2, one Excused Absence, Save; then a session's page: Mark All Present, Save; the deliveries, and the session Held. |
| `funders.spec.js` | Move a grant | Grant Pipeline card menu, Move to Applied; the grant is Applied. |
| `memberships.spec.js` | Renew | Renew on a current membership; a new term from the day after the old one ends, opened on the page. |
| `scholarships.spec.js` | New award program | New Award Program on Scholarships Home; the program saved as a Scholarship. |
| `projects.spec.js` | Project from a template | Projects Home, the Salesforce Implementation template, a name, Create; a Planned project with its phases. |
| | Timesheet | Approve timesheets before time counts on (put back after); Timesheet, Add Row for the test's project, hours typed on two days, Save; two time entries. |
| `governance-hub.spec.js` | Publish a policy | Publish on a draft policy; Active, version 1, an effective date. |
| `payments.spec.js` | Payments Setup | Test mode shown; Schedule Processing pressed if processing is not scheduled; scheduled. |
| `portal-builder.spec.js` | New portal | New Portal on Portal Builder Home; saved Inactive and listed on the home page. |
| `logic-models.spec.js` | Add a part | Add to the first column of the org's logic model (an org holds one; made only when there is none) in the Logic Model Builder; the part is there after reopening. |
| `rollups.spec.js` | Define and recalculate | New Rollup: Account, Employees; Contacts by Account; Count; only the test household; Save and Calculate Now; the count shows; a third person, Recalculate, the new count shows. |
| `connector.spec.js` | Create and delete a connection | New Connection, Bearer Token, a `.invalid` base URL and a placeholder key; Connection created; Delete; Connection deleted. |
| `reporting.spec.js` | Open a dashboard | The first dashboard on the home opens with its widgets; Back returns to the list. Skipped when no dashboard applies. |
| `migration.spec.js` | Migration Assistant | With kits: open the first and see its steps, then Back. With none (no NPSP, DLRS or Nonprofit Cloud): the empty state, with no kit to start. |
| `org-optimizer.spec.js` | Org Checkup | Run Org Checkup (or Run Again); findings in groups; reopened, the page shows the last run's time. |
| | Field Usage | Field Usage section, Contact: the fields are counted; Save; the counts saved as snapshots (deleted after). |
| `address-verification.spec.js` | An address waits as Unverified | Address Verification Setup shows Smarty Not connected and Verify Waiting Addresses unavailable; an address saved on a household reads Unverified. |
| `mirror.spec.js` | Campaign Sync | Keep a Campaign for every appeal on; Campaign Sync, in the Connections section of Fundraising Settings, says it is on; a new appeal gets its Campaign. Skipped when the org has no Campaign Sync. |
| | Opportunity Sync | Opportunity sync direction Gifts to Opportunities; Opportunity Sync, in the same section, shows the direction; a new gift gets a won Opportunity for its amount. |

## Job History Tests

Receipt and thank-you runs are Job Run records (Core's `Job_Run__c` object, with
a Kind field naming the run). Each of the two Job History tests starts a run, finds its row,
opens the Job History tab in BarnCRM Fundraising and sees the run listed, then opens the list
view for its kind (Receipt Runs, Thank-You Runs), sees the row listed, and opens it. They skip
when the Job History tab is not in the org.

## Screens That Send JSON Text

In a namespaced org, Salesforce fills an Apex-class parameter of an `@AuraEnabled` method with
empty values, so these screens send their input as JSON text instead (CI's
`check-aura-param-types.py` keeps new ones from taking a class). Each has a test above that saves
through it on a scratch org, with numbers typed the way people type them: Quick Gift Entry, Close
Ask, New Commitment (preview and save), Edit Funds, Stewardship Plans (template and step),
the Custom Metadata manager, Matching Logic, Import Files, Field Usage, the Timesheet and
the service delivery log (day and session). The Rollup Builder's save is covered by the Rollup
Builder test.

## What Is Not Tested Here, and Why

- **Gift Transaction Sync:** it needs Nonprofit Cloud, which that scratch org does not have.
- **Public form page:** a public form needs a Salesforce Site; the Form Builder test submits from the
  form's Fill In tab instead.
- **Live payments, address lookups and Integration Builder calls:** they reach outside the org. See the
  manual scripts in [Payments](payments.md), [Address Verification](address-verification.md) and
  [BarnCRM Integration Builder](connector.md).
- **Emailed thank-yous:** the thank-you test uses a letter rule and never presses Send Emails Now.
- **Campaign Sync and the Opportunity Sync skip** when the page says the org or user cannot use
  them (for example, the running user is not a Marketing User, which Campaigns need).

## What a Failed Cleanup Leaves

When cleanup fails, the summary names the test, the marker and what was left. Delete records
whose name or last name holds the marker. The things a test can leave behind:

| Test | Can leave |
|---|---|
| Household, Import, Duplicates, and every test that makes a person | Contacts with the marker as last name, their households and household memberships |
| Import | Import batch and rows for the file `<marker>.csv`, and the stored file |
| Change a setting | Days to keep Error Log entries at 364 or 365 instead of its value before |
| Gift batch | The batch, its lines and its two gifts (a batch whose gifts were created may refuse deletion) |
| Issue a receipt | The receipt, its PDF and the gift (a receipted gift is locked); Organization legal name left as `Zze2e Test Nonprofit` when it was blank |
| Letter thank-yous, Job History thank-you run | The letter rule (named with the marker), the gift, its thank-you, the run and its letter file; Queue new gifts for thank-yous left on |
| Job History statement run | The run row (a 2001 run with no statements) |
| Volunteers | The job (named with the marker), its shift and the sign-up |
| Form Builder | The form (named with the marker), its version and the submission |
| Events | The event (named with the marker), its ticket type, registration and attendee |
| Programs | The program and the enrollment; for the service delivery log also its service, session and deliveries |
| Custom metadata row, Match source | A custom metadata row cannot be deleted: each test archives (turns off) its row named with the marker, so an archived History Fields row and an off match source stay after every run. A run stopped before that leaves the row on: archive it in BarnCRM Settings, General, Custom Metadata, or turn it off in Duplicate Manager, Matching Logic |
| Import Files | The load (named `<marker>.zip`) and the file on the test person, when the test stopped before Undo |
| Quick Gift Entry, Close an ask, Gift allocations | The gift and its allocations; the ask; the two funds `<marker> Alpha` and `<marker> Beta` |
| New Commitment | The commitment and its payments |
| Stewardship plan template | The template named with the marker and its step |
| Field Usage | Contact counts saved during the test |
| Timesheet | The project and its time entries; Approve timesheets before time counts left on |
| Funders | The grant and the funder organization `<marker> Foundation` |
| Memberships | The level, both terms |
| Scholarships, Portal Builder | The award program or portal, named with the marker |
| Logic Model Builder | The part named with the marker on the org's logic model (and the model, when the test made it) |
| Projects | The project, its phases and tasks |
| Governance Hub | The policy document |
| Rollup Builder | The rollup (named with the marker); the test household's Employees value |
| Integration Builder | The connection (named with the marker) with its Named and External Credentials |
| Mirror | The appeal and its Campaign, or the gift and its Opportunity; the sync setting left on |

Some tests change org state on purpose and leave it: Payments schedules payment processing when
it was not scheduled (it belongs to a working setup), Org Optimizer stores the newest Health
Check result, and the custom metadata and match source tests each leave an archived row (above). The letter thank-you tests mark every letter waiting in the queue as sent, not only
the test gift's, so run them on a scratch org whose waiting letters do not matter.
