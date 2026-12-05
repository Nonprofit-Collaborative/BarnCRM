# Admin Guide

Applies to: BarnCRM main at 272b40612. Pre-release: no package version exists yet; this tracks the newest code on main. The page list is in the [Index](#index).

> **Not for production orgs:** BarnCRM is in pilot. We do not recommend installing pilot or testing versions in a production Salesforce org. Use a sandbox, a free Developer Edition org or a scratch org.

## Purpose

One page per feature, written **before** the Lightning web component that implements it,
for Maria.

Maria is the Operations Manager who installs and configures BarnCRM. She is
comfortable with spreadsheets and modern web apps. She has no technical background, no
full-time Salesforce administrator to call, and no budget for a consultant. If she cannot
do the thing by following the page, the feature is not done.

Writing the page first is a design tool, not a documentation chore. The rule is
plain: **write the admin-guide page before the LWC; if the page is hard to write,
the feature is too complicated.** A page that needs six screenshots and a warning box is
telling you to redesign the feature.

The page is also part of the definition of done and part of review:
the reviewer must try the feature as Maria with only this page as instructions.

## Required Page Structure

Every feature page has these four sections, in this order:

### 1. What It Does

Two or three sentences in plain language that fits the reader's organization. What problem
it solves, and for whom. No architecture, no object names.

### 2. How to Turn It On

The exact steps to enable and configure the feature, all of them inside the app. If a
step requires Salesforce Setup, say why it cannot be avoided and link to the Setup
Assistant step that deep-links there. A feature that needs Setup for normal use has not
met the definition of done.

### 3. A Five-Minute Walkthrough

A numbered path from nothing to a working result, with the sample data as the starting
point, that a person can complete in five minutes. This doubles as the manual acceptance
script run before a version is promoted.

### 4. Common Mistakes

The three or four things that actually go wrong, each with how to recognize it and how to
fix it. Write these from what the tests and the walkthrough surfaced, not from
imagination.

## Personas

Use these names. They appear in user stories, in tests, and in
these pages, so that everyone is talking about the same person.

| Persona | Role |
|---|---|
| **Maria** | Operations Manager: installs and configures the package, the administrator |
| **David** | Development Director: runs fundraising, enters gifts, sends receipts |
| **Priya** | Program Coordinator: runs services and volunteers |
| **Tom** | Executive Director: accountable to the board and to funders |
| **Jen** | Board Treasurer or Bookkeeper: reconciles with accounting |
| **Sam** | Contributor: open source developer or administrator who contributes |

## Style Rules

- **Plain language, not Salesforce language.** Use the words the reader's organization
  uses: "household" and "person", not "Account" and "Contact record". A Core page is
  neutral, because Core alone serves organizations that are not nonprofits: no gifts,
  donors, receipts or fundraising unless the passage is marked as applying with Fundraising, and
  no Salesforce product name (NPSP, Nonprofit Cloud) unless the passage is marked as
  applying when that product is in the org. Fundraising pages use giving
  language: "Gift" not "Donation Transaction", "Fund" not "General Accounting Unit",
  "Appeal" not "Campaign".
- **No API names in prose.** Maria never needs to know one. Say "the
  household's formal greeting", not the field's API name. Where a page genuinely must
  name a field for a report builder, put it in a table at the end, not in the
  instructions.
- **No namespace prefixes anywhere**, in prose or in tables.
- **No em dashes.** Use colons, commas, or parentheses.
- **Second person, present tense, active voice.** "Open BarnCRM Settings and choose
  Households."
- **Say what to do, then what you will see.** Every step ends in a result the reader can
  check against.
- **Every error message quoted in the guide matches the message in the product**, word
  for word, so a search finds the page.
- **Screenshots are optional and expensive.** Prefer a clear step. A screenshot that goes
  stale is worse than no screenshot.

## Index

Every page in this folder is listed once, below, grouped by what you are trying to do. A feature that adds a page adds its row here in the same pull request, and the version line is refreshed with it. For a short description of what BarnCRM is and which modules exist, read the [Overview](../overview.md). Staff who use BarnCRM daily (and are not administrators) have the [User Guide](../user-guide/README.md); someone checking a build step by step has the [Testing Guide](../testing-guide/README.md).

The Package column says what has to be installed for the page to apply. BarnCRM Core on its own is the Standard Edition, the full core suite of tools for any organization, so a Core page describes only what every organization has: its wording is neutral, and anything about gifts, donors or receipts on a Core page is marked as coming from Fundraising, and anything about NPSP or Nonprofit Cloud is marked as applying only when that product is in the org.

### Set Up BarnCRM

| Feature | Page | Package |
|---|---|---|
| Installing BarnCRM: supported editions, room needed, install pre-check, production install, upgrades | [installing.md](installing.md) | Every package |
| Pilot checklist: set up, first weeks, reporting what you find | [pilot-checklist.md](pilot-checklist.md) | Every package |
| BarnCRM Apps, Navigation and Setup Checklist | [barncrm-app.md](barncrm-app.md) | Core |
| Setup Assistant | [setup-assistant.md](setup-assistant.md) | Core, with steps from Fundraising |
| Editions | [editions.md](editions.md) | Core |
| Module Manager | [module-manager.md](module-manager.md) | Core |
| Integrations page, detected apps and migration links | [integrations.md](integrations.md) | Core |
| Migration Assistant: the optional Migration package and its tab, kits from another app in the same org, ordered steps, verification, undo, retire checklist, uninstalling when done; adding a kit | [migration-assistant.md](migration-assistant.md) | BarnCRM Migration, kits in modules |
| BarnCRM Settings console | [barncrm-settings.md](barncrm-settings.md) | Core |
| Custom metadata (CMDT Manager) | [custom-metadata.md](custom-metadata.md) | Core |
| Access | [access.md](access.md) | Core (the Fundraising Staff role comes with Fundraising) |
| Automatic access | [automatic-access.md](automatic-access.md) | Core, with policies for Fundraising |
| Troubleshooting: what you see, why and how to fix it, starting with a role that cannot reach people or households | [troubleshooting.md](troubleshooting.md) | Every package |
| Sample data loader | [sample-data.md](sample-data.md) | BarnCRM Sample Data |
| Record pages | [record-pages.md](record-pages.md) | Core |
| What's new after an upgrade | [whats-new.md](whats-new.md) | Core, with notes from any module |
| In-app tips | [in-app-guidance.md](in-app-guidance.md) | Core |
| Brands and Legal Entities: brand records, assignments, brand-aware receipts, receipt numbering per brand, optional brand-restricted visibility | [brands.md](brands.md) | Core, with brand fields in Fundraising, Volunteers, Programs and Portal Builder |

### People, Households and Relationships

| Feature | Page | Package |
|---|---|---|
| Household model | [households.md](households.md) | Core |
| Household members and people stored as person accounts | [household-members.md](household-members.md) | Core |
| Household names and greetings | [household-naming.md](household-naming.md) | Core |
| Household merge and split | [household-merge-split.md](household-merge-split.md) | Core |
| Coexistence mode | [coexistence-mode.md](coexistence-mode.md) | Core |
| Nonprofit Cloud households, Household Model and conversion | [nonprofit-cloud-households.md](nonprofit-cloud-households.md) | Core (guards, Household Model), BarnCRM Migration (the conversion section) and Mirror (conversion source, kit, drift report), only in an org with Nonprofit Cloud |
| Adopt NPSP households | [npsp-households.md](npsp-households.md) | BarnCRM Migration (Core detects NPSP), only in an org with NPSP |
| Relationships | [relationships.md](relationships.md) | Core |
| Affiliations | [affiliations.md](affiliations.md) | Core |
| Addresses and seasonal addresses | [addresses.md](addresses.md) | Core |
| Multiple email addresses on a person | [emails.md](emails.md) | Core |
| Preferred phone on a person | [preferred-phone.md](preferred-phone.md) | Core |
| Interaction notes | [interaction-notes.md](interaction-notes.md) | Core |
| Engagement score (a nightly 0 to 100 score and meter from gifts, hours, events and activity, admin-weighted) | [engagement-score.md](engagement-score.md) | Core (Fundraising, Volunteers and Event Management add their parts) |
| Erase a person | [erase-a-person.md](erase-a-person.md) | Core (Fundraising extension) |

### Data Tools

| Feature | Page | Package |
|---|---|---|
| Data Manager (one place to start a data task, and every job's Undo) | [data-manager.md](data-manager.md) | Core |
| Importing, import undo, matching rules and Load one object | [importing.md](importing.md) | Core |
| Creating a new field from an import | [import-new-fields.md](import-new-fields.md) | Core |
| The Mapper and Saved Maps (one mapping screen, also drawing Super Importer's Check Columns step; maps reused by Super Importer, Super Transformer, the Opportunity mirror and the Connector) | [mapper.md](mapper.md) | Core |
| Super Importer rows: browse, correct and retry import rows | [import-rows.md](import-rows.md) | Core |
| Find and export | [find.md](find.md) | Core |
| Grid and saved grids | [grid.md](grid.md) | Core |
| Super Transformer runs and undo | [bulk-update.md](bulk-update.md) | Core |
| Super Transformer (bulk change without a file or a Find query) | [super-transform.md](super-transform.md) | Core |
| Bulk delete | [bulk-delete.md](bulk-delete.md) | Core |
| Archive by Query (save old records to a file in Files, then delete them; optionally empty the Recycle Bin) | [archive-by-query.md](archive-by-query.md) | Core |
| Backup Sets (saved Find queries saved to files in Files on demand; restore through Load one object) | [backup-sets.md](backup-sets.md) | Core |
| Archive Rules (saved Find queries that move records to Files or the Archived Record big object, now or on a schedule) | [archive-rules.md](archive-rules.md) | Core |
| Import Files (a zip with a manifest loaded into Files linked to records, with dry run and undo) | [files-import.md](files-import.md) | Core |
| Org Optimizer (Data Quality, Field Use, Data Dictionary, Health Check, Errors, Storage and Limits, Unused Setup, Setup Changes, Access Explorer) | [org-optimizer.md](org-optimizer.md) | BarnCRM Org Optimizer |
| Data Quality (the Data Quality section of Org Optimizer) | [data-hygiene.md](data-hygiene.md) | BarnCRM Org Optimizer |
| Duplicates (the Duplicate Matching tab: review and matching logic) | [duplicates.md](duplicates.md) | Core |
| Field Use | [field-utilization.md](field-utilization.md) | BarnCRM Org Optimizer |
| Data Dictionary (the Data Dictionary section of Org Optimizer) | [data-dictionary.md](data-dictionary.md) | BarnCRM Org Optimizer |
| Access Explorer, with Compare Two and the Modify All Report (a section of Org Optimizer) | [access-explorer.md](access-explorer.md) | BarnCRM Org Optimizer |
| Field Access Manager (give or remove Read and Edit across permission sets, with a preview and undo; Access Explorer's Change Field Access view) | [field-access-manager.md](field-access-manager.md) | BarnCRM Org Optimizer |
| Setup Changes (who changed what in Setup, kept beyond 180 days; the Setup Changes section of Org Optimizer) | [setup-changes.md](setup-changes.md) | BarnCRM Org Optimizer (the nightly copy is Core's) |
| Record Inspector (every readable field of one record, on a page of its own opened from record pages) | [record-inspector.md](record-inspector.md) | Core |
| Where Used and Retire a Field (which BarnCRM setup uses a field or object; from the Data Dictionary, Field Use and the Record Inspector) | [where-used.md](where-used.md) | Core |
| Field History (changes to chosen fields of BarnCRM's own objects, beyond 20 fields, with restore) | [field-history.md](field-history.md) | Core |
| AI-Readiness Export (the AI-Readiness Export section of Org Optimizer) | [ai-readiness-export.md](ai-readiness-export.md) | BarnCRM Org Optimizer |

### Automation, Totals and Health

| Feature | Page | Package |
|---|---|---|
| Automation control, automatic pause expiry | [automation-control.md](automation-control.md) | Core |
| Your own version of an automation | [flow-templates.md](flow-templates.md) | Core |
| Rollups | [rollups.md](rollups.md) | BarnCRM Rollup Builder |
| Error Log and error digest | [error-log.md](error-log.md) | Core |
| Health Check | [health-check.md](health-check.md) | BarnCRM Org Optimizer, with findings from Core, Fundraising, Mirror, Rollup Builder and Volunteers |
| Job notifications | [job-notifications.md](job-notifications.md) | Core |
| Nightly jobs | [nightly-jobs.md](nightly-jobs.md) | Core, with jobs from every module |
| Using BarnCRM actions with your own AI assistant | [using-barncrm-actions-with-ai.md](using-barncrm-actions-with-ai.md) | Core, Fundraising |

### Fundraising

| Feature | Page | Package |
|---|---|---|
| Gifts | [gifts.md](gifts.md) | Fundraising |
| Funds | [funds.md](funds.md) | Fundraising |
| Quick gift entry | [quick-gift-entry.md](quick-gift-entry.md) | Fundraising |
| Gift batches | [gift-batches.md](gift-batches.md) | Fundraising |
| Refunds and write-offs | [refunds.md](refunds.md) | Fundraising |
| In-kind gifts | [in-kind-gifts.md](in-kind-gifts.md) | Fundraising |
| Stock, planned and donor-advised fund gifts | [stock-planned-and-daf-gifts.md](stock-planned-and-daf-gifts.md) | Fundraising |
| Commitments | [commitments.md](commitments.md) | Fundraising |
| Soft credits | [soft-credits.md](soft-credits.md) | Fundraising |
| Tributes | [tributes.md](tributes.md) | Fundraising |
| Matching gifts | [matching-gifts.md](matching-gifts.md) | Fundraising |
| Appeals | [appeals.md](appeals.md) | Fundraising |
| Thank-Yous | [acknowledgments.md](acknowledgments.md) | Fundraising |
| Pledge reminders | [pledge-reminders.md](pledge-reminders.md) | Fundraising |
| Receipts and year-end statements | [receipts.md](receipts.md) | Fundraising |
| Donor levels | [donor-levels.md](donor-levels.md) | Fundraising |
| Stewardship plans | [stewardship-plans.md](stewardship-plans.md) | Fundraising |
| Ask pipeline | [ask-pipeline.md](ask-pipeline.md) | Fundraising |
| Ask cadence reminders | [ask-cadence.md](ask-cadence.md) | Fundraising |
| Retention reports | [retention-reports.md](retention-reports.md) | Fundraising |
| Donor segments | [donor-segments.md](donor-segments.md) | Fundraising |
| Recurring donor health | [recurring-donor-health.md](recurring-donor-health.md) | Fundraising |
| Donor scoring | [donor-scoring.md](donor-scoring.md) | Fundraising |
| Wealth screening data | [wealth-screening.md](wealth-screening.md) | Fundraising |
| Posting and closed periods | [posting-and-closed-periods.md](posting-and-closed-periods.md) | Fundraising |
| A donor's giving on their record | [donor-records.md](donor-records.md) | Fundraising |
| Fundraising dashboard | [giving-dashboard.md](giving-dashboard.md) | Fundraising |
| Fundraising Home and report charts | [fundraising-home.md](fundraising-home.md) | Fundraising |
| Importing gifts and donation matching | [gift-import.md](gift-import.md) | Fundraising |

### Mirror (Connections to Other Systems)

| Feature | Page | Package |
|---|---|---|
| Opportunity mirror | [opportunity-mirror.md](opportunity-mirror.md) | Fundraising |
| Gift Transaction mirror | [gift-transaction-mirror.md](gift-transaction-mirror.md) | Fundraising |
| Cases sent to a service provider: Core only, the named credential, the setting, the hourly check and flow action, Provider Requests | [mirror-case-requests.md](mirror-case-requests.md) | Mirror |
| Campaign sync | [campaign-sync.md](campaign-sync.md) | Fundraising |
| Inbound gift API | [inbound-gift-api.md](inbound-gift-api.md) | Fundraising |
| Accounting export | [accounting-export.md](accounting-export.md) | Fundraising |

### Volunteers

| Feature | Page | Package |
|---|---|---|
| Volunteers: install, roles, settings, jobs, shifts, sign-ups, hours, skills, requirements, recurring shifts, letters, dashboard | [volunteers.md](volunteers.md) | BarnCRM Volunteers |

### Programs

| Feature | Page | Package |
|---|---|---|
| Programs: install, roles, programs, services, enrollments, the Program Roster panel; service plans and goals, cohorts, sessions and mass enrollment, service counts without names, referrals, eligibility screening rules | [programs.md](programs.md) | BarnCRM Programs |

### Logic Models

| Feature | Page | Package |
|---|---|---|
| Logic Models: install, roles, the Logic Model Builder, arrows and assumptions, indicators with baselines, targets and results by period, results typed in, imported or computed from a saved query, the Logic Model Report | [logic-models.md](logic-models.md) | BarnCRM Logic Models |

### Grants

| Feature | Page | Package |
|---|---|---|
| Grants: install, roles, grants and their stages, the program a grant pays for, the Grant Pipeline tab | [funders.md](funders.md) | BarnCRM Grants |
| Reporting requirements and deadlines: grant requirements, morning reminder tasks and emails, the Grants settings, overdue requirements in Health Check | [funders.md](funders.md#grant-requirements) | BarnCRM Grants |
| Multi-year award schedules: payments, Build Schedule, Mark Received | [funders.md](funders.md#award-schedules) | BarnCRM Grants |
| Restricted fund tracking: the restricted ledger, its balance, received payments entered for you, the Fundraising fund a grant is booked to | [funders.md](funders.md#restricted-funds) | BarnCRM Grants |
| Deadline calendar: the Grant Calendar tab | [funders.md](funders.md#the-grant-calendar-tab) | BarnCRM Grants |
| Government award fields: funding source, federal agency, Assistance Listing number, award number, indirect cost rate, match | [funders.md](funders.md#government-awards) | BarnCRM Grants |
| Answer and boilerplate library: Grant Answers | [funders.md](funders.md#answer-library) | BarnCRM Grants |
| Link outcomes to grant deliverables: the Logic Model Outcomes card on a requirement | [funders.md](funders.md#outcomes-a-requirement-reports-on) | BarnCRM Grants |
| Funder report merge template: Funder Report Templates | [funders.md](funders.md#funder-report-templates) | BarnCRM Grants |
| Board dashboard: the Grants Home tab | [funders.md](funders.md#the-grants-home-tab) | BarnCRM Grants |
| Contact Point Sync: copying email, phone and addresses to Salesforce Contact Points, the settings, Copy Existing People | [contact-point-sync.md](contact-point-sync.md) | BarnCRM Contact Point Sync |
| Address Verification: the org's own Smarty or Google key, checks on save and nightly, corrections, the nightly limit, Health Check | [address-verification.md](address-verification.md) | BarnCRM Address Verification |

### Forms

| Feature | Page | Package |
|---|---|---|
| Forms: install, roles, Forms Home, the Form Builder (steps, questions, records to write, conditions, preview, publish), filling in a form, matching people and organizations, public forms on a Salesforce Site (Site setup, Health Check checks, processing, integrations), files and save for later, form submissions and Process Again | [forms.md](forms.md) | BarnCRM Forms |

### Event Management

| Feature | Page | Package |
|---|---|---|
| Events: install, roles, the Events page, Repeat Event, the event page; ticket types and promo codes; the Agenda Builder; speakers; the call for speakers; sponsorship; registrations, the waitlist and the Forms link; the event dashboard and templates; appointments; volunteers; check-in and QR codes; settings, reminders, follow-ups and no-shows; the Summit Events import | [events.md](events.md) | BarnCRM Event Management |
| Portal Builder: the integration user and its license, the External Client App, Portal Builder Home, portals and templates, sign-in settings, the WordPress plugin | [portal-builder.md](portal-builder.md) | BarnCRM Portal Builder |

### Corporate Hub

| Feature | Page | Package |
|---|---|---|
| Corporate Hub: install, access, settings, the shipped templates (not legal advice), Library Documents and versions, policy acknowledgments, the compliance calendar and completed cycles, agreements and renewals, data protection (processing activities, data subject requests, breaches), reminders, reports | [corporate-hub.md](corporate-hub.md) | BarnCRM Corporate Hub |

### Payments

| Feature | Page | Package |
|---|---|---|
| Payments: install, roles, the Site, connecting Stripe and PayPal, Payments Setup and keys, test and live mode, processing, payment statuses and refunds, Health Check checks, the seam for module builders | [payments.md](payments.md) | BarnCRM Payments |
| Online giving through Zapier: recipes for Givebutter, Donorbox and similar tools into Fundraising gifts | [online-giving-zapier.md](online-giving-zapier.md) | Fundraising |

### Component Builder

| Feature | Page | Package |
|---|---|---|
| Component Builder: install, access, settings, the grid canvas builder, placing the packaged component, blocks, buttons, visibility rules, export as LWC source, moving components between orgs | [lwc-builder.md](lwc-builder.md) | BarnCRM Component Builder |

### Advanced Reporting

| Feature | Page | Package |
|---|---|---|
| Advanced Reporting (beta): install, access, where reports and dashboards are kept and how sharing works, large data volumes, the dashboard templates, how it relates to Salesforce reports, Grid and Analytics, troubleshooting | [advanced-reporting.md](advanced-reporting.md) | BarnCRM Advanced Reporting |

### BarnCRM Connector

| Feature | Page | Package |
|---|---|---|
| Connections (beta): install, the four sign-in kinds, the Secret URL notice, the one Setup step and Check Again, Check Connection, Replace Key, Disconnect and Delete, access, Health Check, removing it | [connector.md](connector.md) | BarnCRM Connector |

### Project Management

| Feature | Page | Package |
|---|---|---|
| Project Management: install, access, settings, projects, phases, tasks and milestones, templates (Salesforce Implementation, Program Launch, your own), time entries, assignments, budgets, utilization, Export Billable Time, health, status updates, the Projects at Risk card, reports | [projects.md](projects.md) | BarnCRM Project Management |
| Project Management PSA: settings per part, who approves, rate cards, timesheets and approvals, expenses, resources and staffing, billing types and invoices, Pay Online through BarnCRM Payments, financials and recognized revenue, change requests | [projects-psa.md](projects-psa.md) | BarnCRM Project Management |
| Project Management requests and issues: settings, assigning and queues, the request life cycle, shared and internal comments, Create Task and Create Change Request, requesters in the portal, requests from another organization, reports | [projects-requests.md](projects-requests.md) | BarnCRM Project Management |

### Scholarships and Outbound Grants

| Feature | Page | Package |
|---|---|---|
| Scholarships and Outbound Grants: install, access, settings, programs and cycles, eligibility rules, rubrics, reviewer panels and Assign Reviewers, blind review, applications from Forms, the review board and decisions, award letters, disbursements and conditions, the accounting export, recipient reports and renewals, the applicant portal, reports | [scholarships.md](scholarships.md) | BarnCRM Scholarships and Outbound Grants |

### Territory Management

| Feature | Page | Package |
|---|---|---|
| Territory Management: install, access, territories, rules and priority, preview, assign and undo, the nightly assignment; owner routing by territory owner, round robin and capacity | [territory-management.md](territory-management.md) | BarnCRM Territory Management |

### Memberships

| Feature | Page | Package |
|---|---|---|
| Memberships: install, roles, Memberships Home, levels and benefits, membership terms and their status, renewing by hand, from Fundraising gifts and recurring gifts, and online through Payments, lapse handling and reminders, the member directory portal, Memberships Essentials, certifications and continuing credits, erasure | [memberships.md](memberships.md) | BarnCRM Memberships (Fundraising, Payments and Portal Builder optional) |

### Moving From Another System

| Feature | Page | Package |
|---|---|---|
| NPSP import templates | [migrating-from-npsp.md](migrating-from-npsp.md) | Fundraising |
| Nonprofit Cloud import templates | [migrating-from-nonprofit-cloud.md](migrating-from-nonprofit-cloud.md) | Fundraising |
| DonorPerfect, Bloomerang, Little Green Light, Neon, CiviCRM and Raiser's Edge NXT gift templates | [moving-from-another-crm.md](moving-from-another-crm.md) | Fundraising |
| Moving rollups from Rollup Helper by hand | [moving-from-rollup-helper.md](moving-from-rollup-helper.md) | BarnCRM Rollup Builder |
| Moving a pilot to the managed packages | [moving-to-managed-packages.md](moving-to-managed-packages.md) | Every installed package |

## Report a Bug or Give Feedback

If a page here is wrong, missing or unclear, or a feature does not behave as described, open an issue at https://github.com/Nonprofit-Collaborative/BarnCRM/issues/new/choose (a free GitHub account is needed). See [SUPPORT.md](../../SUPPORT.md) for which template to use and what to include, and never post personal or donor data. Report security problems privately, as described in [SECURITY.md](../../SECURITY.md).
