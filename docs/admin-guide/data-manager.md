# Data Manager

**Package:** Core

## 1. What It Does

**Data Manager** is the one place to start any data task and to answer "what changed last
week, and can I undo it?" It has a tile for each data tool you may use, your import templates,
and **Job History**: one list of every job, imports, Bulk Editor runs, bulk deletes and job runs,
newest first, each with its counts and its **Undo** ([Job History](job-history.md)).

The tools themselves are unchanged. Super Importer, Record Finder, Bulk Editor, Bulk delete,
Org Optimizer and Duplicate Manager work exactly as their own pages in this guide describe;
Data Manager is how you reach them. Each tool has one name, used on its tab, its tile and in
Job History: **Super Importer** brings records in from a spreadsheet, **Record Finder** finds and exports
records, **Bulk Editor** changes many records without a file.

## 2. How to Turn It On

On a new install the **Data Manager** feature is off until you turn it on: tick
**Turn on Data Manager** in **BarnCRM Settings**, **Data Manager**, and save (or leave it ticked in Turn On BarnCRM);
untick it to turn it off again. See [BarnCRM Settings](barncrm-settings.md#turn-on-switches).
While it is off, its pages (Data Manager, Super Importer, Record Finder and Bulk Editor) say so, name
**Turn on Data Manager** in BarnCRM Settings, Data Manager, and give holders of Manage BarnCRM
Settings an **Open BarnCRM Settings** button, and every action that changes records is
refused with the same words wherever it is asked from: committing or undoing an import (a trial
commit included), starting or undoing a bulk update or a bulk delete (archive and delete by file
included, also from Job History), and starting an export to Files. Reading stays open. An
import step of the Migration Assistant, its own module, still commits and undoes. The **Data Manager** tab is in the
navigation of every BarnCRM app (BarnCRM, BarnCRM Console, BarnCRM Admin Console) for anyone with
the **BarnCRM Admin** role or one of the **BarnCRM Record Finder and Export**, **BarnCRM Bulk Editor**
or **BarnCRM Bulk Delete** permission sets.

The page opens with one tile per tool, in short groups. Each tile has an icon, the tool's name
and one line; the whole tile is the control, so select anywhere on it. **About This Tool**,
under the page name, holds the longer help: it is open on your first visit and stays closed
after that unless you open it again (your browser remembers this, for you only). Each tile,
section and kind of job is shown only to people who may use it:

| Group | Tile or section | Needs a file? | Opens | Who sees it |
|---|---|---|---|---|
| **Bring Data In** | **Super Importer** ("Add or update records from a spreadsheet.") | Yes | The **Super Importer** tab (API name `Super_Importer`): people and organizations, gifts with Fundraising, any one kind of record, records with their related records, or deleting the records a file lists, with a preview first | Administrators |
| **Bring Data In** | **Import Files** ("Load documents and attachments from a zip into Files, each linked to its record.") | Yes (a zip) | The Import Files panel, on this page in place of the tiles, with **Back to Data Manager** above it: choose the zip, **Dry Run**, **Load Files**, and your recent loads with **Undo Load** ([Import Files](files-import.md)) | Administrators |
| **Bring Data In** | **Saved Maps** ("Map fields once, check them on samples, and reuse the map.") | No | The Saved Maps panel, on this page in place of the tiles, with **Back to Data Manager** above it: every saved map with **Open**, **Rename** and **Delete**, and **New Map**, which opens the Field Mapper ([The Field Mapper and Saved Maps](mapper.md)) | Administrators |
| **Find and Change** | **Record Finder** ("Find records, then save or export them.") | No | The **Record Finder** tab: find records, save the query, export them to a file | Anyone with **Record Finder and Export Records** |
| **Find and Change** | **Backup Sets** ("Save the records of a saved Record Finder query to files, when you choose or on a schedule.") | No | The **Archive and Backup** tab on its **Backup Sets** tab: your Backup Sets, **Run Now**, **Edit Schedule**, and your recent runs ([Backup Sets](backup-sets.md)); the tile shows only while the optional BarnCRM Admin and Data Management package is installed | Administrators with **Record Finder and Export Records** |
| **Find and Change** | **Archive Rules** ("Move old records out of their object to a file or the big object, now or on a schedule, and look them up or move them back later.") | No | The **Archive and Backup** tab on its **Archive Rules** tab: your rules, the archived record count, **Preview and Run**, and recent runs ([Archive Rules](archive-rules.md)); with the BarnCRM Admin and Data Management package | Administrators, and holders of **Archive Admin**, with **Record Finder and Export Records** and **Bulk Delete Records** |
| **Find and Change** | **Archived Records** ("Look up records archived to the big object and move chosen ones back.") | No | The **Archive and Backup** tab on its **Archived Records** tab: archived records by kind and date, each record's fields, and **Restore** ([Archive Rules](archive-rules.md#6-archived-records-looking-records-up)). Org Optimizer's **View Archived Records** opens the same tab; with the BarnCRM Admin and Data Management package | Holders of the **BarnCRM Admin** or **Archive Admin** permission set; **Restore** also needs **Record Finder and Export Records** and **Bulk Delete Records** |
| **Find and Change** | **Bulk Editor** | No | The **Bulk Editor** tab ("Change fields on many records at once, no file needed."): choose the object and the records, then change up to five fields on every record that matches ([Bulk Editor](bulk-update.md)). To start from a saved query, use Record Finder's **Change Records**, **Bulk Editor** instead | Anyone with **Bulk Update Records** |
| **Check and Tidy** | **Org Optimizer** | No | The **Org Optimizer** tab; the tile shows only while the optional BarnCRM Admin and Data Management package is installed ([Org Optimizer](org-optimizer.md)) | Anyone with **Record Finder and Export Records**, and administrators |
| **Check and Tidy** | **Duplicate Manager** ("Review possible duplicates and merge them.") | No | The **Duplicate Manager** tab ([Duplicates](duplicates.md)) | Administrators, and anyone with **BarnCRM Duplicate Manager** or **BarnCRM Metadata Admin** |
| **Careful** | **Delete Many Records** | No | The **Record Finder** tab, after a confirmation: run a query, then **Bulk Delete** | Anyone with **Bulk Delete Records** |
| | **Import Templates** section | | The templates you import with, and when each recurring file was last loaded | Administrators |
| | **Job History** section | | Imports (administrators), Bulk Editor runs (**Bulk Update Records**), bulk deletes (**Bulk Delete Records**), Backup Set runs (administrators with **Record Finder and Export Records**; nothing to undo), files imports (administrators; undo by typing the number of files saved), job runs such as merges and statement runs (read access to **Job Runs**; each opens its record) ([Job History](job-history.md)) | As shown |
| **Salesforce's Own Tools** | **Weekly Data Export** (your backup), **Recycle Bin**, **Data Import Wizard** (records BarnCRM does not load) | | Salesforce's own page, in a new browser tab | Administrators |

A group with no tile you may use is left out. Each tile's icon is its tab's icon, the same as
in the navigation and the page header.

**What do you want to do?** Above the tiles, a search box finds the tool for a task. Type what
you want to do in your own words, for example "fix capital letters in names", "delete test
records", "merge two households", "import donors" or "find people without email". The tasks
that match are listed, each with the tool that does it; choose one to open that tool (a delete
still asks first, as below). Only tools you may use are listed. When nothing matches, the box
says so; choose a tile instead. The task list is a plain table of phrases in the page's code
(`dataManagerTasks.js`), not a setting.

"Administrators" means anyone with the **Manage BarnCRM Settings** permission, which the
**BarnCRM Admin** role carries.

**Which tool changes many records?** To change the same fields on many records without a file,
use **Bulk Editor** (or a saved Record Finder query, then **Change Records**, **Bulk Editor**). To change records from a
spreadsheet, each row with its own values, use **Super Importer**. To delete records, use
**Delete Many Records** (a Record Finder query, then **Bulk Delete**); to delete the records a
spreadsheet lists by record ID, an administrator who also has **Bulk Delete Records** uses
**Super Importer**, then the **Delete the Records a File Lists** card ([Bulk delete](bulk-delete.md)).

**Delete Many Records** is the last tile, alone in the **Careful** group. Choosing it shows a
**Delete Many Records** box that reads "Deleted records go to the
Recycle Bin. You can undo a bulk delete from Job History, on this page, for up to 15 days."
**Continue** opens the Record Finder tab to choose the records; **Cancel** (or Escape) closes the box and
nothing else happens. Nothing is deleted for good: a bulk delete, and a delete by file, go to
the Recycle Bin, and **Undo** brings them back (section 4).

**Import Templates.** A template remembers how a file's columns match BarnCRM fields, so every
file with the same layout (for example, a monthly donations export) opens already matched.
BarnCRM ships some (**People and Organizations List**, **Organization List**, **Couples and Households**, **Relationships** and **Affiliations**, and with Fundraising the gift and
migration templates). To make your own, open **Super Importer** and choose **One Kind of
Record** in the first step (**What Are You Importing?**): choose the object, type a
**Template name**, and select **Create** ([Importing](importing.md), section 9); for a people
or gift file, choose a template and select **Start a New Template From This One**
([Importing](importing.md), section 6). There is no separate save step: the
column matches, changes and row rules you settle on are saved to the template each time you
import with it. The table's **Loads** column says in words what each template loads:
**People and organizations** for a people file, **Gifts** for a gift file, and for a
one-object template the object's plural name, for example **Addresses** (or its API name when
the object is no longer in the org).
On the page the section shows one line and a **Learn More** link to this guide;
with no template yet it shows **No Import Templates Yet** and a **Create a Template** button,
which opens **Super Importer**.

The **Super Importer**, **Record Finder** and **Bulk Editor** tabs are not in
the apps' navigation: open them from here or the App Launcher (the **Bulk Editor** tab
changes many records without a file, see [Bulk Editor](bulk-update.md), and lists
recent Bulk Editor runs, which **Job History** below shows too). Bookmarks to them still work, and so do the links that open Record Finder from elsewhere
(**Open in Record Finder** on the Org Optimizer page, for example).

## 3. A Five-Minute Walkthrough (as Maria)

Start from the sample data (see [Sample data](sample-data.md)).

1. Open the **Data Manager** tab. The tiles at the top are the tools you can use.
2. Choose **Super Importer**. The Super Importer tab opens. Import a five-row file as
   [Importing](importing.md) describes, then come back to **Data Manager**.
3. Under **Job History** your import is first, named **Super Importer** with its file name, a
   green **Complete** badge, how many people it created, and the date it can be undone until.
   The **Show** list filters by **Imports**, **Bulk Editor runs** or **Bulk deletes**.
4. Choose **Record Finder**, run a query for five people, and use **Change Records**, **Bulk Editor** to
   set a field on them (see [Bulk Editor](bulk-update.md)). Back on **Data Manager**, press
   **Refresh**: the Bulk Editor run is now first.
5. In **Show**, choose **Imports**. Only your import is listed. Choose **All** again.
6. Press **Undo** beside the Bulk Editor run. The box says how many values the undo puts back. Type
   that number and press **Undo Bulk Editor Run**. The job reads **Undoing**, then **Undone**; the
   list updates by itself while a job is running, so you do not need to press **Refresh**.

## 4. Undo From the Job List

Every kind of job is undone the way its own page describes, and every undo asks you to confirm
first, so nothing is undone by a stray click:

| Job | What Undo does | How you confirm |
|---|---|---|
| Import | Removes the people, households, organizations (and gifts, with Fundraising) it created and puts back the values it changed, keeping anything that has since gained a life of its own ([Importing](importing.md), section 5) | The box counts what it would remove and put back, by kind; press **Undo This Import** |
| Bulk Editor run | Puts back the values it changed ([Bulk Editor](bulk-update.md)) | Type the number of values it puts back |
| Bulk delete | Brings the records back from the Recycle Bin ([Bulk delete](bulk-delete.md)) | Type the number of records it brings back |

**Undo** is shown only while a job can still be undone: before its **Undo until** date, and
only once. A job that can no longer be undone is still listed, with its counts.

## 5. Common Mistakes

- **Looking for the Super Importer or Record Finder tab in the navigation.** They are part of Data
  Manager: choose the **Super Importer** or **Record Finder** tile, or type the task in **What do you
  want to do?**.
- **Looking for the Import Rows tab.** It is not in BarnCRM Admin Console's navigation: open an import's
  results in Super Importer, or type **Import Rows** in the App Launcher, which opens the tab
  and its list views.
- **A job is missing from the list.** Each person sees the kinds of jobs they may run: imports
  need the BarnCRM Admin role, Bulk Editor runs and bulk deletes their own permission sets. The list
  shows the ten most recent jobs of each kind; report on **Data Jobs** or **Job Runs** for older ones.
- **Undo is not offered.** The undo window has passed, the job was already undone, or it is
  still running. The job's status says which.
- **Expecting Data Manager to back up your data.** It does not copy your records anywhere. Use
  Salesforce's **Weekly Data Export**, linked under **Salesforce's Own Tools**.

## Field Reference

Data Manager adds no object and no field. Every data job is a **Data Job** record
(`Data_Job__c`), with **Operation** Import, Update or Delete; see the field reference of
[Importing](importing.md), [Bulk Editor](bulk-update.md) and [Bulk delete](bulk-delete.md).
