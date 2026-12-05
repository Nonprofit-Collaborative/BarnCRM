# BarnCRM Testing Guide

Applies to: BarnCRM main at 815c00ddc. Pre-release: no package version exists yet; this tracks the newest code on main.

Manual, step-by-step test scripts for checking a build in a scratch org or sandbox, feature by
feature. Written for a tester: the project owner or a pilot org admin. Start with
[Before you test](before-you-test.md).

> **Not for production orgs:** BarnCRM is in pilot. We do not recommend installing pilot or testing versions in a production Salesforce org. Test in a sandbox, a free Developer Edition org or a scratch org.

**Report a bug or give feedback** through GitHub: open
<https://github.com/Nonprofit-Collaborative/BarnCRM/issues/new/choose> and choose the bug report
template. [SUPPORT.md](../../SUPPORT.md) says what to include, and
[Report a failure](before-you-test.md#report-a-failure) says how to fill it in from a test
script. Never include donor or other personal data. Report a security problem privately, as
[SECURITY.md](../../SECURITY.md) describes.

## How This Relates to the Automated Tests

Four layers check every build.

| Layer | What it is | What it proves |
|---|---|---|
| Apex test gate | `scripts/org/run-org-tests.sh <alias>` deploys the checked-out commit and runs every Apex test class in it (about 3,500 tests), then posts the result to GitHub as the commit status the merge rule requires. | Logic: triggers, services, rollups, validation, sharing, permission checks in code. |
| Browser smoke tests | `bash scripts/org/run-e2e.sh <alias>` opens every tab of every BarnCRM app in a real browser and checks it loads with no error panel, toast or BarnCRM console error, plus a few deeper checks on the newest pages. It works unchanged on a namespaced org: it reads the namespace from the org. | That every page opens clean in Lightning. Run it before the manual scripts: a page it fails on is not ready for manual testing. |
| Browser workflow tests | The same command also runs `e2e/workflows/`: about 30 journeys that click through each package's main task the way staff do (save a household, import a file, post a gift batch, sign up a volunteer, publish and fill in a form, and so on), each making its own records and deleting them afterwards. See [Browser workflow tests](browser-workflow-tests.md). | That the main task of each package works end to end in a real org, on a page and through its background job. A journey it fails on needs fixing before its manual scripts run. |
| Manual scripts (this guide) | A person follows numbered steps in a real org and compares what they see with the expected result. | What the gate cannot see: that pages, tabs, buttons and labels are there and say the right thing, that setup flows work end to end, that a user without a permission set is refused in the UI, that undo really puts data back as a person sees it, and that pages work with a keyboard and on a phone. |

Run the gate first. A build that fails it is not ready for manual testing. Scale and the full
mobile audit are separate from these scripts.

## Script IDs

Each script is `T-<AREA>-NN`, numbered from 01 within its page, for example `T-GIFT-04`. An ID
is never reused for a different test. A script added later takes the next free number on its
page, even if that puts it out of reading order.

## Pages

| Page | Area code | Scripts | Covers |
|---|---|---|---|
| [Before you test](before-you-test.md) | | | Test org, modules, sample data, test users, editions, recording and reporting results |
| [Browser workflow tests](browser-workflow-tests.md) | | | The automated journeys in `e2e/workflows/`: how to run them, what each covers, what is skipped and why, and what a failed cleanup leaves behind |
| [Installing](installing.md) | INST | 5 | The install pre-check (edition, Apex, labels, objects, name collisions, test fit), the production test list, the release destructive manifest, the package upgrade test plan, and checks by hand after a real package upgrade |
| [People and households](people-and-households.md) | HH | 23 | Households, members, naming and greetings, merge and split, preferred phone, interactions, record pages, record types, adopting NPSP households, the engagement score |
| [Addresses](addresses.md) | ADDR | 21 | Address records, primary address, the Address Updates setting, Move the Household Here and Give This Address to Members, seasonal addresses and the nightly swap, address history (status, dates, former addresses, undeliverable), Address Card Fields and the addresses of deleted records |
| [Relationships and affiliations](relationships-and-affiliations.md) | REL | 13 | Two-sided relationships, affiliations, primary affiliation, turning shipped types off, hiding while off |
| [Apps and Navigation](apps-and-navigation.md) | APP | 18 | The nine BarnCRM console apps, who sees each, their tabs, module pages in them, full list views behind the Households and Organizations tabs, the Account Tabs setting, every module app opening on its home |
| [Settings and Module Manager](settings-and-module-manager.md) | SET | 38 | BarnCRM Settings console, Access, Module Manager, editions, automation control, the Automation tab, its inventory, scan and deactivate tool, home page, organization address, values from Setup, Integrations, People and Households and boxes, keeping a shown default, blank text settings, Finish Setup, save cues, Health and Error Log links, narrow screens, name pattern parts |
| [Setup Assistant](setup-assistant.md) | SA | 11 | First-run setup, edition choice, Setup Assistant steps, sample data load and remove |
| [Imports](imports.md) | IMP | 28 | Import wizard, templates, row rules, matching (including match sources), several sheets, two-part headings, best guesses for near spellings, several objects in one file, new fields from a column, undo, row retention, correcting and retrying rows, the field picker, Import Files from a zip, saved maps on Check Columns, Check Columns drawn by the Mapper |
| [Migration Assistant](migration-assistant.md) | MIG | 12 | The Migration Assistant tab of the optional Migration package and Core without it, detected apps and Start Migration on the Integrations page (one button per kit), a kit's steps in order, tool steps, verification, retire checklist, administrators only, NPSP detection, the NPSP People and Addresses kit, the NPSP Gifts and Soft Credits kit, the Nonprofit Cloud Gifts and Soft Credits kit, the Nonprofit Cloud Relationships and Affiliations kit, the Nonprofit Cloud Households kit |
| [Find](find.md) | FIND | 11 | Query builder, typed queries, export, saved queries, summaries, Show More, distance from a place |
| [Grid](grid.md) | GRID | 3 | The Grid tile, a saved query in editable tables, edit and undo, related record tables, saved and shared grids |
| [Data Manager and job history](data-manager-and-job-history.md) | DM | 16 | Data Manager, data jobs and undo, data quality checks, Field Use, picklist value usage and its snapshot history, the Mapper and saved maps |
| [Super Transformer and bulk delete](bulk-update-and-delete.md) | BULK | 24 | Super Transformer runs from Find, bulk delete, edit in Find, undo, the bulk path, Super Transformer, saved step lists, phone format, archive by query, Backup Sets, Apply a Map and copy with steps, scheduled Backup Sets, off-platform backups and archives, archive rules to the big object, archived records, restore and erasure, BarnCRM Archive Admin, the backup before every archive run |
| [Duplicates](duplicates.md) | DUP | 24 | Duplicate scan, review and merge, match sources, similar names, merge rules, auto-merge and its undo, city-only household pairs, Turn On Recommended Rules |
| [Brands](brands.md) | BRAND | 6 | Brands off changes nothing, brands and legal entities with one default, assignments with one primary, brand defaulting and brand-aware receipts, brand visibility groups and shares |
| [Field History](field-history.md) | FH | 3 | Turning Field History on, choosing fields, the Field History card, restore, Automation Control, retention and Health Check |
| [Record Inspector](record-inspector.md) | RI | 3 | Inspect This Record button, the Record Inspector page, a pasted ID or link, search fields, copy an API name, field security and permission |
| [Org Optimizer and Health Check](org-optimizer-and-health-check.md) | HC | 27 | Health Check findings and fixes, Org Optimizer sections, technical debt checks, storage and limits, Data Dictionary and its automation inventory, Access Explorer, Access compare and Modify All report, Field Access Manager, weekly admin summary, Setup Changes, AI-Readiness Export, Where Used and Retire a Field, NPSP households check, Report Subscriptions, BarnCRM permissions on profiles, standard activity actions added after install |
| [Erase a person](erase-a-person.md) | ERASE | 8 | Person erasure, preview, permission |
| [Fundraising: gifts, funds and batches](giving-gifts-funds-batches.md) | GIFT | 26 | Funds, gifts, Quick Gift Entry, in-kind, appeals, gift batches, closed periods, gift import (with the gift templates for other CRMs), splitting a gift across funds, gift and commitment page tabs, Giving at a Glance, stock, planned and donor-advised fund gift details, the Quick Gift Entry donor panel, NPSP funds, levels, recurring donations and engagement plans kit with its parity report, online donation pages |
| [Fundraising: commitments](giving-commitments.md) | COM | 11 | Pledges, recurring gifts, payments, nightly jobs, pledge reminders |
| [Fundraising: asks](giving-asks.md) | ASK | 10 | Ask stages, the Ask Pipeline board, moving and closing asks, gifts and pledges from won asks, reopening (board and ask page), history, read only access, the donor's Next Ask Date from open asks, a person account as one donor |
| [Fundraising: soft credits, tributes and matching](giving-soft-credits-tributes-matching.md) | CRED | 11 | Soft credits, tributes, matching gifts |
| [Fundraising: receipts and acknowledgments](giving-receipts-and-acknowledgments.md) | RCPT | 16 | Receipts, year-end statements, void and reissue, receipt lock, acknowledgments, one-step gift and plan actions, runs on the Run Log |
| [Fundraising: ask cadence](giving-ask-cadence.md) | ASK | 2 | Next Ask Date, nightly reminder task, Who Is Due list |
| [Fundraising: donor scoring](giving-donor-scoring.md) | RFM | 4 | Scores and segment on the donor, cutoffs, segment templates, wealth screening fields and import |
| [Fundraising: refunds and write-offs](giving-refunds.md) | REF | 7 | Refunds and their effect on totals |
| [Fundraising: rollups and dashboards](giving-rollups-and-dashboards.md) | GRD | 10 | Giving totals, recalculation, dashboards and reports, donor segments, Fundraising Home and report charts, recurring donor health |
| [Contact Point Sync](contact-point-sync.md) | CPS | 7 | Copies to Contact Points, BarnCRM as the source, addresses, delete and restore, switches and Pause All, the Copy Existing People page, an org without the Individual object |
| [Address Verification](address-verification.md) | AV | 6 | Settings, write-only keys and Health Check, checks on save, corrections, Smarty and Google, the nightly check and its limit, switching it off |
| [BarnCRM Connector](connector.md) | CN | 35 | Install, app and access, creating Connections of each sign-in kind, the Setup step and Check Again, refusals, Replace Key and the Run Log, Disconnect and Delete, Health Check, recipes, Run History and Retry, Run As, the Flow actions, Where Used, the recipe clock, Schedule and Record Change triggers, retries and pausing, the integration user, the nightly cleanup, scheduled imports inside limits, webhooks in, their refusals, fetch back and Send to Webhook, For Each, Wait and Change Data, versions and Roll Back, Export and Import Recipe, templates, App Poll and its retries, erasing a person's runs, the backup destination |
| [Mirror](mirror.md) | MIR | 20 | Fundraising gift mirrors: Campaign sync, Opportunity mirror (with extra fields through a map), accounting export, Inbound Gift API, Gift Transaction mirror. Mirror: Cases sent to a service provider, Mirror with Core alone, the hourly Case check |
| [Volunteers](volunteers.md) | VOL | 34 | Jobs, shifts, sign-ups, hours and approval, skills, shift reminders and unfilled shift nudges, suggested volunteers, person accounts, moving from V4S, Volunteering at a Glance and the Log Hours tab, New Volunteer Job on Volunteers Home |
| [Programs](programs.md) | PRG | 30 | Moving from PMM, programs, services, enrollments, roster import, the Program Roster panel, a person's Programs card and last service, Programs access, Health Check, sample data, the Service Delivery Log and the delivery rules, intake and eligibility, the Programs Settings page, case notes, participant privacy, the Programs Dashboard, only a person enrolled or served, counts without names, referrals, eligibility screening rules, service plans and goals, cohorts, sessions and attendance per session, no duplicate sessions, the unsaved attendance question, repeating session schedules, program capacity and waitlist, Programs at a Glance, Enroll and the Record Service tab, the Programs Dashboard first run, the roster and the log in step |
| [Forms](forms.md) | FORM | 13 | Forms Home; the Form Builder: steps, questions, records to write, conditions, preview, draft and publish; filling in a form with conditions and answer checks; matching and adding the person; a submission held for review and Process Again; staff and read-only access; publish refusing a missing field; public forms on a Salesforce Site; files and save for later; a paying page through the API; the org-wide cap on visitor emails; personal links expiring |
| [Logic Models](logic-models.md) | LM | 14 | The Logic Model Builder: parts, arrows and assumptions, evidence for assumptions, drag and drop, whose model it is, indicators and periods with progress, staff and read-only access, imported and computed results, the Logic Model Report |
| [Grants](funders.md) | FUN | 23 | Grants Home's first run, grants and their stage dates, the Grant Pipeline board, totals and deadlines, the Grant Calendar, moving and awarding a grant, the program a grant pays for, Grants access, Health Check and sample data, grant requirements, reminder tasks and emails and their settings, Mark Submitted, overdue requirements, award schedules, restricted funds and the Giving fund, government award fields, the answer library, requirements linked to Logic Models outcomes, funder reports from a template, the Board Dashboard, the Grant Finder, application checklists, grant documents, budget versus awarded, renewals |
| [Event Management](events.md) | EV | 30 | Events Home figures and first run, events and their rules, the Events page, Repeat Event, Events access, ticket types and promo codes, the Agenda Builder, speakers, the call for speakers, sponsorship, registrations and the waitlist, reminders, follow-ups and no-shows, the Summit Events import, the event dashboard and conference template, appointments, event volunteers, check-in and QR codes, sample data, gala tables and seating, badges and sign-in sheets, the post-event survey, the event calendar, public event pages and registration |
| [Portal Builder](portal-builder.md) | PB | 18 | Portal Builder Home; sign-in by emailed code, no user enumeration, lockout, the second factor, template pages and edits scoped to the person, staff ending sessions, the volunteer, speaker, donor, board and member templates, donor Pay Online and Update Card, the portal on a WordPress page at phone width and by keyboard |
| [Corporate Hub](corporate-hub.md) | CH | 17 | Corporate Hub Home figures, install and access, templates loaded once, Library Documents and versions, acknowledgments requested and answered, only the person attests, completing a compliance cycle with evidence, agreements renewing and expiring, nightly reminders once per date, board governance, data subject requests and the erasure link, breaches and DPIA reviews |
| [Component Builder](lwc-builder.md) | LB | 7 | Install and access, the builder tab for admins, building on the grid with drag and drop and keyboard moves, preview and save, placing the component and reading as the viewer, lists and report charts, buttons for quick actions and flows, visibility rules, export as LWC source |
| [Advanced Reporting](advanced-reporting.md) | AR | 10 | Install and access, a list report across lookups and related records, totals and charts as the viewer, saving and sharing with people and groups, export, dashboards and their filters, the templates by module installed, large reports, refused requests, dates in the person's time zone and week |
| [Scholarships and Outbound Grants](scholarships.md) | SG | 11 | Scholarships Home figures and New Award Program, install and access, applications from a form with eligibility rules and files, panel assignment and recusal, scoring and the ranked board, decisions and letters, schedules and conditional disbursements, the export, recipient reports, reminders and renewal, the applicant portal, moving from Outbound Funds |
| [Territory Management](territory-management.md) | TM | 6 | Install and access, rules and priority, Preview changes nothing, Assign and Undo, owner routing by round robin, capacity and territory owner, the nightly assignment shipped off |
| [Project Management](projects.md) | PM | 24 | Projects Home figures and New Project, install and access, a project from the Salesforce Implementation template, tasks and progress, a template of your own, health and the Projects at Risk card, time, budget and utilization, Export Billable Time, Draft Status Update, reports, PSA, requests and issues (T-PM-30 on) |
| [Rollup Builder](rollup-builder.md) | RB | 43 | Building, recalculating and switching rollups, standard objects, parity options, export and import, instant totals on other objects, Import From NPSP |
| [Payments](payments.md) | PAY | 11 | Settings and Health Check, scheduling from Payments Setup, write-only keys and the mode check, Stripe and PayPal test payments end to end, partial and full refunds, each event used once and forged events refused, abandoned checkouts, staff and read only access, automatic recurring payments (renewals, failed charges, card updates, cancellations) with Stripe and PayPal, PayPal plans shared per amount and schedule |
| [Memberships](memberships.md) | MEM | 14 | Memberships Home; levels, benefits and access, dates filled on save, renewing by hand, gift and recurring gift renewals, lapse to Grace and Lapsed, reminders, dues paid online, the member directory portal, the Memberships Essentials kit, erasure, certifications and continuing credits, certification expiry, the org's date for every user |
| [Accessibility and mobile](accessibility-and-mobile.md) | A11Y | 10 | Keyboard, focus, screen reader labels, zoom, Salesforce mobile app |

## Smoke List (Every Build, About One Hour)

Run these in this order on one Person Accounts org set up as in
[Before you test](before-you-test.md), all modules deployed and sample data loaded. Some later
scripts use what an earlier one created, so keep the order.

**Core-only real-org sandbox.** Run items 1 to 15 only; skip 16 to 25
(Fundraising, Volunteers and Rollup Builder are not deployed). Set up as in
[Core-only real-org sandbox](before-you-test.md#core-only-real-org-sandbox): Core deployed
with `--core-only`, no sample data, work in the **BarnCRM Console** app, hold **BarnCRM Admin**,
and create the **Zztest** fixture first. Read Garcia as Zztest in every script. Extra
permissions: **BarnCRM Duplicate Review** for item 13 and **BarnCRM Erase People** for item
15 only, removed straight after. Item 15 erases a fixture contact you created (Luis Zztest),
never a real person. For item 3, give and remove the role on the other tester, never a real staff member. Item 1 (T-SA-01) is Skipped if setup was finished already, and its
steps 1 and 2 need a staff user, so run steps 3 to 8 only.
| # | Script | Checks |
|---|---|---|
| 1 | [T-SA-01](setup-assistant.md#t-sa-01-first-run-setup-every-feature-on), steps 3 to 8 | First-run setup, Nonprofit Edition. Run it on the test org the first time you open it, instead of a separate org; ignore the sentence about modules in step 3. |
| 2 | [T-SET-01](settings-and-module-manager.md) | Settings console opens |
| 3 | [T-SET-04](settings-and-module-manager.md) | Give and remove a role on the Access page |
| 4 | [T-HH-01](people-and-households.md) | A new person gets a household |
| 5 | [T-HH-02](people-and-households.md) steps 1 to 3, then [T-HH-07](people-and-households.md) | Add Ben to the Testwell household (T-HH-07 needs him), then merge two households |
| 6 | [T-ADDR-01](addresses.md) | Add a seasonal address |
| 7 | [T-REL-01](relationships-and-affiliations.md) | Two-sided relationship |
| 8 | [T-IMP-01](imports.md) | Import a contact list |
| 9 | [T-IMP-03](imports.md) | Undo an import |
| 10 | [T-FIND-01](find.md) | Build and run a query |
| 11 | [T-BULK-01](bulk-update-and-delete.md) | Super Transformer run from Find |
| 12 | [T-BULK-02](bulk-update-and-delete.md) | Undo a Super Transformer run |
| 13 | [T-DUP-01](duplicates.md) | Duplicate scan |
| 14 | [T-HC-03](org-optimizer-and-health-check.md) | Health Check report (skipped install steps add findings: see the script). Needs BarnCRM Org Optimizer: in a Core-only sandbox, Skipped unless that package was deployed too |
| 15 | [T-ERASE-02](erase-a-person.md) | Erase a person (in a real-org sandbox: only Luis Zztest, with **BarnCRM Erase People** given for this script only) |
| 16 | [T-GIFT-01](giving-gifts-funds-batches.md) | Default fund (later Fundraising scripts need it) |
| 17 | [T-GIFT-04](giving-gifts-funds-batches.md) | Quick Gift Entry |
| 18 | [T-GIFT-08](giving-gifts-funds-batches.md) | Gift batch: enter, balance, post |
| 19 | [T-COM-01](giving-commitments.md) | Pledge and schedule |
| 20 | [T-CRED-01](giving-soft-credits-tributes-matching.md) | Household soft credits |
| 21 | [T-RCPT-01](giving-receipts-and-acknowledgments.md), [T-RCPT-02](giving-receipts-and-acknowledgments.md) | Receipt settings, then issue a receipt |
| 22 | [T-REF-01](giving-refunds.md) | Refund a gift |
| 23 | [T-GRD-01](giving-rollups-and-dashboards.md) | Recalculate giving totals |
| 24 | [T-VOL-02](volunteers.md), [T-VOL-03](volunteers.md) | Create a shift, sign people up |
| 25 | [T-RB-01](rollup-builder.md) | Rollup Builder opens, nightly run scheduled |

T-ERASE-02 and T-REF-01 change sample data that other scripts name; if you go on to the full
list in the same org, run them last or refresh the org first.

## Full Regression List

Every script on every page above, before a release or after a change that touches many areas.
Run Core pages first (People and households through Erase a person), then Fundraising, then Mirror,
Volunteers, Programs, Logic Models, Grants and Rollup Builder, then Accessibility and mobile. Within a page, run in ID order.

Run it on the Person Accounts shape, then repeat the Core pages and the Fundraising pages on the
platform-only shape (Mirror needs Opportunity and Campaign, so skip it there). Scripts that need
their own org (for example T-SA-01 and T-SA-02, which need an org never opened) say so in their
prerequisites.

Two scripts change org state that other scripts are hard to run after: closing an accounting
period (T-GIFT-10) blocks removing sample data, and erasing a person (T-ERASE pages) cannot be
undone. Each page notes this where it applies.

## Keeping This Guide Current

The guide tracks main. A pull request that adds or changes a feature visible in the UI updates
the matching page here in the same pull request, as it does the
[feature catalog](../barncrm-features.md). A new feature area gets a new page and a row in the
table above.
