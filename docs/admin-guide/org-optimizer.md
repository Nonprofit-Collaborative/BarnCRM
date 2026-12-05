# Org Optimizer

**Package:** BarnCRM Org Optimizer (optional, both editions)

## 1. What It Does

**Org Optimizer** is one page that answers "what in my org needs attention?" It brings
together the record checks (**Data
Quality**), Field Use, and Health Check. (Duplicate review has its own tab,
**Duplicate Matching**; see [Duplicates](duplicates.md).) Each one
is a section of the page, and nothing in a section runs until you open it, so the page itself
opens quickly however large your database is.

Org Optimizer is the one home of **Health Check** and **Errors**. **BarnCRM Settings**,
**Health** and **Error Log** hold only their settings (the digest and how long entries are
kept), with **Open Health Check** and **Open the Error Log** links that open those sections here.

The sections are listed down the left, each with its icon, the same way **BarnCRM Settings**
lists its sections. On a phone or a narrow window the list becomes a **Show** box at the top
of the page: choose a section there. Either way, once you choose, the keyboard focus moves to
the section, so a screen reader reads its name and you can Tab straight into it.

| Section | What it answers | Who sees it |
|---|---|---|
| **Overview** | A tile for each section, grouped under **Check Your Data** and **Check Your Setup**. A tile's badge gives its state at a glance (see below). Select a tile to open its section. | Everyone who can open the page |
| **Data Quality** | Which records need tidying up: people with no household, empty households, orphaned memberships and addresses, incomplete or failed primary addresses, people nobody can reach, deceased people who can still be emailed, and people not changed for years. Each check shows its count, a **Needs Attention** or **All Clear** badge, and **Open in Find**. See [Data Quality](data-hygiene.md). | Anyone with **Find and Export Records** |
| **Field Use** | How often each field of a kind of record is filled in, by record type, with saved counts for trends. See [Field Use](field-utilization.md). | Administrators |
| **Data Dictionary** | Every field you can see on the kinds of record you choose, with type, length, required, unique, picklist values, help text and formula, and optionally a fill rate, as a table and a CSV download. See [Data Dictionary](data-dictionary.md). | Administrators |
| **AI-Readiness Export** | One zip for an AI tool you choose: a plain-language README, a schema.json of your kinds of record, fields and relationships, the data dictionary, data quality notes and, if you want, record files with sensitive fields left out or masked. BarnCRM calls no AI service. See [AI-Readiness Export](ai-readiness-export.md). | Administrators |
| **Health Check** | Whether BarnCRM is set up the way it should be, with a fix for some findings. Runs only when you ask: opening it shows the last full run (when it ran and its counts, with **Run Again**), or **Run Health Check** when it has never run. See [Health Check](health-check.md). | Everyone who can open the page; only someone with **Manage BarnCRM Settings** can run a fix |
| **Errors** | How many Error Log entries nobody has read, the most recent ones, **Mark Acknowledged**, and a link to the full Error Log. See [Error Log](error-log.md). | Administrators |
| **Storage and Limits** | How much of your org's data and file storage, daily API requests, background jobs and single emails are used, each as a bar with a **Near Limit** badge at 80% or more, and how many records BarnCRM keeps for imports, undo, errors, saved field counts and Setup changes, at about 2 KB a record. Read only. For a holder of **BarnCRM Bulk Delete**, **Archive Records** opens Find ready to [archive](archive-by-query.md) old records to a file and free storage. For a holder of **BarnCRM Admin**, **View Archived Records** opens Data Manager's [Archived Records](archive-rules.md#6-archived-records-looking-records-up) panel. | Administrators |
| **Unused Setup** | Setup nobody seems to use: active users who have not logged in for 90 days, permission sets nobody is assigned, reports not run for 365 days, email templates never used, flows left inactive, scheduled jobs owned by inactive users, objects near their custom field limit, and record types no record uses. Each line gives a count, up to five names and **Open in Setup**. Read only: you decide what to remove, in Setup. See section 5. | Administrators |
| **Access Explorer** | Who can see or change what, and why: one person's (or one permission set's) object and field access with the profile, permission sets and groups that give it; who has access to one kind of record or field; BarnCRM's own permission sets with the Tab Access Check; a side-by-side comparison of two people or two permission sets; and a Modify All report of who holds Modify All Data, View All Data and object-level Modify All and View All, each read only with a CSV download; and **Change Field Access**, which gives or removes Read and Edit on your own permission sets with a preview and undo. See [Access Explorer](access-explorer.md) and [Field Access Manager](field-access-manager.md). | Administrators |
| **Setup Changes** | Who changed what in Setup, and when, from the Salesforce Setup Audit Trail, kept beyond Salesforce's 180 days (two years unless you change it). Filter by day, section and words, and download as CSV. A nightly job copies new changes; **Copy New Changes Now** copies them at once. Read only toward Setup. See [Setup Changes](setup-changes.md). | Administrators |
| **Report Subscriptions** | BarnCRM's reports (every report in a BarnCRM folder you can see, such as New Versus Retained Donors, LYBUNT Donors or Errors Logged by Day), each a link to the report and, once the org connection is set up, a **Subscribe** button: choose **Daily**, **Weekly** (and the day) or **Monthly** (and the date), and the time in your own time zone, then **Save**. A background job creates your own Salesforce report subscription through the org connection (`Barn_Org_Connection`), or updates it if you already subscribe to that report, and the line under the report says **Subscribed** or why not. Salesforce sends the email; change or remove the subscription from the report's own **Subscribe** button. Salesforce allows each person 7 report subscriptions in most orgs; when none are left the page says so. Subscribing here needs **BarnCRM Metadata Admin**, Customize Application and Modify Metadata (the connection's own rule); anyone else opens the report and uses its **Subscribe** button. See [Creating a New Field From an Import](import-new-fields.md) for the connection. | Administrators |

"Administrators" means anyone with the **Manage BarnCRM Settings** permission, which the
**BarnCRM Admin** role carries. A section you cannot use is not shown.

Org Optimizer never changes a record by itself. Every change is a button you press in a
section, and each section's own page in this guide says what that button does.

**Tile badges on Overview.** Opening the page runs no check, so a badge shows only what is
already known:

| Tile | Badge |
|---|---|
| **Errors** | **{n} New** when Error Log entries are unread, **All Clear** when none are. Read as the page opens (one small count). |
| **Health Check** | The last full run: **Needs Fixing: {n}**, **Worth Knowing: {n}**, **All Clear**, or **Not Run Yet**, the same words the report uses for its findings. The **Health Check** section shows the same run with its date. Updated when you come back to **Overview** after a run. |
| **Data Quality** | **{n} Need Attention** (checks that found records) or **All Clear**, once you have opened the section. |
| **Storage and Limits** | **Data Storage {n}%** once you have opened the section, in warning colors from 80%. |

**Opening a section from a link.** A link can open the page straight at a section by adding
`c__section=` and the section's name to the page address, for example
`/lightning/n/Data_Hygiene?c__section=healthCheck` (once BarnCRM has a namespace, the key and
the tab carry its prefix instead of `c__`). The names are `overview`, `quality`,
`fieldUtilization`, `dataDictionary`, `aiExport`, `healthCheck`, `errors`, `storage`, `setup`,
`setupChanges` and `accessExplorer`. A name you cannot use, or one the page does not know,
leaves the page on **Overview**. Opening **Health Check** this way shows the last run; it does
not start a new one.

**About This Tool**, under the page header, explains the page. It is open on your first visit
and closed after that; open it again whenever you like. Your choice is kept in your browser
only.

## 2. Where It Comes From

Org Optimizer and Health Check are the optional **BarnCRM Org Optimizer** package, offered in
both editions and needing Core only (see [Installing](installing.md) and
[Module Manager](module-manager.md)). Installing it turns them on; there is no separate switch.
Without it there is no **Org Optimizer** tab, Data Manager has no **Org Optimizer** card, and
**BarnCRM Settings** shows no **Open Health Check** or **Open the Error Log** link. Everything
else works as before: the Error Log, Field History and the nightly jobs are Core's.

1. Open the **BarnCRM Admin Console** app and choose the **Org Optimizer** tab. **Data Manager** also opens it
   from its **Org Optimizer** card.
2. The package gives the tab by role, through two permission sets you never assign by hand:
   BarnCRM Admin holders get **Org Optimizer Admin**, with every section (the person who
   installs the package gets it too); BarnCRM Staff, Read Only, Find and Export, Bulk Update
   and Bulk Delete holders get **Org Optimizer**, the tab with **Overview** and **Health
   Check** to read, and **Data Quality** when they also have **Find and Export Records**.

Duplicates are not a section here: they are on the **Duplicate Matching** tab, which
the **Duplicate Matching** section of **BarnCRM Settings** opens.

## 3. A Five-Minute Walkthrough (as Maria)

Start from the sample data (see [Sample data](sample-data.md)).

1. Open the **Org Optimizer** tab. **Overview** shows a tile per section, each with one line.
   The **Health Check** tile says **Not Run Yet** on a new org.
2. Select the **Data Quality** tile. The ten checks count as the section opens. **People with
   No Household** says **0** on fresh sample data, with an **All Clear** badge.
3. Choose **Field Use**. In **Kind of record** choose **Account**, and watch the table
   fill. Sort by **Filled** to see the fields nobody uses.
4. Choose **Health Check** and press **Run Health Check** (or **Run Again**, if it has run
   before: the section first shows that run). The findings appear, most serious first, each
   with what to do.
5. Choose **Storage and Limits**. **Data Storage (MB)** shows how much of your allowance is
   used, and **What BarnCRM Stores** lists the sample data's import and error records.
6. Choose **Unused Setup**. In a fresh org most lines say **0**; any with a count list the
   first five names, and **Open in Setup** takes you to the page where you can remove them.
7. Choose **Setup Changes** and press **Copy New Changes Now**, then **Refresh** after a minute:
   the last 180 days of Setup changes are listed, newest first. Type a field's name in
   **Search** to see who changed it.
8. Go back to **Data Quality** and press **Recount**: the counts are fresh each time you ask.
9. Choose **Overview**. The **Data Quality**, **Health Check** and **Storage and Limits** tiles
   now carry badges for what you just looked at.

## 4. Why Sections Load Only When Opened

Some checks read every person or every household, and Health Check reads your org's setup.
On a large database that takes seconds. Opening the page runs none of it: each section runs
the first time you open it, and Health Check runs only when you press its button. Switching
back to a section you already opened shows what it found, and each section has its own
**Recount**, **Count Again** or **Run** button for fresh numbers.

## 5. What Unused Setup Checks

Each check reads as you, so it sees what your own access lets you see in Setup. A check that
your access or your org does not allow says **Could not check** and the others still run.
Each count stops at 1,000 and then says **More than 1000**.

| Check | What counts | Left out |
|---|---|---|
| Active Users Who Have Not Logged In for 90 Days | Active, full Salesforce users whose last login is more than 90 days ago (or the days you set), or who never logged in. | Inactive users, and portal and integration user types. |
| Permission Sets Nobody Is Assigned | Your own permission sets with no user assigned. | Profile permission sets, permission sets from installed packages, and those inside a permission set group. |
| Reports Not Run for 365 Days | Reports nobody has run for a year (or the days you set), or ever. Only reports you can see are counted. | Reports from installed packages. |
| Email Templates Never Used | Templates that have never been sent and are more than 90 days old. | Templates from installed packages, and new ones. |
| Inactive Flows (listed under **For Developers: Old Code and Flows**) | Flows with no active version, last changed more than 90 days ago. | Flows from installed packages, and recent work. |
| Scheduled Jobs Owned by Inactive Users | Scheduled jobs still waiting to run whose owner is no longer active. These may stop working. | Finished and deleted jobs. |
| Objects Near Their Custom Field Limit | Account, Contact and BarnCRM's own objects with 80% or more of the custom fields your edition allows (100 on Professional, 500 on Enterprise and Developer, 800 on Unlimited and Performance, 500 when the edition is not known). Each example says how many of how many. | Fields from installed packages, which do not count against the limit, and every other object. |
| Record Types No Record Uses, or Inactive | Record types on Account, Contact and BarnCRM's own objects that are inactive, or that no record you can see uses. At most 50 active record types are looked at. | Record types on other objects. |

Two thresholds are settings, in the **Org Optimizer** section of **BarnCRM Settings**: **Days before a user
is unused** (90 unless you change it; 30 to 365) and **Days before a report is unused** (365;
90 to 1,095). The settings page refuses a value outside the range and saves nothing, and each
check's name shows the number in use. The 90 days that keep new email templates and flows out are fixed.
Nothing here is deleted or changed for you:
**Open in Setup** opens the Setup page where you can review and remove each item.

### For Developers: Old Code and Flows

Below the Unused Setup lines, a collapsed part titled **For Developers: Old Code and Flows**
lists the code and flows in your org that are old or undocumented (technical debt). It is
closed each time the section opens, because most admins never need it; select its title to
open it, and again to close it. These checks read only what a Salesforce query can read, so
they run without any extra access, and they list your own setup, not anything from an installed
package.

| Check | What counts | Left out |
|---|---|---|
| Active Apex Classes Below API Version 50 | Active Apex classes saved on an API version below the one in use (50 unless you change it). Salesforce keeps old versions running, but they miss newer behavior and eventually reach retirement. | Classes from installed packages, and inactive classes. |
| Active Apex Triggers Below API Version 50 | The same for Apex triggers. | The same. |
| Flows Below API Version 50 | Flows saved on an older API version, active or not. | Flows from installed packages. |
| Active Flows With No Description | Active flows with an empty description, so nobody can tell what they are for. | Inactive flows and flows from installed packages. |
| Inactive Flows | The check described above: flows with no active version, last changed more than 90 days ago. | Flows from installed packages, and recent work. |

The version is a setting, **Old API version**, in the **Org Optimizer** section of **BarnCRM
Settings**. It starts at **50**; anything from 21 to 80 is accepted, and the settings page
refuses a value outside that range. Each check's name shows the number in use. Counts stop at
1,000, show up to five names, and each has an **Open in Setup** link, as above.

**Not covered.** These checks do not look at validation rules, workflow rules, process
builders, Lightning web or Aura components, Visualforce pages, or anything inside an installed
package, and it does not look inside a flow (for example, elements built on old versions).
Reading those needs a Salesforce developer interface that BarnCRM does not use, so the page says
what it covers and leaves the rest to Setup. Open **Setup**, **Flows**, **Apex Classes** and
**Apex Triggers** to act: the page changes nothing.

## 6. Common Mistakes

- **Looking for a separate data-quality tab.** The record checks are the **Data Quality**
  section of **Org Optimizer**.
- **Looking for duplicates here.** Duplicate review has its own tab, **Duplicate
  Matching**. The **Duplicate Matching** section of BarnCRM Settings opens it.
- **Seeing only two sections.** The others are for administrators. Ask whoever set up your
  org for the **BarnCRM Admin** role on the **Access** page.
- **Expecting Health Check to run as the page opens.** It runs when you press **Run Health
  Check** (or **Run Again**) in its section. **Open Health Check** in **BarnCRM Settings >
  Health** brings you here.
- **Removing something Unused Setup lists without checking it.** A report nobody runs may be
  on a dashboard, and an inactive flow may be kept as a draft. Open it in Setup first.

## Field Reference

Org Optimizer itself adds no object and no field. Each section reads and writes what its own
page in this guide lists; the Setup Changes section keeps its copy in **Setup Change** records
(see [Setup Changes](setup-changes.md)).
