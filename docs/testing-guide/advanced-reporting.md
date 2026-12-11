# Advanced Reporting

Scripts for Advanced Reporting, in the optional BarnCRM Admin and Data Management package: the
dashboards by module installed, their filters, charts and metric tiles, totals as the viewer,
export and large widgets. Setup detail: [Advanced Reporting](../admin-guide/advanced-reporting.md).

Before you start: an org from [Before you test](before-you-test.md), with Core and Advanced
Reporting deployed and the module turned on in BarnCRM Settings, **Modules**. Deploy Fundraising
and Volunteers too (Scholarships when available, and Governance Hub turned on). You need an admin (BarnCRM
Admin), two users with the Team Member role (staff user A and staff user B), a user with the
Read Only role, and BarnCRM sample data (or a few contacts, households, funds, gifts and
allocations). Set the Gift object to Private sharing for T-AR-04 if it is not already.

## T-AR-01: Install, Access and the Tab

**Purpose:** confirm setup gives access, the tab and the settings row.
**Prerequisites:** admin, staff user A, read only user.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, open the BarnCRM app. | An Advanced Reporting tab, at the end of the app (in a package install, add it in App Manager first). |
| 2 | Open Setup, staff user A's permission set assignments. | Advanced Reporting Staff is assigned (after the nightly Role Access Check, or after Finish Setup). |
| 3 | Open Setup, the read only user's assignments. | Advanced Reporting Read Only is assigned. |
| 4 | As admin, open BarnCRM Settings. | An **Advanced Reporting** row that opens the tab. |
| 5 | Open BarnCRM Settings, **Modules**. | Advanced Reporting is listed, marked Beta, in both editions. |

**Cleanup:** None.

## T-AR-02: Dashboards by Module Installed

**Purpose:** confirm dashboards show only for installed modules and readable records.
**Prerequisites:** Fundraising and Volunteers installed; Governance Hub off or Scholarships not installed (or test both ways).
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, open Advanced Reporting. | Under **Dashboards**, Giving Overview and Volunteers, each with its widget count; none for a module not installed. |
| 2 | Open Giving Overview. | Given This Month (metric), by day, by month for 12 months, allocations by fund, by appeal (donut), top donors (table of 10). |
| 3 | Select **Back**, then open Volunteers. | Approved hours by job, lapsing volunteers, hours awaiting approval with Days Waiting, unfilled shifts in 14 days. |
| 4 | As a user without access to Volunteer Hours, open Advanced Reporting. | No Volunteers dashboard. |
| 5 | As the read only user, open Giving Overview. | It runs with the same widgets. |

**Cleanup:** None.

## T-AR-03: Dashboard Filters and Charts

**Purpose:** confirm date and record filters, bindings through related records, charts and Show Table.
**Prerequisites:** staff user A; Fundraising with funds, gifts and allocations.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | As A, open Giving Overview and choose Gift Date Last Year. | The widgets bound to the gift date update. |
| 2 | Choose a Fund. | Gift widgets narrow to gifts with an allocation to that fund; allocations by fund shows that fund only; a widget the filter does not reach says "Not filtered by: Fund." |
| 3 | Type part of a fund name in **Find Fund**. | The list narrows to matching funds. |
| 4 | On a chart widget, select **Show Table**. | A table of every value; **Show Chart** returns. |
| 5 | Select **Refresh**. | Every widget runs again. |
| 6 | At phone width (or the Salesforce mobile app), open the dashboard. | Filters and widgets stack in one column; tables stack per row. |

**Cleanup:** None.

## T-AR-04: Totals as the Viewer

**Purpose:** confirm totals follow each person's sharing.
**Prerequisites:** staff users A and B; gifts owned by each; Gift sharing Private.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff user A, open Giving Overview. Note Given This Month. | A total of the gifts A can see. |
| 2 | As staff user B, open Giving Overview. | Given This Month covers only the gifts B can see. |

**Cleanup:** None.

## T-AR-05: Export CSV

**Purpose:** confirm export of every row, of groups, and the Export Reports gate.
**Prerequisites:** staff user A with Export Reports; staff user B without it.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | As A, on Giving Overview, select **Export CSV** on Top Donors. | A CSV with every matching row (not only those on screen), the column labels as the header. |
| 2 | Export CSV on a grouped widget (giving by appeal). | One row per group shown, totals as numbers. |
| 3 | As B (no Export Reports), open the dashboard. | No Export CSV button. |
| 4 | As B, in the Developer Console call `ReportingQueryService.page` with a list report request and `forExport` true. | Refused: "Exporting needs the Export Reports permission in Salesforce." |

**Cleanup:** None.

## T-AR-06: Large Widgets

**Purpose:** confirm the paged totals path, progress, Stop and the partial note.
**Prerequisites:** an org with more than 25,000 Volunteer Hours or Gift records (for example from a data load); staff user A.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | As A, open the dashboard over that object with the date filter at Any Time. | A widget shows "Totalling a large report: N records read." rising in steps of 5,000, with Stop. |
| 2 | Let it finish. | Totals match a Salesforce summary report of the same records. |
| 3 | Refresh and select **Stop** part way. | Totals shown with "Stopped after N records. These totals are partial." |
| 4 | Choose a date range that matches under 20,000 records. | Totals appear at once, with no progress. |
| 5 | With two such widgets on the dashboard. | One widget shows progress at a time; the second starts when the first finishes. |

**Cleanup:** None.

## T-AR-07: Refused Requests

**Purpose:** confirm the server refuses what the screen would never send.
**Prerequisites:** admin; Developer Console or Workbench (Execute Anonymous runs as the admin).
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | Call `ReportingQueryService.run` with an object the user cannot read, a field name holding a quote or a space, a grouping on a long text field, and an unknown total function. | Each is refused with a message; nothing runs. |
| 2 | Call `ReportingQueryService.page` with an after-Id that is not an Id. | Refused. |
| 3 | Call `ReportingQueryService.run` with a grouping on a field that cannot be grouped. | The message names the field, for example "That field (Description) cannot be used to group records." |

**Cleanup:** None.

## T-AR-08: Dates in the Person's Time Zone and Week

**Purpose:** confirm date ranges and buckets use the person's Salesforce time zone and locale.
**Prerequisites:** staff user A; gifts dated today.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | Set A's time zone (Settings, Personal Information) to one far from the browser's, for example Pacific/Auckland when the computer is in America. Open Giving Overview, Gift Date **Today**. | Gifts of A's today in Auckland, not the computer's day. |
| 2 | Set A's locale to English (United Kingdom). Gift Date **This Week**. | The week runs Monday to Sunday; with English (United States), Sunday to Saturday. |
| 3 | Gift Date This Year, then Last N Days with 7. | Totals match a Salesforce report filtered THIS_YEAR and LAST_N_DAYS:7. |

**Cleanup:** Put A's time zone and locale back.
