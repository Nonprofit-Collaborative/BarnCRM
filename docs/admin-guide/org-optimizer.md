# Org Optimizer

**Package:** BarnCRM Admin and Data Management (optional, both editions)

## 1. What It Does

**Org Optimizer** is one page that answers "what in my org needs attention?" It brings
together the record checks (**Data
Quality**), Field Usage (with picklist use), the Data Dictionary (with the AI-Readiness
Export), Errors, Access Explorer, and a link to Org Checkup, where Org Optimizer adds its
storage and unused setup findings. (Duplicate Manager has its own tab,
**Duplicate Manager**; see [Duplicates](duplicates.md).) Each one
is a section of the page, and nothing in a section runs until you open it, so the page itself
opens quickly however large your database is.

Org Optimizer's **Errors** section lists errors with **Acknowledge** and **Copy for Bug
Report**. **BarnCRM Settings**, **Error Log** holds the digest and an **Open Error Log**
button for the Error Log tab; how long entries are kept is under **General**, **Limits and
Retention**. **Org Checkup** lives on Core's **Org Checkup** tab (see
[Org Checkup](health-check.md)); its tile and list item here open that tab.

The sections are listed down the left, each with its icon, the same way **BarnCRM Settings**
lists its sections. On a phone or a narrow window the list becomes a **Show** box at the top
of the page: choose a section there. Either way, once you choose, the keyboard focus moves to
the section, so a screen reader reads its name and you can Tab straight into it.

| Section | What it answers | Who sees it |
|---|---|---|
| **Overview** | A tile for each section, grouped under **Check Your Data** and **Check Your Setup**. A tile's badge gives its state at a glance (see below). Select a tile to open its section. | Everyone who can open the page |
| **Data Quality** | Which records need tidying up: people with no household, empty households, orphaned memberships and addresses, incomplete or failed primary addresses, people nobody can reach, deceased people who can still be emailed, and people not changed for years. Each check shows its count, a **Needs Attention** or **All Clear** badge, and **Open in Record Finder**. See [Data Quality](data-hygiene.md). | Anyone with **Record Finder and Export Records** |
| **Field Usage** | How often each field of a kind of record is filled in, by record type, with saved counts for trends, and how often each picklist value is used. See [Field Usage](field-utilization.md). | Administrators |
| **Data Dictionary** | Every field you can see on the kinds of record you choose, with type, length, required, unique, picklist values, help text and formula, and optionally a fill rate, as a table and a CSV download. Its **AI-Readiness Export** button opens the export: one zip for an AI tool you choose, with sensitive fields left out or masked. See [Data Dictionary](data-dictionary.md) and [AI-Readiness Export](ai-readiness-export.md). | Administrators |
| **Org Checkup** | Opens Core's **Org Checkup** tab: whether BarnCRM is set up the way it should be, with a fix for some findings, and Org Optimizer's own findings: storage and daily limits, what BarnCRM stores, and setup nobody uses (section 5). See [Org Checkup](health-check.md). | Everyone who can open the page; only someone with **Manage BarnCRM Settings** sees Org Optimizer's findings or can run a fix |
| **Errors** | How many Error Log entries nobody has read, the most recent ones, **Mark Acknowledged**, and a link to the full Error Log. See [Error Log](error-log.md). | Administrators |
| **Access Explorer** | Who can see or change what, and why: one person's (or one permission set's) object and field access with the profile, permission sets and groups that give it; who has access to one kind of record or field; BarnCRM's own permission sets with the nightly Role Access Check; a side-by-side comparison of two people or two permission sets; and a Modify All report of who holds Modify All Data, View All Data and object-level Modify All and View All, each read only with a CSV download. See [Access Explorer](access-explorer.md). | Administrators |

"Administrators" means anyone with the **Manage BarnCRM Settings** permission, which the
**BarnCRM Admin** role carries. A section you cannot use is not shown.

Org Optimizer never changes a record by itself. Every change is a button you press in a
section, and each section's own page in this guide says what that button does.

**Tile badges on Overview.** Opening the page runs no check, so a badge shows only what is
already known:

| Tile | Badge |
|---|---|
| **Errors** | **{n} New** when Error Log entries are unread, **All Clear** when none are. Read as the page opens (one small count). |
| **Org Checkup** | The last full run: **Needs Fixing: {n}**, **Worth Knowing: {n}**, **All Clear**, or **Not Run Yet**, the same words the report uses for its findings. Choosing the tile opens the **Org Checkup** tab, which shows the same run with its date. |
| **Data Quality** | **{n} Need Attention** (checks that found records) or **All Clear**, once you have opened the section. |

**Opening a section from a link.** A link can open the page straight at a section by adding
`c__section=` and the section's name to the page address, for example
`/lightning/n/Org_Optimizer?c__section=errors` (once BarnCRM has a namespace, the key and
the tab carry its prefix instead of `c__`). The names are `overview`, `quality`,
`fieldUtilization`, `dataDictionary`, `errors` and `accessExplorer`. A name you cannot use,
or one the page does not know, leaves the page on **Overview**.

**About This Tool**, under the page header, explains the page. It is open on your first visit
and closed after that; open it again whenever you like. Your choice is kept in your browser
only.

## 2. Where It Comes From

Org Optimizer is part of the optional **BarnCRM Admin and Data Management** package, offered
in both editions and needing Core only (see [Installing](installing.md) and
[Module Manager](module-manager.md)). Installing it turns it on; there is no separate switch.
Without it there is no **Org Optimizer** tab, Data Manager has no **Org Optimizer** card, and
**BarnCRM Settings** shows no **Open the Error Log** link. Everything else works as before:
the **Org Checkup** tab, the Error Log, Field History and the nightly jobs are
Core's.

1. Open the **BarnCRM Admin Console** app and choose the **Org Optimizer** tab. **Data Manager** also opens it
   from its **Org Optimizer** card.
2. The package gives the tab by role, through two permission sets you never assign by hand:
   BarnCRM Admin holders get **Org Optimizer Admin**, with every section (the person who
   installs the package gets it too); Team Member, Read Only, Record Finder and Export, Bulk Editor
   and Bulk Delete holders get **Org Optimizer**, the tab with **Overview** and the **Health
   Check** link, and **Data Quality** when they also have **Record Finder and Export Records**.

Duplicates are not a section here: they are on the **Duplicate Manager** tab, which
the **Duplicate Manager** section of **BarnCRM Settings** opens.

## 3. A Five-Minute Walkthrough (as Maria)

Start from the sample data (see [Sample data](sample-data.md)).

1. Open the **Org Optimizer** tab. **Overview** shows a tile per section, each with one line.
   The **Org Checkup** tile says **Not Run Yet** on a new org.
2. Select the **Data Quality** tile. The ten checks count as the section opens. **People with
   No Household** says **0** on fresh sample data, with an **All Clear** badge.
3. Choose **Field Usage**. In **Kind of record** choose **Account**, and watch the table
   fill. Sort by **Filled** to see the fields nobody uses.
4. Choose **Org Checkup**: the **Org Checkup** tab opens. Press **Run Org Checkup** (or
   **Run Again**, if it has run before: the page first shows that run). The findings appear,
   most serious first, each with what to do. Under **Your Org**, **Storage and Limits** shows
   how much of each limit is used and **What BarnCRM Stores** lists the sample data's import
   and error records; any unused setup check that found something is its own finding, with up
   to five names and **Open in Setup**. Go back to the **Org Optimizer** tab.
5. Choose **Data Dictionary** and press **AI-Readiness Export**: the export opens above the
   dictionary. Press it again to close it.
6. Go back to **Data Quality** and press **Recount**: the counts are fresh each time you ask.
7. Choose **Overview**. The **Data Quality** tile now carries a badge for what you just looked
   at, and the **Org Checkup** tile shows your run the next time the page opens.

## 4. Why Sections Load Only When Opened

Some checks read every person or every household. On a large database that takes seconds.
Opening the page runs none of it: each section runs the first time you open it. Switching
back to a section you already opened shows what it found, and each section has its own
**Recount**, **Count Again** or **Run** button for fresh numbers.

## 5. Org Optimizer's Findings in Org Checkup

When you run Org Checkup with this package installed and **Manage BarnCRM Settings**, it adds
these findings, under **Your Org** (and the developer checks below under **Settings**):

- **Storage and Limits**: how much of your org's data and file storage, daily API requests,
  background jobs and single emails are used, each as "used of allowed (percent)". It is
  information below 80%, a warning from 80% and needs fixing from 95% of any limit. For a
  holder of **BarnCRM Bulk Delete**, **Archive Records** opens Record Finder ready to
  [archive](archive-by-query.md) old records to a file and free storage.
- **What BarnCRM Stores**: how many records BarnCRM keeps for imports, undo, errors and saved
  field counts, at about 2 KB a record (each count stops at 10,000). For a holder of
  **BarnCRM Admin**, **View Archived Records** opens the
  [Archived Records](archive-rules.md#6-archived-records-looking-records-up) panel.
- **One finding per unused setup check that found something**, with its count, up to five
  names and **Open in Setup**. A check that found nothing says nothing.
- **Some Unused Setup Checks Could Not Run**, naming each check that your access or your org
  does not allow, or that Org Checkup stopped to stay within its limits. The others still run.

Each unused setup check reads as you, so it sees what your own access lets you see in Setup.
Each count stops at 1,000 and then says **More than 1,000**.

| Check | What counts | Left out |
|---|---|---|
| Active Users Who Have Not Logged In for 90 Days | Active, full Salesforce users whose last login is more than 90 days ago (or the days you set), or who never logged in. | Inactive users, and portal and integration user types. |
| Permission Sets Nobody Is Assigned | Your own permission sets with no user assigned. | Profile permission sets, permission sets from installed packages, and those inside a permission set group. |
| Reports Not Run for 365 Days | Reports nobody has run for a year (or the days you set), or ever. Only reports you can see are counted. | Reports from installed packages. |
| Email Templates Never Used | Templates that have never been sent and are more than 90 days old. | Templates from installed packages, and new ones. |
| Inactive Flows (a developer check, below) | Flows with no active version, last changed more than 90 days ago. | Flows from installed packages, and recent work. |
| Scheduled Jobs Owned by Inactive Users | Scheduled jobs still waiting to run whose owner is no longer active. These may stop working. | Finished and deleted jobs. |
| Objects Near Their Custom Field Limit | Account, Contact and BarnCRM's own objects with 80% or more of the custom fields your edition allows (100 on Professional, 500 on Enterprise and Developer, 800 on Unlimited and Performance, 500 when the edition is not known). Each example says how many of how many. | Fields from installed packages, which do not count against the limit, and every other object. |
| Record Types No Record Uses, or Inactive | Record types on Account, Contact and BarnCRM's own objects that are inactive, or that no record you can see uses. At most 50 active record types are looked at. | Record types on other objects. |

Two thresholds are settings, in the **Thresholds and Retention** box of the **Org Optimizer**
section of **BarnCRM Settings**: **Days without login to flag a user** (90 unless you change it; 30 to 365) and **Days without a run to flag a report** (365;
90 to 1,095). The settings page refuses a value outside the range and saves nothing, and each
check's name shows the number in use. The 90 days that keep new email templates and flows out are fixed.
Nothing here is deleted or changed for you:
**Open in Setup** opens the Setup page where you can review and remove each item.

### Old Code and Flows

These checks list the code and flows in your org that are old or undocumented (technical
debt). Their findings are under **Settings** in Org Checkup. They read only what a Salesforce
query can read, so they run without any extra access, and they list your own setup, not
anything from an installed package.

| Check | What counts | Left out |
|---|---|---|
| Active Apex Classes Below API Version 50 | Active Apex classes saved on an API version below the one in use (50 unless you change it). Salesforce keeps old versions running, but they miss newer behavior and eventually reach retirement. | Classes from installed packages, and inactive classes. |
| Active Apex Triggers Below API Version 50 | The same for Apex triggers. | The same. |
| Flows Below API Version 50 | Flows saved on an older API version, active or not. | Flows from installed packages. |
| Active Flows With No Description | Active flows with an empty description, so nobody can tell what they are for. | Inactive flows and flows from installed packages. |
| Inactive Flows | The check described above: flows with no active version, last changed more than 90 days ago. | Flows from installed packages, and recent work. |

The version is a setting, **API version below which code is old**, in the **Thresholds and Retention** box of the **Org Optimizer** section of **BarnCRM
Settings**. It starts at **50**; anything from 21 to 80 is accepted, and the settings page
refuses a value outside that range. Each check's name shows the number in use. Counts stop at
1,000, show up to five names, and each has **Open in Setup**, as above.

**Not covered.** These checks do not look at validation rules, workflow rules, process
builders, Lightning web or Aura components, Visualforce pages, or anything inside an installed
package, and it does not look inside a flow (for example, elements built on old versions).
Reading those needs a Salesforce developer interface that BarnCRM does not use, so this page
says what it covers and leaves the rest to Setup. Open **Setup**, **Flows**, **Apex Classes**
and **Apex Triggers** to act: Org Checkup changes nothing here.

## 6. Common Mistakes

- **Looking for a separate data-quality tab.** The record checks are the **Data Quality**
  section of **Org Optimizer**.
- **Looking for duplicates here.** Duplicate Manager has its own tab, **Duplicate
  Matching**. The **Duplicate Manager** section of BarnCRM Settings opens it.
- **Seeing only two sections.** The others are for administrators. Ask whoever set up your
  org for the **BarnCRM Admin** role on the **Access** page.
- **Expecting Org Checkup to run as the page opens.** It runs when you press **Run Health
  Check** (or **Run Again**) on the **Org Checkup** tab. **Open Org Checkup** in **BarnCRM
  Settings > Health** brings you there.
- **Looking for storage or unused setup here.** Both are Org Checkup findings: run Org
  Checkup on the **Org Checkup** tab.
- **Removing something an unused setup finding lists without checking it.** A report nobody runs may be
  on a dashboard, and an inactive flow may be kept as a draft. Open it in Setup first.

## Field Reference

Org Optimizer itself adds no object and no field. Each section reads and writes what its own
page in this guide lists.
