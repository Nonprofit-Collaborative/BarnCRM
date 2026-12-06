# BarnCRM Nonprofit

The package is `BarnCRM Nonprofit` in `sfdx-project.json` and lives in `packages/nonprofit`. It
holds six areas, each with its own module catalog row, settings section, permission sets, help
catalog and post-install class, so each is turned on and off on its own in the Module Manager:

| Area | Catalog key | App |
|---|---|---|
| Fundraising | `Giving` | BarnCRM Fundraising |
| Volunteers | `Volunteers` | BarnCRM Volunteers |
| Programs | `Programs` | BarnCRM Programs |
| Logic Model Builder | `LogicModels` | none (record pages and BarnCRM Console) |
| Grants | `Funders` | BarnCRM Grants |
| Grantmaking (Scholarships and Awards) | `Scholarships` | BarnCRM Grants |

Every user-visible place calls the Giving area BarnCRM Fundraising (short name Fundraising), and
the Funders area BarnCRM Grants; API names, class names and developer names keep `Giving` and
`Funders`. Nonprofit Edition.

## Depends on

- BarnCRM Core
- BarnCRM Rollup Builder

Not on any standard or Nonprofit Cloud object: the package installs and runs on a Platform-only
org and on an org without Nonprofit Cloud.

## Post-install script

`NonprofitPostInstall` implements `InstallHandler` and runs each area's own post-install class in
catalog order (`GivingPostInstall`, `VolunteersPostInstall`, `ProgramsPostInstall`,
`LogicModelsPostInstall`, `FundersPostInstall`, `ScholarshipsPostInstall`). Each area's class
adds its key to Core's setup marker, and Finish Setup finds it by the area's catalog key. One
area failing is written to the Error Log and never stops the others.

`GivingPostInstall` calls `RollupService.ensureDefaultsDuringInstall`, which creates the giving
rollup definitions this package ships and leaves every definition already in the org exactly as
the administrator left it, and `AutomationControl.ensureDefaultsDuringInstall`, which creates the
Automation page's switches, the gift syncs' among them. Core cannot do this on the package's
behalf: Core installs first, and its own post-install call skips every giving row because the
objects those rows name are not in the org yet.

## Fundraising

Gifts, funds and allocations, commitments (pledges and recurring gifts) and installments, soft
credits, tributes, matching gifts, appeals, thank-yous and receipts, giving rollups and
dashboards, and gift batches.

- **Objects:** `Gift__c`, `Gift_Allocation__c`, `Fund__c`, `Appeal__c` and the rest of the
  Fundraising objects, plus the giving rollup target fields on Account and Contact.
- **Settings:** the `Giving_Settings__c` group; every setting is read through
  `ModuleSettings` by its Setting Definition name (or `SettingsService` by group and key), and
  run state (last runs, Books Closed Through) goes through `GivingState`.
- **Services:** `GiftService` (household derivation, default allocations, allocation totals,
  refunds and write-offs), the selectors that hold every query, and `GiftController`.
- **Automation:** one trigger per object, each calling the Core dispatcher, with a handler
  registered in `Automation_Registry__mdt` so an administrator can switch it off from the
  console.

Admin guides: [gifts](../../docs/admin-guide/gifts.md),
[funds](../../docs/admin-guide/funds.md), [appeals](../../docs/admin-guide/appeals.md),
[refunds](../../docs/admin-guide/refunds.md).

### Gift Syncs, Integrations and Nonprofit Cloud

Standard objects (Opportunity, Campaign, CampaignMember, OpportunityContactRole) and Nonprofit
Cloud objects (GiftTransaction and its designations, household groups and relations) are reached
only by name through describe and dynamic SOQL, never as an SObject type, a static query or a
metadata field. Each feature is off by default and reports itself unavailable where its object
does not exist, so the package installs where those objects do not.
`scripts/ci/check-standard-objects.sh` allows these names only in the classes listed in it.

- **Inbound gift API.** `InboundGiftResource` (REST, `POST .../v1/gifts`) and
  `InboundGiftAction` (the Record Inbound Gift Flow action), both thin over
  `InboundGiftService`, which checks each gift through `InboundGiftRequest`. `InboundGift` and
  `InboundGiftResult` are the request and result. These four are the package's only `global`
  classes and are permanent. Contract: `docs/api/inbound-gift-api.md`. Permission
  set: `Inbound_Gifts` (both classes and every record grant).
- **Accounting export.** Permission set: `Accounting_Export`, which also reads the gift,
  allocation and fund fields the file shows. See `docs/admin-guide/accounting-export.md`.
- **Access.** `Salesforce_Records_Sync` opens Campaign Sync, Opportunity Sync and Gift
  Transaction Sync, in the Connections section of the `fundraisingSettings` page
  (`FundraisingSettingsController` says which sections and tools apply); `Inbound_Gifts` is the integration user's set. Both are
  listed in `Access_Add_Ons__c` on the Giving catalog row.
- **Campaign sync.** The `Campaign_Sync` automation on Appeal (`CampaignSyncTriggerHandler`
  over `CampaignSyncService`) copies each appeal to a Campaign before it is saved, and stores the
  link in `Appeal__c.Campaign_Id__c`. `CampaignSyncBatch` is Sync all appeals, started from the
  `campaignSync` page. Off until the `Mirror_Campaign_Sync_Enabled` setting is switched on.
  See `docs/admin-guide/campaign-sync.md`.
- **Opportunity Sync.** The `Opportunity_Mirror` automation on Gift
  (`OpportunityMirrorTriggerHandler` over `OpportunityMirrorService`) copies each gift to its
  Opportunity before it is saved, in Gifts to Opportunities, and stores the link in
  `Gift__c.Opportunity_Id__c`. `OpportunityMirrorBatch` is Run now and the nightly run
  (`OpportunityMirrorSchedulable`); in Opportunities to Gifts it makes gifts through
  `OpportunityGiftService`. `OpportunityMirrorReconciliation` compares a date range. Off until
  the `Mirror_Opportunity_Mirror_Direction` setting is chosen. Shared pieces with Campaign
  sync are in `MirrorSync`. See `docs/admin-guide/opportunity-mirror.md`.
- **Gift Transaction Sync.** Copies each received gift to a Nonprofit Cloud Gift
  Transaction, with designations for funds that carry a `Gift_Designation_Id__c`, in runs only:
  `GiftTransactionMirrorBatch` is Run Now and the nightly run (`GiftTransactionMirrorSchedulable`,
  01:35), over `GiftTransactionMirrorService`. The link is `Gift__c.Gift_Transaction_Id__c`.
  Every Nonprofit Cloud object is named only in `GiftTransactionMirrorSchema` and resolved
  through describe; tests use its stand-ins. Off until
  the `Mirror_Gift_Transaction_Mirror_Direction` setting is chosen and a start date is set.
  See `docs/admin-guide/gift-transaction-mirror.md`.
- **Migration kits.** `NpspGiftsKit` and `NpcGiftsKit` (gifts) and `NpcRelationsKit`
  (Nonprofit Cloud relationships and affiliations), with their Migration Kit and Import
  Template Default rows. The Nonprofit Cloud household source and its kit ship in BarnCRM Admin
  and Data Management, beside the household conversion. See `docs/admin-guide/migrating-from-npsp.md`,
  `docs/admin-guide/migrating-from-nonprofit-cloud.md` and
  `docs/admin-guide/nonprofit-cloud-households.md`.
- **Nightly and Org Checkup.** `GivingNightlyJobProvider` adds the two mirror runs to BarnCRM
  Nightly Jobs; `GivingHealthCheckExtension` adds `GiftMirrorHealthChecks`, which reports a
  stalled run, and `NpcHouseholdHealthCheck`, the Nonprofit Cloud household drift report.
  `MirrorSettingsWriter` records each run as Giving run state. Help text is in
  `BarnHelp_Giving.json`.

## Volunteers

Volunteer profiles, jobs, shifts, sign-ups, hours, and skills.

## Programs

Programs, the services they offer, and the people enrolled in them, attendance and
service delivery, private case notes, intake and eligibility fields with the
Programs Settings page, the participant privacy preset, and the program dashboard
with a person's last service, the program roster import template, participant
service plans with goals and steps, cohorts, scheduled sessions, mass enrollment and
attendance per session, counts of people served without names, referrals in and
out and eligibility screening rules. Admin guide: `docs/admin-guide/programs.md`.

## Logic Model Builder

Logic models the organization builds itself: inputs, activities, outputs, outcomes (short,
intermediate and long term) and impact, the assumptions between them, and indicators with a
baseline and a target and result per period. Separate from Programs on purpose: a model may name
a program by its record identifier (text), resolved by describe.

- Objects: `Logic_Model__c`, `Logic_Model_Element__c`, `Logic_Model_Link__c`,
  `Assumption_Evidence__c`, `Indicator__c`, `Indicator_Period__c`.
- The **Logic Model Builder** panel (`logicModelBuilder`) on the Logic Model record page, with its
  framework-free rules module `logicModelRules` and the thin controller
  `LogicModelBuilderController`.
- The **Logic Model Report** (`logicModelReport`) at the bottom of the builder: report,
  CSV and printable HTML worked out by `logicModelRules`; no Apex, nothing stored.
- Permission sets Logic Model Builder Admin, Staff and Read Only, given by role through
  `LogicModelsAccessSync`.
- Indicator sources: `IndicatorSourceService`, the
  batch `IndicatorResultsBatch` (system mode, `without sharing`), the nightly
  `IndicatorResultsScheduler` registered with Core through `LogicModelsNightlyJobProvider`, and
  the Core import template **Indicator Results** (`Import_Template_Default.Indicator_Results`),
  made at install by `LogicModelsPostInstall`.

## Grants

Funder pipeline (grants applied for and awarded), reporting requirements and deadlines with
reminders, government award fields, multi-year award schedules, restricted fund tracking, the
Grant Calendar, an answer library, requirements linked to logic model outcomes, funder report
templates and Grants Home. A grant may name a program and a Fundraising fund by record identifier
(text), resolved by describe.

- Objects: `Grant__c`, `Grant_Requirement__c`, and the custom setting `Funders_Settings__c`.
- The **Grant Pipeline** tab (`grantPipeline`), with its framework-free module
  `grantPipelineModel` and the thin controller `GrantPipelineController`; the program picker
  (`grantLinkedRecord`, kind Program, `GrantProgramController`) on the Grant record page.
- The morning reminder job (`GrantReminderScheduler`, `GrantReminderBatch`).
- `Grant_Payment__c`, an award's schedule, with the Payment Schedule card (`grantSchedule`,
  framework-free `grantScheduleModel`, `GrantScheduleController`) on the Grant record page.
- `Grant_Fund_Entry__c`, a restricted grant's ledger, kept in step with received payments
  by `GrantPaymentService.syncLedger`; the Fund card (`grantLinkedRecord`, kind Fund, `GrantFundController`,
  `GrantFundService`) on the Grant record page.
- The **Grant Calendar** tab (`grantCalendar`, framework-free `grantCalendarModel`,
  `GrantCalendarController`), reading the same rows as Upcoming Deadlines through
  `GrantDeadlineSelector`.
- `Grant_Answer__c`, the answer library (`grantAnswerLibrary`, framework-free
  `grantAnswerModel`), reading and stamping answers through Lightning Data Service.
- The Logic Model Outcomes card on a requirement (`grantOutcomes`, `GrantOutcomeController`,
  `GrantOutcomeService`), resolved by describe.
- Funder report templates: Core `Document_Template__c` rows of Kind Funder report, registered
  through Core's `DocumentTemplateProvider` seam (`FundersDocumentTemplates`), with their shipped
  `Document_Template_Default__mdt` row, merged in the browser by the Funder Report card
  (`grantReport`, framework-free `grantReportModel`, `GrantReportController`).
- The **Grants Home** tab (`Funders_Board`, `fundersBoard`, framework-free `fundersBoardModel`,
  `FundersBoardController`).
- Permission sets Grants Admin, Staff and Read Only, given by role through `FundersAccessSync`.

## Grantmaking (Scholarships and Awards)

Grantmaking for organizations that give money: programs and cycles, applications through BarnCRM
Form Builder, rubric reviews with reviewer panels, awards and letters, disbursements recorded only
(BarnCRM moves no money), conditions, recipient reports and the applicant portal template. Form Builder
and portals are used when installed, through Core's `FormAttachmentExtension` and
`PortalActionExtension` seams.

- Objects: `Award_Program__c`, `Award_Cycle__c`, `Award_Application__c`,
  `Application_Review__c`, `Award__c`, `Award_Payment__c` (Disbursement),
  `Award_Requirement__c`, settings `Scholarships_Settings__c`.
- Permission sets `Scholarships_Admin`, `Scholarships_Staff`, `Scholarships_Read_Only`, given by
  `ScholarshipsAccessSync`; custom permission `Scholarships_Manage`. Each shows BarnCRM Grants,
  which lists the Scholarships pages after the grant pages.
- Settings in the Grantmaking (Scholarships and Awards) section of BarnCRM Settings; help text in
  `BarnHelp_Scholarships`.

## Testing It Alone

```bash
npm run check:apex
sf code-analyzer run --workspace packages --rule-selector Recommended --severity-threshold 2
```

Deploy Core, Rollup Builder and then this package (`scripts/org/deploy-packages.sh`). The
Campaign sync, Opportunity Sync and Gift Transaction Sync tests check that nothing happens on
an org without Campaign, Opportunity or Nonprofit Cloud, and exercise the copy where they exist.
