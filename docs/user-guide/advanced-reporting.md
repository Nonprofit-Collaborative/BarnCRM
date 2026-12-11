# Advanced Reporting

Advanced Reporting shows dashboards across your BarnCRM records without leaving BarnCRM: lists,
totals, charts and metric tiles under filters that apply to every widget, one dashboard for each
module your organization uses.

**Before you start:** open the **Advanced Reporting** tab in the BarnCRM app. If it is missing,
ask your admin (see [Advanced Reporting](../admin-guide/advanced-reporting.md)).

**You see what you are allowed to see.** Every dashboard runs with your own access. Two people
opening the same dashboard each see totals of only the records they may read.

## Open a Dashboard

1. Under **Dashboards**, select one (for example Giving Overview).
2. Use the filters at the top: a date range, or a record such as a fund. Type part of a name in
   **Record Finder** to narrow a long list. Every widget the filter applies to updates; a widget the filter
   does not apply to says so under its title.
3. Select **Refresh** to run every widget again, and **Back** to return to the list.

Dates and date ranges follow your own Salesforce time zone, and This Week starts on the first
day of the week for your locale.

## Charts, Large Widgets and Export

- On a chart, **Show Table** lists every value; the chart is one image to a screen reader, and
  the table carries the numbers.
- A widget that totals a very large number of records reads them in pages and shows how many it
  has read; select **Stop** to see totals so far (marked partial). A filter or a date range makes
  it faster. Such widgets are read one after another.
- **Export CSV** downloads a list widget's rows (every row, not only those on screen, up to
  100,000) or a totals widget's groups. It needs Salesforce's Export Reports permission.

## Why Something Is Missing

| What you see | Why |
|---|---|
| A dashboard is missing | Its module is not installed, or you cannot read its records |
| A widget is missing from a dashboard | You cannot read the records it reports on |
| No Export CSV | You do not have Salesforce's Export Reports permission |
| "There are more groups than shown" | More than 2,000 groups matched; add a filter |
| "Exported the first 100,000 rows" | One export holds 100,000 rows; add a filter and export in parts |
