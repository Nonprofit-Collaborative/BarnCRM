# BarnCRM Admin and Data Management

## Purpose

The administrator's tools beyond Core, in one optional package for both editions: Org
Optimizer (Data Quality, Field Usage with picklist use, the Data Dictionary with the AI
Readiness export, Errors and Access Explorer, plus its storage and unused setup findings in
Core's Org Checkup),
Advanced Reporting, Address Verification and the Migration Assistant. Install it from Module
Manager. Without it, Core runs as before and its pages that link here hide the link.

Each area keeps its own catalog row (`BarnCRM_Module.OrgOptimizer`, `Reporting`,
`AddressVerification`, `Migration`, all in Core), its own setup class (`<Area>PostInstall`, which
Finish Setup runs by name) and its own permission sets. The package's post-install script is
`OrgOptimizerPostInstall`, which runs every area's setup.

## Depends on

- BarnCRM Core

No other module. A module's own Org Checkup checks and fixes stay in that module, behind
Core's `HealthCheckExtension` and `HealthCheckFixExtension` seams. Module objects that Advanced
Reporting reads are read by name at run time, and a module's Migration Kit ships in that module
and is found as a `Migration_Kit__mdt` row, so any mix of modules works.

## Org Optimizer

- Objects: `Field_Utilization_Snapshot__c` (the saved field usage counts, cleared after Field
  Utilization Retention Days by `FieldUtilizationCleanup`, a `RecordCleanupExtension`) and
  `Archived_Record__b` (the archive big object). Its settings are fields of Core's BarnCRM
  Settings.
- Apex: `OrgOptimizerObjectChecks`, the page controllers (`OrgOptimizerPageController`, which
  reads Core's Error Log tile and last Org Checkup run for the Overview badges,
  `DataHygieneController`, `FieldUtilizationController`, `DataDictionaryController`,
  `AccessExplorerController`) and their services (among them `PicklistUsageService` and
  `AutomationInventoryService`), `OrgOptimizerHealthCheckExtension` (a `HealthCheckExtension`
  that adds the storage findings of `OrgOptimizerStorageChecks` and the unused setup findings of
  `OrgOptimizerSetupChecks` to Org Checkup), and `OrgOptimizerPostInstall`.
- LWC: `orgOptimizer` (the page) and the section components. Its Org Checkup tile and list
  item open Core's `Org_Checkup` tab.
- Custom metadata: the Org Optimizer section's Setting Definitions (thresholds, retention, the
  Error Log link).
- Permission sets: `Org_Optimizer_Admin` (BarnCRM Admin holders: every section) and
  `Org_Optimizer` (Staff, Read Only, Record Finder and Export, Bulk Editor and Bulk Delete holders:
  the Org Checkup badge, and Data Quality for Record Finder and Export Records holders).
- Tab: `Data_Hygiene` (label Org Optimizer). Labels: the files only this package reads.

### Archive and Backup

Backup Sets (on demand and scheduled), Archive Rules (to Files, the big object or off
platform) and Archived Records with restore, on the `Archive_And_Backup` tab, opened from Data
Manager's tiles. Bulk delete, Archive by Query and Record Finder stay in Core; this package calls them.

- Apex: `BackupSetService`, `BackupSetSchedule`, `BackupSetController`, `ArchiveRuleService`,
  `ArchiveRules`, `BigObjectArchiveJob`, `ArchiveRestoreJob`, `ArchiveBackupGate`, `ArchiveViewerService`, `ArchiveController`,
  `OffPlatformArchiveDestination` and the nightly steps, record cleanup and erasure extensions
  they register in the `OrgOptimizer` catalog row.
- LWC: `archiveAndBackup` (the tab), `backupSets`, `archiveRules`, `archivedRecords`.
- Custom permission: `Manage_Archive`. Permission set: `Archive_Admin`, an add-on offered on
  the Access page (listed in `Access_Add_Ons__c` on its catalog row) for someone who is not a BarnCRM Admin; the
  tab is then reached from the App Launcher.
- Setting Definitions: Backup Runs Kept, Remove Files Copy After Sending, Skip Backup Before
  Archive (section Org Optimizer).

### Advanced Duplicates

Similar-name pairing in the duplicate scan, Auto-Merge of exact matches and Merge Records (any
BarnCRM object), on the `Advanced_Duplicates` tab, opened from Duplicate Manager's More
Duplicate Tools. Duplicate Manager, its review list, the merge rules and the person and
household merges stay in Core.

- Apex: `FuzzyPairing` (a `DuplicatePairSource`), `AutoMergeService`, `AutoMergeJob`,
  `AutoMergeController`, `GenericMergeService`, `GenericMergeController`.
- LWC: `advancedDuplicates` (the tab), `autoMergePanel`, `genericMerge`.
- Setting Definitions: Fuzzy Name Match, Exact Match For Auto-Merge, Turn On Merge Records
  (section Duplicate Manager).

## Advanced Reporting

Dashboards inside BarnCRM, one for each module installed. A widget reaches fields across
lookups and related records, totals related records per row, and groups and charts its rows; a
dashboard's filters reach every widget. Everything runs as the viewing person, so each person
sees totals of only the records they can read. In beta.

- Objects: none.
- Apex: `ReportingQueryService` (context, object list, run, page; user mode, binds only, every
  object, field and function allow-listed by describe), `ReportingPostInstall`.
- LWC: `reportingModel` and `reportingChartModel` (framework-free definition, filter, totals,
  scan and chart logic), `reportingHome` (the Advanced Reporting tab), `reportingDashboard`,
  `reportingView`, `reportingChart`, `reportingRange`. Filters use Core's `filterDocument`.
- Permission sets: `Reporting_Admin`, `Reporting_Staff`, `Reporting_Read_Only`.
- Tab: `Advanced_Reporting`. Setting Definition: `Reporting_Page` (section Advanced Reporting).
- Static resources: `BarnHelp_Reporting` (help text), `BarnReporting_Templates` (the Board
  Governance, Giving Overview, Scholarships and Awards and Volunteers dashboards).

## Address Verification

Checks United States `Address__c` records with the organization's own Smarty account (it has a
free plan) and writes Verification Status and Latest Verified Date, plus the standardized
street, city, state and postal code when Apply Corrections is on. BarnCRM holds no key. Setup
and use: [Admin Guide, Address Verification](../../docs/admin-guide/address-verification.md).

- Settings `Address_Verification_Settings__c` in BarnCRM Settings, Addresses, with the Smarty
  connection state (no secret).
- `AddressVerifier`: the Smarty lookups and the writes.
- `AddressVerificationHandler`: registry row `Address_Verification` on `Address__c`.
- `AddressVerificationJob`: the on-save queued job, the nightly batch and Verify Waiting
  Addresses.
- `AddressVerificationController` and `c/addressVerificationSetup`: the Address Verification
  Setup tab.
- Org Checkup extension, nightly step provider, access sync and post-install.
- External Credential `Barn_Smarty` (principal `Barn_Smarty_Key`, parameters `AuthId`,
  `AuthToken`), shipped with no value, and the Named Credential of the same name. Apex merges the
  keys into a header and never reads them.
- Permission sets `Address_Verification_Admin` (the setup tab and credential access) and
  `Address_Verification_User` (credential access only, for lookups on save; assigned in Setup).

## Migration Assistant

The one-time tools that move an org into BarnCRM from another product in the same org: the
Migration Assistant, which runs Migration Kits step by step on the Import engine, and Adopt NPSP
Households and Convert Nonprofit Cloud Households, which make existing household accounts
BarnCRM households in place. In beta.

- Fields on Core objects: `Import_Batch__c.Migration_Journal__c` and `Migration_Step__c` (the
  run and step a data job loads), `Merge_Journal__c.Kit__c` (a run's kit). Runs and adoptions
  are Job Run records, listed in Job History.
- Apex: `MigrationKitService` (kits, a run's view, actions, the source reader),
  `MigrationStageBatch` (stages a source into an Import Batch), `MigrationController`,
  `NpspHouseholdAdoptionService`, `NpspHouseholdAdoptionBatch` (adopt and undo),
  `NpspHouseholdAdoptionController`, `MigrationPostInstall`, and `NpcHouseholdSource`, the
  Nonprofit Cloud household source Core's `NpspHouseholdSource.forKey` finds by name (it reads
  the native household objects only by describe and dynamic queries), so Core and this package
  convert Nonprofit Cloud households without BarnCRM Nonprofit.
- LWC: `migrationHome` (the Migration Assistant tab), `migrationAssistant` (one kit's steps,
  verification and retire checklist), `npspHouseholdAdoption` (the NPSP and Nonprofit Cloud
  household panels).
- Custom metadata: kit `NPSP_People` with templates `NPSP_Migration_Relationships`,
  `NPSP_Migration_Affiliations` and `NPSP_Migration_Addresses` (destination records are
  Core's); kit `NPC_Households` (its extension is `NpcHouseholdSource`); Setting Definition `Migration_Assistant_Page` (Settings, Integrations).
- Permission set: `Migration_Admin` (given to BarnCRM Admin holders).
- Tab: `Migration_Assistant`. Static resource: `BarnHelp_Migration`. Labels: `Migration`.

## Stays in Core

Org Checkup, whole: its seams (`HealthCheckService`, `HealthCheckExtension(s)`,
`HealthCheckFixExtension`, `HealthCheckFixes`, `HealthCheckSkew`), so module checks compile
against Core alone, the runner, Core's checks, `HealthCheckController`, `HealthCheckLastRun`,
`healthCheckPanel` and its `Org_Checkup` tab; `BarnInstallCheck.runHealthCheck`;
`OrgLimitReader` (the admin digest reads limits too); Field History; the Error Log tile; the
Home page's Needs Attention card (`hubNeedsAttention`); the Org Checkup badge
(`healthCheckBadge`); and the Help catalog entries and labels that Core and other modules also
use. For migration: `MigrationKitExtension` and `MigrationCheck` (the seam a module's kit
implements), `Migration_Kit__mdt`, `NpspHouseholdSource` (NPSP detection and the Household
Upkeep guard), `HouseholdWriter.saveAdoptionChanges`, and `IntegrationAppService` (which other
products are installed: the kits this package offers, and Org Checkup's note about an installed
app that overlaps a BarnCRM module, whose fix opens the Migration Assistant while this package is
installed).
