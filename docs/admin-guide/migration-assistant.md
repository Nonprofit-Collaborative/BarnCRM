# Migration Assistant

**Package:** BarnCRM Admin and Data Management (optional; the Assistant, its tab and the
household tools); kits ship in the module that receives their records.

## What It Does

The Migration Assistant moves your records and setup from another app in the same Salesforce
org into BarnCRM, one step at a time, in the right order. It reads the other app's records
directly, so there is no file to export and load back. Each step is checked before anything is
written, and you can see that what arrived matches what was there. At the end a checklist names
the other app's automations to switch off, so the two apps do not both keep running.

The Assistant never changes, switches off or uninstalls the other app. It reads it. You switch
off the old app's automations yourself, when you are ready, from the checklist.

A migration from one app is called a **kit**. A kit ships with the BarnCRM module that receives
the records, and the Assistant offers it only when the app it moves from is installed in your
org. These kits ship:

- **DLRS Rollups** (Rollup Builder): copies your DLRS rollups into Rollup Builder.
- **NPSP Customizable Rollups** (Rollup Builder): copies your NPSP customizable rollups into
  Rollup Builder.
- **NPSP People and Addresses** (Migration): adopts NPSP households in place, then copies NPSP
  relationships, affiliations and household addresses. See
  [Migrating From NPSP](migrating-from-npsp.md#in-org-migration-kits).
- **PMM Programs and Services** (Programs): copies Program Management Module programs, cohorts,
  services, program engagements and service deliveries, keeping their links. See
  [Programs](programs.md#moving-from-pmm).
- **V4S Jobs, Shifts and Hours** (Volunteers): copies Volunteers for Salesforce jobs, shifts,
  sign-ups and completed hours. See [Volunteers](volunteers.md#moving-from-v4s).
- **NPSP Funds, Levels, Recurring Donations** (Fundraising): copies General Accounting Units,
  levels, recurring donations and engagement plans, and ends with a parity report. See
  [Migrating From NPSP](migrating-from-npsp.md#in-org-migration-kits).
- **NPSP Gifts and Soft Credits** (Fundraising): copies Campaigns as appeals, won Opportunities as
  gifts with their funds and tribute, and contact, partial and account soft credits. See
  [Migrating From NPSP](migrating-from-npsp.md#in-org-migration-kits).
- **Nonprofit Cloud Gifts and Soft Credits** (Fundraising): copies Campaigns as appeals, gift
  designations as funds, gift commitments, paid gift transactions as gifts (linked for the
  Gift Transaction Sync) and gift soft credits. See
  [Migrating From Nonprofit Cloud](migrating-from-nonprofit-cloud.md#the-nonprofit-cloud-gifts-and-soft-credits-kit).
- **Outbound Funds Programs and Awards** (Grantmaking (Scholarships and Awards)): copies Outbound
  Funds funding programs (each with one cycle), funding requests as applications and awards,
  disbursements and requirements. See
  [Grantmaking (Scholarships and Awards)](scholarships.md#moving-from-outbound-funds).
- **NPC Relationships and Affiliations** (BarnCRM Nonprofit): copies relationships between
  people and links to organizations (not households). See
  [Migrating From Nonprofit Cloud](migrating-from-nonprofit-cloud.md#the-nonprofit-cloud-relationships-and-affiliations-kit).
- **NPC Households** (this package, BarnCRM Nonprofit not needed): one step, **Convert Nonprofit Cloud Households** under
  **Households** on the Migration Assistant tab, which makes each Nonprofit Cloud household a
  BarnCRM household on the same account, with its members, and can be undone there. See
  [Nonprofit Cloud Households](nonprofit-cloud-households.md).

An app can have several kits, one for each BarnCRM module that receives its records. The
tab then lists each kit with its own **Start**. Run them in the order they are listed.

Until a kit
covers what you need, the import templates in [Migrating From NPSP](migrating-from-npsp.md) and
[Migrating From Nonprofit Cloud](migrating-from-nonprofit-cloud.md) move those records from a
file.

## How to Turn It On

Install the **BarnCRM Admin and Data Management** package (see [Installing](installing.md)).
It is optional. Its post-install gives the **Migration Admin** permission set to everyone who
holds the BarnCRM Admin role. You need **Manage BarnCRM
Settings**, and for a step that loads records also the permission to import (the **BarnCRM
Admin** role has both).

1. Open the app launcher, type `BarnCRM`, and choose **BarnCRM Admin Console**.
2. Open the **Migration Assistant** tab. It lists a kit for each app installed in your org that
   BarnCRM has a kit for, each with **Start**, and, under **Households**, the household tools
   that apply to your org.
3. Click **Start** on the kit you want.

**BarnCRM Settings**, **Integrations**, **Open Migration Assistant** opens the same tab. When
[Org Checkup](health-check.md) finds an installed app that overlaps a BarnCRM module, its
**Open Migration Assistant** button opens it too.

If a kit you expect is not listed, either the app is not detected in your org, the module that
ships the kit is not installed, or you do not have Manage BarnCRM Settings.

## A Five-Minute Walkthrough

Do this as Maria, in a sandbox or test org that has the other app installed with a few
records. The sample data is not needed: the records come from the other app.

1. Open **BarnCRM Admin Console**, then the **Migration Assistant** tab. Under **Migration
   Kits**, find the kit for your installed app and click **Start**.
2. The kit opens with **Back to Migration Kits** at the top and its steps in order. The first
   step says **Not Started**; the steps below it say **Waiting**.
3. On the first step, click **Start**. The page says it runs in the background. Click
   **Refresh** until the step says **Ready to Review**.
4. Click **Show Results**. Read what the load would create, update, match or reject. Nothing
   has been written yet.
5. Click **Load**, confirm the count, and click **Refresh** until the step says **Done**.
6. Under **Verification**, compare **In the Other App Now**, **Read Into BarnCRM** and
   **Loaded**. The step says **Verified** when they agree and **Rejected** is 0.
7. Click **Undo** on that step and confirm. The step says **Undone**. Start it and load it
   again if you want to keep the records.
8. Once every step is **Done**, open **Retire the Old App**, and tick each automation after you
   switch it off in the other app. The migration then says **Complete**.

## Running a Kit

The kit opens on the tab, with **Back to Migration Kits** at the top. It shows the kit's name,
what it moves, and its steps in order. Each step shows its status:

- **Not Started**, **Waiting** (an earlier step is not done yet), **Running** (records are being
  read, previewed, loaded or undone), **Ready to Review** (the preview is done), **Done**,
  **Undone** or **Failed** (the reason is in the results' run log). A step also fails, with no
  preview, when a page of the other app's records hit a Salesforce limit while being read, so
  nothing is loaded from a partial read; start the step again.

Work through the steps from the top:

1. **A step that loads records** (for example, volunteer jobs). Click **Start**. BarnCRM counts
   the other app's records, reads them in the background and runs a preview (a dry run) of what
   loading them would do. Nothing is written yet. Click **Refresh** to see progress.
2. When the step says **Ready to Review**, click **Show Results**. You see the same results
   panel as a file import: what the load would create, update, match or reject, the run log,
   the rejected rows with their reasons, and **See Every Row** (see [Importing](importing.md)).
3. Click **Load** to write the records (confirm the count). When it finishes the step is
   **Done**. A rejected row can be corrected and retried from the data job's rows, as for a
   file import ([Correcting Rows](import-rows.md)).
4. **A step done in another BarnCRM tool** (for example, copying DLRS rollups). Click the
   tool's button (for example **Open Rollup Builder**), do the work there, come back and click
   **Mark Done**.

A step cannot start until every step above it is done, because later steps often point at
records the earlier ones made.

### Checking the Result

Under each loading step, **Verification** shows four numbers:

- **In the other app now**: how many records the step reads, counted again now.
- **Read into BarnCRM**: how many rows were read.
- **Loaded**: how many rows created, updated or matched a record.
- **Rejected**: how many rows failed.

The step says **Verified** when the first three agree and nothing was rejected. Otherwise it says
**Check this step** and the numbers show where they part. A kit can add its own check, shown the
same way; for a step done in another tool that is the only check.

Records you cannot see are not read. Run a migration as a user who sees every record of the
other app, such as a system administrator with the BarnCRM Admin role.

### Undo

Only the latest loading step that is **Done** offers **Undo**, and only while no later step is
done. Undo is the Super Importer undo: it removes what the step created and puts back what it
changed, within the undo window (see [Importing](importing.md)). An undone step can be started
again. A step done in another tool is unmarked with **Mark Not Done**; undo its work in that
tool.

### Retire the Old App

When every step is done, **Retire the Old App** lists the other app's automations to switch off,
each with where to find it. Tick each one once you have switched it off in that app. When every
step is done and every item ticked, the migration says **Complete**. Unticking an item or
undoing a step reopens it.

Keep the old app installed until you have checked your data in BarnCRM. Uninstall it from Setup,
**Installed Packages**, when you no longer need it.

## Households

Under **Households**, the tab shows **Adopt NPSP Households** where NPSP is detected (see
[NPSP Households](npsp-households.md)) and **Convert Nonprofit Cloud Households** where
Nonprofit Cloud households are found and BarnCRM Nonprofit is installed (see
[Nonprofit Cloud Households](nonprofit-cloud-households.md)). Each stays listed while an
earlier run can still be undone.

## When You Are Done

When every migration is done, work through each kit's retire checklist. The records the kits
moved are ordinary BarnCRM records. Keep the package installed while you might still undo a
step or an adoption: uninstalling **BarnCRM Admin and Data Management** takes the Migration
Assistant tab, the kits' runs and every undo with it, along
with the package's other tools (Org Optimizer, Advanced Reporting and Address Verification).

## Common Mistakes

**`Finish the steps above this one first.`** A step cannot start until every step above it is
done, because later steps point at records the earlier ones made. Finish them in order from the
top. If you try to undo a step with later steps done, the page says `Undo or unmark the steps
after this one first.`

**`You need Manage BarnCRM Settings to run a migration.`** Ask a BarnCRM Admin to run it, or to
assign you the BarnCRM Admin permission set.

**The step says `Check This Step`.** **In the Other App Now**, **Read Into BarnCRM** and
**Loaded** do not agree, or a row was rejected. Open **Show Results**, read the rejected rows
and their reasons, correct them as for a file import, and retry. If the page says some pages of
records `hit a platform limit`, start the step again: nothing is loaded from a partial read.

**The counts are lower than the other app holds.** Records you cannot see are not read. Run the
migration as a person who sees every record of the other app, such as a system administrator
with the BarnCRM Admin role.

**`Finish every step before ticking the checklist.`** **Retire the Old App** opens only once
every step is done. Mark the steps done first.

**A kit you expect is not listed.** The other app is not detected in the org, the module that
ships the kit is not installed, or you lack Manage BarnCRM Settings. A kit whose app is no longer installed says it moves records from an app that is not
installed in this org, so there is nothing to move.

## The Rollup Kits

Both rollup kits have one step, done on the **Rollup Builder** tab:

- **DLRS Rollups**: **Import From DLRS** (see [Rollups](rollups.md#import-from-dlrs)). The
  check counts your active DLRS rollups and how many have a BarnCRM copy that is on.
- **NPSP Customizable Rollups**: **Import From NPSP** (see
  [Rollups](rollups.md#import-from-npsp-customizable-rollups)). The check counts your active NPSP
  customizable rollups and how many have a BarnCRM copy that is on.

The retire checklist then reminds you to switch each copied rollup off in DLRS or in NPSP
Customizable Rollups.

To build a kit for another app, see the contributor guide's
[Migration Assistant Kits](../contributor-guide/migration-assistant-kits.md).
