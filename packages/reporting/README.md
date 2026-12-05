# BarnCRM Advanced Reporting

## Purpose

Dashboards inside BarnCRM, in either edition, one for each module installed. A widget reaches
fields across lookups and related records, totals related records per row, and groups and charts
its rows; a dashboard's filters reach every widget. Everything runs as the viewing person, so
each person sees totals of only the records they can read. In beta.

## Depends on

- BarnCRM Core

Module objects (Fundraising, Volunteers, Governance Hub, Scholarships and Outbound Grants and
any other) are read by name at run time, never referenced in code, so any mix of modules works.

## Contents

- Objects: none.
- Apex: `ReportingQueryService` (context, object list, run, page; user mode, binds only, every
  object, field and function allow-listed by describe), `ReportingPostInstall`.
- LWC: `reportingModel` and `reportingChartModel` (framework-free definition, filter, totals,
  scan and chart logic), `reportingHome` (the Advanced Reporting tab), `reportingDashboard`,
  `reportingView`, `reportingChart`, `reportingRange`. Filters use Core's `filterDocument`.
- Permission sets: `Reporting_Admin`, `Reporting_Staff`, `Reporting_Read_Only`.
- Tab: `Advanced_Reporting`. Setting Definition: `Reporting_Page` (section Advanced Reporting).
- Static resources: `BarnHelp_Reporting` (help text), `BarnReporting_Templates` (the Board
  Governance, Giving Overview, Scholarships and Grants and Volunteers dashboards).
- Catalog row: `BarnCRM_Module.Reporting` (Core), beta, both editions.
