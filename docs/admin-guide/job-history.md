# Job History

**Package:** Core

## 1. What It Does

**Job History** is one list of every job BarnCRM has run for you: data jobs (imports, Bulk
Editor runs, bulk deletes, Backup Set runs and files imports) and job runs (merges, migrations,
household adoptions, key replacements, and statement and thank-you runs, among others). It is
newest first, each row with its status, counts and dates, and the **Show** list filters it by
kind.

The same list is on the **Job History** tab and at the foot of the **Data Manager** tab. The
**Super Importer** tab shows the same list limited to imports, and the **Bulk Editor** tab
limited to Bulk Editor runs and bulk deletes.

## 2. Where to Find It

| Where | Who sees it |
|---|---|
| The **Job History** tab in **BarnCRM Admin Console** | The **BarnCRM Admin** role |
| The **Job History** tab in **BarnCRM Fundraising**, with the Fundraising module | Anyone with a Fundraising permission set |
| The **Job History** section of the **Data Manager** tab | Everyone who opens Data Manager |

Each person sees only the kinds of jobs they may see: imports and files imports need the
BarnCRM Admin role, Bulk Editor runs and bulk deletes their own permission sets, and job runs
read access to **Job Runs**. Nothing to see shows **No Jobs Yet**.

## 3. Using the List

1. Open the **Job History** tab.
2. In **Show**, choose a kind: **Imports**, **Bulk Editor runs**, **Bulk deletes**, or a kind of
   job run such as **Merge** or **Receipt Run**. Only the kinds the list holds are offered.
   Choose **All** to see everything again.
3. Press **Refresh** for the latest. The list also updates by itself while a job is running.
4. To undo a data job, press **Undo** beside it and confirm, as [Data Manager](data-manager.md#4-undo-from-the-job-list)
   describes.
5. To see a job run in full, select its name. Its **Job Run** record opens, with its fields and
   related lists. A merge is undone from **Recent Runs** in [Duplicates](duplicates.md).

The list shows the ten most recent jobs of each kind. For older ones, report on **Data Jobs**
or **Job Runs**, or open the **Job Runs** tab from the App Launcher for its list views.

## 4. Job Runs

A **Job Run** record (API name `Merge_Journal__c`) is written by each merge, migration,
household adoption, key replacement and long run. Its **Kind** says which. The **Job Runs** tab,
in the App Launcher, has the list views **All Job Runs**, **My Job Runs**, **Merges** and
**Runs That Had Errors**, and, with Fundraising, **Receipt Runs** and **Thank-You Runs**.

## 5. Common Mistakes

- **A job is missing from the list.** The list shows the kinds you may see and the ten most
  recent of each kind. Report on **Data Jobs** or **Job Runs** for older ones.
- **Looking for Undo on a job run.** A job run that can be undone is undone in the tool that made
  it, such as a merge from **Recent Runs** in Duplicate Manager.
