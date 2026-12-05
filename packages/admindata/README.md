# BarnCRM Admin and Data Management

## Purpose

The administrator's tools beyond Core, in one optional package for both editions: Org
Optimizer (with Health Check and its fixes, Data Quality, Field Utilization, Picklist Usage,
the Data Dictionary, the AI Readiness export, Storage, Unused Setup and Access Explorer),
Advanced Reporting, Address Verification and the Migration Assistant. Install it from Module
Manager. Without it, Core runs as before and its pages that link here hide the link.

Each area keeps its own catalog row (`BarnCRM_Module.OrgOptimizer`, `Reporting`,
`AddressVerification`, `Migration`, all in Core), its own setup class (`<Area>PostInstall`, which
Finish Setup runs by name) and its own permission sets. The package's post-install script is
`OrgOptimizerPostInstall`, which runs every area's setup.

## Depends on

- BarnCRM Core

No other module. A module's own Health Check checks and fixes stay in that module, behind
Core's `HealthCheckExtension` and `HealthCheckFixExtension` seams. Module objects that Advanced
Reporting reads are read by name at run time, and a module's Migration Kit ships in that module
and is found as a `Migration_Kit__mdt` row, so any mix of modules works.

## Org Optimizer

- Objects: `Field_Utilization_Snapshot__c` (the saved field use counts, cleared after Field
  Utilization Retention Days by `FieldUtilizationCleanup`, a `RecordCleanupExtension`) and
  `Archived_Record__b` (the archive big object). Its settings are fields of Core's BarnCRM
  Settings.
- Apex: `HealthCheckRunner` (every check, in order; Core's `HealthCheckRun` seam),
  `HealthCheckController` and `HealthCheckLastRun`, the checks (`HealthCheckAccessChecks`,
  `HealthCheckHouseholdChecks`, `HealthCheckOrgShapeChecks`, `HealthCheckSettingsChecks`,
  `OrgOptimizerObjectChecks`), the page controllers (`DataHygieneController`,
  `FieldUtilizationController`, `DataDictionaryController`, `OrgOptimizerSetupController`,
  `OrgOptimizerStorageController`, `AccessExplorerController`) and their services (among them
  `PicklistUsageService` and `AutomationInventoryService`), the Health Check reads
  `UserAccessSelector` and `PersonLinkOrphanSelector`, and `OrgOptimizerPostInstall`.
- LWC: `orgOptimizer` (the page), `healthCheckPanel` and the section components.
- Custom metadata: the Org Optimizer section's Setting Definitions (thresholds, retention, the
  Health and Error Log links).
- Permission sets: `Org_Optimizer_Admin` (BarnCRM Admin holders: every section) and
  `Org_Optimizer` (Staff, Read Only, Find and Export, Bulk Update and Bulk Delete holders:
  Health Check to read, and Data Quality for Find and Export Records holders).
- Tab: `Data_Hygiene` (label Org Optimizer). Labels: the files only this package reads.

### Archive and Backup

Backup Sets (on demand and scheduled), Archive Rules (to Files, the big object or off
platform) and Archived Records with restore, on the `Archive_And_Backup` tab, opened from Data
Manager's tiles. Bulk delete, Archive by Query and Find stay in Core; this package calls them.

- Apex: `BackupSetService`, `BackupSetSchedule`, `BackupSetController`, `ArchiveRuleService`,
  `ArchiveRules`, `BigObjectArchiveJob`, `ArchiveRestoreJob`, `ArchiveBackupGate`, `ArchiveViewerService`, `ArchiveController`,
  `OffPlatformArchiveDestination` and the nightly steps, record cleanup and erasure extensions
  they register in the `OrgOptimizer` catalog row.
- LWC: `archiveAndBackup` (the tab), `backupSets`, `archiveRules`, `archivedRecords`.
- Custom permission: `Manage_Archive`. Permission set: `Archive_Admin`, an add-on offered on
  the Access page (an `Access_Add_On__mdt` row) for someone who is not a BarnCRM Admin; the
  tab is then reached from the App Launcher.
- Setting Definitions: Backup Runs Kept, Remove Files Copy After Sending, Skip Backup Before
  Archive (section Org Optimizer).

### Advanced Duplicates

Similar-name pairing in the duplicate scan, Auto-Merge of exact matches and Merge Records (any
BarnCRM object), on the `Advanced_Duplicates` tab, opened from Duplicate Matching's More
Duplicate Tools. Duplicate Matching, its review list, the merge rules and the person and
household merges stay in Core.

- Apex: `FuzzyPairing` (a `DuplicatePairSource`), `AutoMergeService`, `AutoMergeJob`,
  `AutoMergeController`, `GenericMergeService`, `GenericMergeController`.
- LWC: `advancedDuplicates` (the tab), `autoMergePanel`, `genericMerge`.
- Setting Definitions: Fuzzy Name Match, Exact Match For Auto-Merge, Turn On Merge Records
  (section Duplicate Matching).

## Advanced Reporting

Reports and dashboards built inside BarnCRM. A report reaches fields across lookups and related
records, totals related records per row, and groups and charts its rows; a dashboard puts up to
12 reports under shared filters that reach every widget. Everything runs as the viewing person.
In beta.

- Objects: none. Saved reports and dashboards are Salesforce Files (`.barnreport`, `.barndash`)
  holding JSON.
- Apex: `ReportingQueryService` (object and field lists, run, page; user mode, binds only,
  every object, field and function allow-listed by describe), `ReportingLibrary` (list, load,
  save, share and delete the files, all user mode), `ReportingPostInstall`.
- LWC: `reportingModel` and `reportingChartModel` (framework-free definition, filter, totals,
  scan and chart logic), `reportingHome` (the Advanced Reporting tab), `reportingBuilder`,
  `reportingDashboard`, `reportingView`, `reportingChart`, `reportingFieldPicker`,
  `reportingRange`, `reportingShare`. Filters use Core's `filterBuilder` and `filterDocument`.
- Custom permission: `Reporting_Save` (save, share, delete).
- Permission sets: `Reporting_Admin`, `Reporting_Staff`, `Reporting_Read_Only`.
- Tab: `Advanced_Reporting`. Setting Definition: `Reporting_Page` (section Advanced Reporting).
- Static resources: `BarnHelp_Reporting` (help text), `BarnReporting_Templates` (dashboard
  templates).

## Address Verification

Checks `Address__c` records with the organization's own Smarty or Google account and writes
Verification Status and Latest Verified Date, plus the standardized street, city, state and
postal code when Apply Corrections is on. No provider is bundled and BarnCRM holds no key.
Setup and use: [Admin Guide, Address Verification](../../docs/admin-guide/address-verification.md).

- Settings `Address_Verification_Settings__c` in BarnCRM Settings, Addresses, with the
  connected provider (no secret).
- `AddressVerifier`: the Smarty and Google lookups and the writes.
- `AddressVerificationHandler`: registry row `Address_Verification` on `Address__c`.
- `AddressVerificationJob`: the on-save queued job, the nightly batch and Verify Waiting
  Addresses.
- `AddressVerificationController` and `c/addressVerificationSetup`: the Address Verification
  Setup tab.
- Health Check extension, nightly step provider, access sync and post-install.
- External Credentials `Barn_Smarty` (principal `Barn_Smarty_Key`, parameters `AuthId`,
  `AuthToken`) and `Barn_Google_Address` (principal `Barn_Google_Address_Key`, parameter
  `ApiKey`), shipped with no value, and Named Credentials of the same names. Apex merges the
  keys into headers and never reads them.
- Permission sets `Address_Verification_Admin` (the setup tab and credential access) and
  `Address_Verification_User` (credential access only, for lookups on save; assigned in Setup).

## Migration Assistant

The one-time tools that move an org into BarnCRM from another product in the same org: the
Migration Assistant, which runs Migration Kits step by step on the Import engine, and Adopt NPSP
Households and Convert Nonprofit Cloud Households, which make existing household accounts
BarnCRM households in place. In beta.

- Fields on Core objects: `Import_Batch__c.Migration_Journal__c` and `Migration_Step__c` (the
  run and step a data job loads), `Merge_Journal__c.Kit__c` (a run's kit). Runs and adoptions
  are Run Log rows.
- Apex: `MigrationKitService` (kits, a run's view, actions, the source reader),
  `MigrationStageBatch` (stages a source into an Import Batch), `MigrationController`,
  `NpspHouseholdAdoptionService`, `NpspHouseholdAdoptionBatch` (adopt and undo),
  `NpspHouseholdAdoptionController`, `MigrationPostInstall`.
- LWC: `migrationHome` (the Migration Assistant tab), `migrationAssistant` (one kit's steps,
  verification and retire checklist), `npspHouseholdAdoption` (the NPSP and Nonprofit Cloud
  household panels).
- Custom metadata: kit `NPSP_People` with templates `NPSP_Migration_Relationships`,
  `NPSP_Migration_Affiliations` and `NPSP_Migration_Addresses` (destination records are
  Core's); Setting Definition `Migration_Assistant_Page` (Settings, Integrations).
- Permission set: `Migration_Admin` (given to BarnCRM Admin holders).
- Tab: `Migration_Assistant`. Static resource: `BarnHelp_Migration`. Labels: `Migration`.

## Stays in Core

The Health Check vocabulary and seams (`HealthCheckService`, `HealthCheckExtension(s)`,
`HealthCheckFixExtension`, `HealthCheckRun`, `HealthCheckFixes`, `HealthCheckSkew`), so module
checks compile against Core alone; `BarnInstallCheck.runHealthCheck`, which reports
`available` false without this package; `OrgLimitReader`
(the admin digest reads limits too); Field History; the Error Log tile; the Home page's Health
Check tile (`hubHealthCheck`) and the badge it shares with this package's page
(`healthCheckBadge`); and the Help catalog entries and labels that Core and other modules also
use. For migration: `MigrationKitExtension` and `MigrationCheck` (the seam a module's kit
implements), `Migration_Kit__mdt`, `NpspHouseholdSource` (NPSP detection and the Household
Upkeep guard), `HouseholdWriter.saveAdoptionChanges`, and the Integrations page, which shows
Start Migration only while this package is installed.
