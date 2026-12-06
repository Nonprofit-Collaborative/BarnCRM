# Advanced Reporting

## What It Does

Advanced Reporting, part of the optional BarnCRM Admin and Data Management package (either
edition), gives dashboards inside BarnCRM. It is in beta.

- **Dashboards** for the modules installed: Board Governance (Governance Hub), Giving Overview
  (Fundraising), Scholarships and Awards (Grantmaking) and Volunteers. A
  dashboard shows only when its module is installed and the person can read its records.
- **Widgets**: lists with fields across lookups and related records, totals per row of related
  records, and groupings with totals, shown as a table, bar, column, line or donut chart, or a
  metric tile. A chart has Show Table beside it, which lists every value.
- **Dashboard filters**: a date filter replaces each bound widget's date range; a record filter
  (a fund, a board, a job) narrows each bound widget, through related records where needed (a
  gift's fund through its allocations).
- **Export CSV** of a list widget (every row) or of a totals widget (the groups shown).

Everything runs as the person viewing it. Two people opening the same dashboard each see totals
of only the records their own access lets them read.

## Install and Turn On

Advanced Reporting depends on BarnCRM Core only. It reads module objects by name, so it works
with any mix of modules installed, and offers each module's dashboard once that module is in.
Install the BarnCRM Admin and Data Management package like any module, then turn Advanced
Reporting on in BarnCRM Settings, **Modules** (it installs off).
The install, and Finish Setup on the Modules page, gives you and every BarnCRM Admin holder
Advanced Reporting Admin, and gives the module's Staff and Read Only sets to BarnCRM's other
roles (see Access below).

The **Advanced Reporting** tab is added at the end of the BarnCRM Console app (in a package install the admin
adds it in App Manager; the Module Manager lists the tab names).
BarnCRM Settings has an **Advanced Reporting** row that opens it. There is nothing to set up.

## A Five-Minute Walkthrough

Do this as Maria, with Fundraising installed and the sample data loaded.

1. In BarnCRM Settings, **Modules**, turn on **Advanced Reporting** if it is off, and run
   Finish Setup.
2. Open the **Advanced Reporting** tab (or the **Advanced Reporting** row in BarnCRM
   Settings). The page lists the dashboards you can open, each with its number of widgets.
3. Open **Giving Overview**. Each widget loads. Read the first one, **Given this month**.
4. Under **Dashboard Filters**, change the date range, for example to **Last Year**. Every
   widget bound to the date filter reloads for that range.
5. On a chart, such as giving by month, click **Show Table**. Every value is listed. Click
   **Show Chart** to return.
6. On a list widget, such as top donors this year, click **Export CSV**. A file downloads and
   the page says `Exported` followed by the number of rows.
7. Click **Back** to return to the list of dashboards.

## Access

| Permission set | Who gets it automatically | What it allows |
|---|---|---|
| Advanced Reporting Admin | BarnCRM Admin holders | Everything Staff has |
| Advanced Reporting Staff | Team Member and Fundraising Staff holders | The tab; run the dashboards |
| Advanced Reporting Read Only | Read Only holders | The tab; run the dashboards |

Export CSV follows Salesforce's own **Export Reports** user permission: a person without it does
not see Export CSV, and the server refuses every export page for them too. Reading records always
follows the person's object, field and sharing access; the permission sets grant no record
access of their own.

## Large Data Volumes

- A list widget reads up to 2,000 rows on screen; Export CSV reads up to 20 columns in pages of
  2,000 and stops at 100,000 rows with a note saying so.
- A totals widget is counted first. When the matching records fit Salesforce's aggregate query
  limits (about 20,000, or half the rows left in the request), one aggregate query totals them.
  Otherwise the browser reads the records in pages of 5,000 in Id order and totals them itself,
  showing progress and a Stop button, up to 1,000,000 records; a note says when totals are
  partial. A dashboard filter or a date range keeps large widgets fast. Widgets that need this
  are read one at a time.
- In an org with more than one currency, a widget too large for one aggregate query cannot
  total a money field (sum, average, smallest, largest), because each record holds its own
  currency; it asks for a filter or a date range so the aggregate query can total it.
- Dates are the person's: this year, last year and the last N days run as Salesforce date
  literals; every other range, and grouping a date and time field, uses the person's Salesforce
  time zone, and This Week and Last Week start on their locale's first day of the week.
- Up to 2,000 groups are read; a note says when there are more.

## Dashboards

Dashboards ship with the module. Opening one runs it.
Contents:

| Dashboard | Shown when | Filters | Widgets |
|---|---|---|---|
| Board Governance | Governance Hub is turned on | Board | Current members by board; attendance this year by member (stacked by attendance); terms ending in the next 90 days; open disclosures |
| Giving Overview | Fundraising is installed | Gift date, Fund, Appeal | Given this month; giving by day this month; giving by month for 12 months; allocations by fund; giving by appeal (donut); top donors this year |
| Scholarships and Awards | Grantmaking is installed | Cycle, Program | Applications by cycle and status; awards by program (awarded and paid); ranked applications; payments due in 30 days; requirements due |
| Volunteers | Volunteers is installed | Date worked, Job | Approved hours by job this year; lapsing volunteers (last served 182 to 365 days ago); hours awaiting approval with days waiting; unfilled shifts in the next 14 days |

Giving totals count gifts with status Received, Refunded or Written off, as the Fundraising
dashboard does.

## How It Relates to Other Tools

- **Salesforce reports and dashboards** stay available for reports of your own; BarnCRM's
  shipped reports and dashboards are unchanged. Advanced Reporting adds what they do poorly:
  fields across lookups and related records in one widget, totals of related records per row,
  and dashboard filters that reach every widget, with each person seeing only their own records.
- **Record Finder** uses the same query checks.

## Troubleshooting

| What you see | Why | What to do |
|---|---|---|
| No Advanced Reporting tab | The module is off, or the person has none of its permission sets | Turn it on in Modules; run Finish Setup |
| A dashboard is missing | Its module is not installed, or the person cannot read its records | Install the module or give access |
| A widget is missing from a dashboard | The person cannot read the records it reports on | Give object access through the module's permission sets |
| Export CSV is missing | The person lacks Salesforce's Export Reports permission | Add it in their profile or a permission set |
| "Totals cover the first 1,000,000 records only" | The widget matches more records than the browser totals | Choose a filter or a date range |
| "Exported the first 100,000 rows" | One export holds at most 100,000 rows | Choose a filter or a date range and export in parts |
| "Too many related records to total" | A related total matches more child records than one query may total | Choose a filter or a date range |
| "This report is too large to total ... more than one currency" | Multi-currency org, money total, too many records for one aggregate query | Choose a filter or a date range |

Errors are written to the Error Log with the request that failed.

## Common Mistakes

**No dashboard to open.** The page says `No Dashboards Yet`. A dashboard shows only once its
module is installed and you can read its records. Install the module, or give access through the
module's permission sets.

**There is no Export CSV button, or `Exporting needs the Export Reports permission in Salesforce.`**
Export follows Salesforce's own Export Reports permission. Add it to the person's profile or a
permission set.

**`Totals cover the first 1,000,000 records only.` or `Exported the first 100,000 rows`.** The
widget matches more records than one read holds, so the totals or file are partial. Add a
filter or a date range, then run it again, and export in parts if you need every row.

**`Too many related records to total. Add a filter or a date range.`** A total of related
records matched more child records than one query may total. Narrow it the same way.

**`This report is too large to total ... because your org uses more than one currency.`** A money
total cannot be added across currencies when the data is too large for one query. Add a filter
or a date range so it fits.

**Totals differ between two people.** Each person sees totals of only the records their own
access lets them read. Compare with the same person's access before suspecting the dashboard.
