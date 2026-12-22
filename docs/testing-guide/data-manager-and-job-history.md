# Data Manager and Job History

Scripts for the Data Manager tab, the Job History list and its undo, the Data Quality checks, Field Usage and job notifications. Setup detail: [Data Manager](../admin-guide/data-manager.md), [Job History](../admin-guide/job-history.md), [Data Quality](../admin-guide/data-hygiene.md), [Field Usage](../admin-guide/field-utilization.md), [Job notifications](../admin-guide/job-notifications.md).

Before you start: an org from [Before you test](before-you-test.md), with Core deployed and sample data loaded unless a script says otherwise. In **BarnCRM Settings**, **General**, the **Data Manager** and **Org Optimizer and Org Checkup** features are **On**.

## T-DM-01: Data Manager Shows Every Card to an Admin

**Purpose:** Confirm the Data Manager tab lists each tool, the import templates, the job list and Salesforce's own tools for an administrator.
**Prerequisites:** admin (see [Test users](before-you-test.md#test-users)).
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | In the BarnCRM app, open the **Data Manager** tab. | The page name **Data Manager** shows once, in the page header with the tab icon, and no other icon or title repeats it. The line **Start a data task, or see and undo what changed.** is under it, then **About This Tool** (open on your first visit) with two short lines on which tool to use and a **Learn More** link. |
| 2 | Look at the tiles. | Four groups in this order: **Bring Data In** (**Super Importer**, **Import Files**, **Saved Maps**), **Find and Change** (**Record Finder**, **Bulk Editor**), **Check and Tidy** (**Org Optimizer**, **Duplicate Manager**), **Careful** (**Delete Many Records**, alone and last). Each tile has an icon, its name and one line of 12 words or fewer; there are no **Open** buttons. **Super Importer** reads "Add or update records from a spreadsheet.", **Record Finder** reads "Find records, then save or export them." and **Bulk Editor** reads "Change fields on many records at once, no file needed." The **Super Importer**, **Record Finder**, **Bulk Editor**, **Org Optimizer** and **Duplicate Manager** tiles show the same icon as their tabs. |
| 3 | Look around the tiles. | There is no warning box anywhere on the page. |
| 4 | Look under **Import Templates**. | The line "A template remembers how a file's columns match fields." with a **Learn More** link, then a table with the columns **Template**, **Loads**, **Arrives Regularly As**, **Last Loaded**, listing the shipped import templates. **Loads** reads **People and organizations** for the people templates, **Gifts** for a gift template, and a plural object name (for example **Accounts**) for a one-object template; never an API name such as `Account`. With no template at all it shows an illustration, **No Import Templates Yet**, and a **Create a Template** button that opens **Import**. |
| 5 | Look at the job list card. | It is headed **Job History**, with a **Refresh** button, a **Show** list and a **Show everyone's jobs** checkbox. With no jobs run yet it shows an illustration, the heading **No Jobs Yet** and the line "Each import, Bulk Editor run, bulk delete, merge and long run is listed here, with its undo where it has one." |
| 6 | Look under **Salesforce's Own Tools**. | Three tiles: **Weekly Data Export**, **Recycle Bin**, **Data Import Wizard**, each with a small new-window icon after its name. |
| 7 | Click the **Recycle Bin** tile. | A new browser tab opens Salesforce's Recycle Bin. Close it. |
| 8 | Close **About This Tool** and reload the page. | It stays closed. |
| 9 | Check the app's navigation bar, in **BarnCRM Console** and in **BarnCRM Admin Console**. | **Data Manager** is there in both. **Record Finder**, **Super Importer**, **Bulk Editor** and **Import Rows** are in neither. In **BarnCRM Admin Console** the tabs are **BarnCRM Settings**, **Data Manager**, **Org Optimizer**, **Duplicate Manager** and **Error Log**, last. |
| 10 | With Fundraising and Volunteers installed, look at the module tabs in the navigation (for example **Gifts**, **Donor Levels**, **Volunteer Hours**). | Each tab has its own icon, and no two BarnCRM tabs show the same one. |

**Cleanup:** None.

## T-DM-02: Each Tile Opens Its Tool

**Purpose:** Confirm every tool tile goes to the right tab, by mouse and by keyboard.
**Prerequisites:** admin.

| Step | Action | Expected result |
|---|---|---|
| 1 | On **Data Manager**, click **Super Importer**. | The **Super Importer** tab opens. |
| 2 | Go back to **Data Manager**. Press Tab until **Record Finder** has the focus ring, and press Enter. | The **Record Finder** tab opens. |
| 3 | Go back. Click **Bulk Editor**. | The **Bulk Editor** tab opens, with its five steps above **Job History**. |
| 4 | Go back. Click **Org Optimizer**. | The **Org Optimizer** tab opens on **Overview**. |
| 4a | Go back. Click **Duplicate Manager**. | The **Duplicate Manager** tab opens on **Review**. |
| 5 | Go back. Click **Delete Many Records**. | A box titled **Delete Many Records** opens, reading "Deleted records go to the Recycle Bin. You can undo a bulk delete from Job History, on this page, for up to 15 days.", with **Cancel** and a red **Continue** button. Nothing else has opened yet. |
| 6 | Click **Cancel**. | The box closes and **Data Manager** stays open. No tab opens. |
| 7 | Click **Delete Many Records** again, and press Escape. | The box closes and nothing opens. |
| 8 | Click **Delete Many Records** again, and click **Continue**. | The **Record Finder** tab opens. |

**Cleanup:** None.

## T-DM-03: What Do You Want to Do? Finds the Tool for a Task

**Purpose:** Confirm the task search above the tiles lists the tools for a typed task, opens them, and offers only tools the person may use.
**Prerequisites:** admin; staff with the **BarnCRM Record Finder and Export** permission set only.

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, open **Data Manager**. | Above the tiles is a search box labelled **What Do You Want to Do?**, reading "For example, merge two households" while empty. |
| 2 | Type `merge two households`. | Under the box, **Merge two households** is first, with **Duplicate Manager** beside it in grey. A screen reader announces the list. |
| 3 | Click **Merge two households**. | The **Duplicate Manager** tab opens. |
| 4 | Back on **Data Manager**, type in turn: `fix capital letters in names`, `import donors`, `find people without email`. | The first result is, in turn: **Fix capital letters in names** (**Bulk Editor**), **Import donors and their gifts** (**Super Importer**), **Find people without email** (**Record Finder**). At most five results show. |
| 5 | Type `delete test records`, then press Tab to **Delete test records** and press Enter. | The **Delete Many Records** box opens, as from the tile. Press **Cancel**: nothing opens. |
| 6 | Type `zebra`. | No results; the line "No tool matches those words. Try other words, or choose a tile below." |
| 7 | As staff, open **Data Manager** and type `delete test records`. | No **Delete Many Records** task is listed (staff cannot bulk delete); only tasks for **Record Finder** or **Org Optimizer** can show. |

**Cleanup:** None.

## T-DM-04: Record Finder, Import and Bulk Editor Open From Data Manager Only

**Purpose:** Confirm Record Finder, Import and Bulk Editor are not in any app's navigation, and open from their Data Manager tiles and from links elsewhere.
**Prerequisites:** admin, and staff with the **BarnCRM Record Finder and Export** permission set.

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, open **BarnCRM Console**, **BarnCRM Console**, **BarnCRM Admin Console** in turn, and check each navigation bar or menu. | **Data Manager** is in all four. **Record Finder**, **Super Importer**, **Bulk Editor** and **Import Rows** are in none. |
| 2 | In **BarnCRM Console**, open **Data Manager** and click **Record Finder**. | The **Record Finder** tab opens and works: choose **Contact** and run a query. |
| 3 | In **BarnCRM Admin Console**, open **Data Manager** and click **Super Importer**. | The **Super Importer** tab opens on its first step. |
| 4 | Open **Org Optimizer**, and press **Open in Record Finder** next to any check. | The **Record Finder** tab opens with that check's query. |
| 5 | As staff, open **BarnCRM Console**. | **Data Manager** is in the navigation; **Record Finder** is not. On **Data Manager**, the **Record Finder** tile opens Record Finder. |

**Cleanup:** None.

## T-DM-05: A Bulk Editor Run Appears in Job History, with a Notification

**Purpose:** Confirm a Bulk Editor run is listed newest first with its counts, the filter works, and the starter gets one bell notification.
**Prerequisites:** admin. In **BarnCRM Settings**, **General**, **Notify people when their long jobs end** is ticked.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Record Finder**. Query Contact where Last Name equals `Whitfield` and run it. | 6 rows: the members of the **Staff Household**. |
| 2 | Choose **Change Records**, **Bulk Editor** and set **Title** to `Test title` on all 6, confirming with the count (steps in [Bulk Editor runs and undo](../admin-guide/bulk-update.md)). | The Bulk Editor run starts. |
| 3 | When it finishes, check the bell at the top of the page. | One new notification titled **Bulk Editor run finished**, reading **6 updated, 0 already right, 0 no longer matched, 0 could not be saved. Open the Bulk Editor run for its log.** |
| 4 | Click the notification. | The Bulk Editor run's **Data Job** record opens, with its run log. |
| 5 | Open **Data Manager** and press **Refresh** on **Job History**. | The Bulk Editor run is first. Its title names the job, **Bulk Editor** and **Contact**, with its status as a badge beside it; the line under it reads **6 matched: 6 updated, 0 already held the new values, 0 failed.**, followed by **Started** and **Can be undone until** with dates, and a row menu holding **Undo**. |
| 6 | In **Show**, choose **Imports**. | The Bulk Editor run is no longer listed. |
| 7 | In **Show**, choose **Bulk Editor runs**, then **All**. | The Bulk Editor run is listed again each time. |

**Cleanup:** Leave the job for T-DM-06.

## T-DM-06: Undo a Bulk Editor Run From Job History

**Purpose:** Confirm the typed-count confirmation guards the undo and the values go back.
**Prerequisites:** admin; T-DM-05 done.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | On **Data Manager**, under **Job History**, press **Undo** beside the Bulk Editor run. | A box opens: **Undo puts back the values on 6 records, except any somebody changed since. Type 6 to confirm.**, with **Type the number of records to confirm**, **Cancel** and **Undo Bulk Editor Run**. |
| 2 | Type `5`. | **Undo Bulk Editor Run** stays disabled. |
| 3 | Press **Cancel**. | The box closes. Nothing is undone; the job still shows **Undo**. |
| 4 | Press **Undo** again, type `6`, press **Undo Bulk Editor Run**. | A success message: **The undo started. Press Refresh to see when it has finished.** |
| 5 | Wait without pressing **Refresh**. | The job's status changes to undoing and then to undone on its own (the list refreshes while a job runs). **Undo** is no longer shown; the counts stay. |
| 6 | Open any Whitfield person. | **Title** is empty again. |
| 7 | Check the bell. | One notification titled **Bulk Editor undo finished**. |

**Cleanup:** None.

## T-DM-07: Undo a Bulk Delete From Job History

**Purpose:** Confirm a bulk delete is listed and its undo brings the record back from the Recycle Bin.
**Prerequisites:** admin (holds **BarnCRM Bulk Delete** from the create script). Create a contact `Dana Deletetest`.

| Step | Action | Expected result |
|---|---|---|
| 1 | In **Record Finder**, query Contact where Last Name equals `Deletetest`, run it, press **Bulk Delete** and confirm with the count (steps in [Bulk delete](../admin-guide/bulk-delete.md)). | 1 row is deleted. |
| 2 | Open **Data Manager**, press **Refresh**. | The bulk delete is first, reading **1 matched: 1 deleted, 0 refused.**, with **Undo**. |
| 3 | Press **Undo**. | **Undo brings back 1 records from the Recycle Bin, except any no longer there. Type 1 to confirm.** |
| 4 | Type `1` and press **Undo Bulk Delete**. | The undo starts; the job reaches undone on its own. |
| 5 | Search for `Dana Deletetest`. | The contact is back. |

**Cleanup:** Delete `Dana Deletetest`.

## T-DM-08: Who Sees Data Manager and What

**Purpose:** Confirm the tab, tiles and job kinds follow each person's permissions.
**Prerequisites:** staff; admin to give and take permissions.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open the BarnCRM app. | No **Data Manager** and no **Org Optimizer** tab. |
| 2 | As admin, open **BarnCRM Settings**, **Access**. Under **Extra Permissions**, give the staff user **BarnCRM Record Finder and Export** with **Give Permission**, and confirm. | A message says the staff user now has the permission. |
| 3 | As staff, wait a minute and reload. Open **Data Manager**. | The tab is there. Only two tiles: **Record Finder** under **Find and Change** and **Org Optimizer** under **Check and Tidy**. There is no **Bring Data In** or **Careful** group. |
| 4 | Look for **Import Templates**, **Job History** and **Salesforce's Own Tools**. | None of them is shown. |
| 5 | As admin, also give the staff user **BarnCRM Bulk Editor**. As staff, reload **Data Manager**. | A third tile, **Bulk Editor**, appears after **Record Finder**, and **Job History** appears with the line **Start a change with Bulk Editor above, or from a saved query in Record Finder (Change Records, Bulk Editor). Recent Bulk Editor runs and their undo are listed here.** There is no **Show** list (one kind of job only) and no **Show everyone's jobs**. |
| 6 | As staff, check whether the admin's Bulk Editor run from T-DM-05 is listed. | It is not: staff see their own jobs only. |

**Cleanup:** As admin, remove both extra permissions from the staff user on the **Access** page.

## T-DM-09: Data Quality Checks and Open in Record Finder

**Purpose:** Confirm the Data Quality section counts each check and opens a check's records in Record Finder.
**Prerequisites:** admin.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Org Optimizer** and choose **Data Quality**. | The **Data Quality** section (a heading with a help icon and **Recount**, no card of its own) shows a spinner (**Counting records**), then nine checks (**Primary Addresses That Failed Verification** is listed only once an address holds a status other than **Unverified**), each with a number, **records found** and a **Needs Attention** or **All Clear** badge, starting with **People with No Household** and ending with **People Not Changed in 5 Years**. |
| 2 | Read **People with No Household**. | **0** on fresh sample data. |
| 3 | Read **Deceased People Who Can Still Be Emailed**. | A number above 0 (sample data has deceased people with an email, for example Sung Silva). |
| 4 | Click **Open in Record Finder** on that check. | A message reads "Opened Data Quality: Deceased People Who Can Still Be Emailed in Record Finder." and the **Record Finder** tab opens with that saved search already run, with no need to press **Run**. Sung Silva is in the list. |
| 5 | Go back to **Data Quality** and click **Recount**. | The spinner shows, the buttons are disabled while it counts, and the same numbers come back. |

**Cleanup:** Delete the saved query **Data Quality: Deceased People Who Can Still Be Emailed** in Record Finder if you want a tidy org.

## T-DM-10: An Empty Household Is Counted, and the Years Setting Is Bounded

**Purpose:** Confirm a new problem shows after **Recount**, and an out-of-range setting is refused.
**Prerequisites:** admin.

| Step | Action | Expected result |
|---|---|---|
| 1 | On **BarnCRM Home**, click **New Household**, rename it `Empty Test Household`, and add nobody. | The household saves. |
| 2 | On **Org Optimizer**, **Data Quality**, click **Recount**. | **Households with Nobody in Them** has gone up by 1. |
| 3 | Open it in Record Finder. | `Empty Test Household` is in the list. |
| 4 | In **BarnCRM Settings**, **Org Optimizer**, set **Years unchanged before flagging a person** to `25` and click **Save**. | Nothing is saved: the value is marked and the page says **A number is outside the range its setting takes, so nothing was saved. Correct the marked value and save again.** (or the server message **Years unchanged before flagging a person takes a number from 1 to 20, so nothing was saved. Change it and save again.**). |
| 5 | Set it to `3`, save, then **Recount** on **Data Quality**. | **Your settings are saved.** The last check now reads **People Not Changed in 3 Years**. |

**Cleanup:** Set the years back to `5`. Keep `Empty Test Household` if you run T-HC-05 next; otherwise delete it.

## T-DM-11: Field Usage Counts, Saves and Compares

**Purpose:** Confirm the on-demand count, the saved counts, the change column, the technical names toggle, and the Required, Default Value and At Default columns.
**Prerequisites:** admin.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Org Optimizer** and choose **Field Usage**. | **Field Usage**, with **Kind of record** set to **Choose a kind of record**. |
| 2 | In **Kind of record**, choose **Account**. | A progress bar fills while it reads **Counted N of N fields.** The table has **Field**, **Record Type**, **Required**, **Default Value**, **Filled**, **With a Value**, **Records** and **At Default** columns, and no **API Name**; rows appear for **Household** and **Organization**. **Account Name** is listed with **Required** checked. |
| 3 | Turn on **Show technical names**, then turn it off again. | The **API Name** column appears after **Field**, then goes away. |
| 4 | Read the line above the table. | **No counts have been saved for this kind of record yet.** |
| 5 | Read the small text under the button group, then click **Save Snapshot**. | The small text reads "Keeps this count so your next count shows what changed." Then **Saved N counts.** |
| 6 | Open any sample organization and fill in **Website**. Return and click **Count Again**. | The Website row for **Organization** shows a higher **Filled**; **Saved** shows the earlier percentage and **Change Since Saved Count** shows the rise. |
| 7 | Check the bell. | No notification for the count. |
| 8 | In **Kind of record**, choose **Address**. | **Status** shows **Default Value** `Current` and an **At Default** percentage no higher than **Filled**; **Verification Status** shows `Unverified`. **Primary** (a checkbox) shows **Filled** 100%, **Default Value** **False** (unless your org changed it) and an **At Default** equal to the share of addresses not marked primary. A field with no default, such as **Street**, has blank **Default Value** and **At Default**. |
| 9 | Sort by **At Default**. | Rows sort by the share; blank rows sort together. |

**Cleanup:** Clear the Website you added. Delete the **Field Usage Snapshot** records if you want a tidy org.

## T-DM-12: Job Notifications Can Be Turned Off

**Purpose:** Confirm the one setting stops notifications while jobs still run.
**Prerequisites:** admin.

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Settings**, **General**, clear **Notify people when their long jobs end** and click **Save**. | **Your settings are saved.** |
| 2 | Run a Bulk Editor run as in T-DM-05, steps 1 and 2, setting **Title** to `Quiet`. | The job completes and is listed in **Job History**. |
| 3 | Check the bell. | No new notification. |
| 4 | Undo the job as in T-DM-06 (type `6`). | The job reaches undone; no notification. |

**Cleanup:** Tick **Notify people when their long jobs end** again and save.

## T-DM-13: Snapshot History Compares, Shows and Deletes Saved Counts

**Purpose:** Confirm the Snapshot History list, the compare choice, the saved rows and the delete.
**Prerequisites:** admin; T-DM-11 done (one saved count for **Account**).

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Org Optimizer**, choose **Field Usage**, and choose **Account**. | After the count, **Snapshot History** appears below the table with one row: **Taken**, **Saved By** (you), **Fields** and **Average Fill Rate**, and the buttons **Compare with this one** (greyed out, it is the one in use), **View** and **Delete**. |
| 2 | Open any sample organization and fill in **Website**. Return, click **Count Again**, then save the count again. | The list now has two rows, newest first. |
| 3 | Fill in another field on an organization, such as **Phone**, then click **Count Again**. On the older row choose **Compare with this one**. | The line above the table names the older save's date, and **Saved** and **Change Since Saved Count** now use the older save. The older row's button is greyed out. |
| 4 | Click **Count Again**. | The comparison is back on the latest save. |
| 5 | On the newer row choose **View**. | Under the list, a table with **Kind of Record**, **Record Type**, **Field** and **Fill Rate** shows that save's rows. |
| 6 | Click **Close**. | The table goes away. |
| 7 | On the newer row choose **Delete**, then **Cancel**. | Nothing is deleted. |
| 8 | Choose **Delete** again and confirm with **Delete Snapshot**. | **Snapshot deleted.** The list has one row, and **Saved** now compares with the older save. |
| 9 | Choose a kind of record with no saved counts, such as **Contact** if you have not saved it. | **No snapshots have been saved for this kind of record yet.** |

**Cleanup:** Delete the remaining snapshot with **Delete** if you want a tidy org.

## T-DM-14: Picklist Value Usage Lists Values, Records and Last Used

**Purpose:** Confirm Picklist Value Usage reads on request and marks used, unused and retired values.
**Prerequisites:** admin; sample data loaded; at least one sample address (its **Status** picklist has **Current**, **Former** and **Undeliverable**).

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Org Optimizer**, choose **Field Usage**, and choose **Address**. | After the count, **Picklist Value Usage** appears under the table with a **Show Picklist Value Usage** button. Nothing is listed yet. |
| 2 | Click **Show Picklist Value Usage**. | A progress bar reads **Checked N of N picklist fields.** A table with **Field**, **Value**, **Status**, **Records** and **Last Used** appears. |
| 3 | Find the **Status** field's rows. | **Current** shows **Active** with a record count and a date. A value no address holds shows **Never Used**, **0** records and no date. |
| 4 | Click the **Status** column heading. | The rows sort by status. |
| 5 | In **Setup**, **Object Manager**, **Address**, **Fields**, **Verification Status**, deactivate one value that addresses hold (a sandbox only), then click **Show Picklist Value Usage** again. | That value shows **Inactive, Still in Data** with its record count. Reactivate the value afterward. |
| 6 | Read the small text above the table. | It explains that **Last Used** is the newest **Last Modified Date** among the records holding the value. |
| 7 | Choose another kind of record. | The table is gone until you click the button again. |
| 8 | On an org with a kind of record holding more than 40,000 records you can see (a full sandbox, or an object loaded for testing), choose it and click **Show Picklist Value Usage**. | The records per value appear first with **Last Used** blank, then a progress bar reads **Finding Last Used dates: read N of N records.** with a **Cancel** button, and Last Used fills in when it finishes. |
| 9 | Click **Show Picklist Value Usage** again and click **Cancel** while the dates are read. | Reading stops after the chunk in flight. A message says the dates stopped after N of N records and names the fields without dates, with a **Continue** button. |
| 10 | Click **Continue**. | Reading carries on from where it stopped (the count does not start from 0) and Last Used fills in. |

**Cleanup:** Reactivate any value you deactivated in step 5.

## T-DM-15: The Field Mapper Matches, Explains and Checks a Map

**Purpose:** Confirm the Field Mapper fills fields from a JSON sample, marks guesses, reads each field as a sentence and checks the map on samples before anything runs. Setup detail: [The Field Mapper and Saved Maps](../admin-guide/mapper.md).
**Prerequisites:** admin; an Account named `Riverside Food Bank`.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Data Manager** and select **Saved Maps**. | **Saved Maps** opens on this page with **New Map** and, with no maps yet, **No maps yet**. |
| 2 | Select **New Map**. Under **From** choose **JSON Data**, paste `[{"profile":{"email":" Pat@Example.ORG ","family_last_name":"Lee","born":"soon"},"order":{"company":"Riverside Food Bank"}},{"profile":{"email":"x@y.org","family_last_name":"Ng","born":"2020-01-02"},"order":{"company":"Nobody"}}]` into **Sample JSON** and select **Use This Sample**. | The **From** pane lists **profile, email**, **profile, family_last_name**, **profile, born** and **order, company**, each with its value. |
| 3 | Under **To**, keep **A Record** and choose **Contact** in **Object to Fill**. | **To** lists **Required** (Last Name), **Suggested** and **All Fields**. **Email** gets **profile, email**. **Last Name** gets **profile, family_last_name** with the badge **Best Guess, Check It** and an **Accept** button; a line above the panes says a guess still needs a check. |
| 4 | Select **Accept** on **Last Name**. | The badge and the line are gone. |
| 5 | On **Email**, select **Changes**, add **Remove extra spaces** and **All lower case**. | The sentence reads "Email gets profile, email, then remove extra spaces, then all lower case." **Preview** shows `pat@example.org`. |
| 6 | On **Birthdate**, select **Pick** and choose **profile, born**. Use the keyboard only: tab to the list, type `born`, press Enter. | **Birthdate** gets **profile, born**. In **Preview**, sample 1 shows **not a date** beside **soon**. |
| 7 | On **Account Name** (the Account lookup), drag **order, company** onto it, then select **Changes**, set **Find the Parent By** to **Account Name** and **When No Parent Is Found** to **Leave it empty**. | The lookup sentence reads "Finds the Account whose Account Name equals order, company; when none is found: leave it empty." |
| 8 | Under **Matching**, set **Match Existing Records By** to **A field** and leave **Field to Match By** empty. | A red notice says part of the map is not complete. Choose **Email**: the notice is gone, a sentence starting "When Email matches, the record is updated" shows with a line on what a field that is not unique risks. |
| 9 | Use **Next Sample** in **Preview**. | Sample 2 of 2: **Account Name** shows **no parent found**. |
| 10 | Select **Check Before Running**. | "2 fields need attention across 2 samples." with one line for **Birthdate** (not a date in 1 samples) and one for **Account Name** (no parent found). Nothing is saved anywhere. |

**Cleanup:** Select **Cancel** (or keep the map for T-DM-16).

## T-DM-16: Saved Maps Save, Rename, Delete and Show in Where Used

**Purpose:** Confirm a map saves only when it is complete, changes in place, and is found by Where Used.
**Prerequisites:** admin; the map of T-DM-15 open in the Field Mapper.

| Step | Action | Expected result |
|---|---|---|
| 1 | Clear **Map Name**. | **Save Map** is unavailable. Type `Event sign-ups`. |
| 2 | Select **Match Fields** after removing the **Last Name** line, so the guess comes back. | **Save Map** is unavailable and a line says to accept or change each guess first. Accept it. |
| 3 | Select **Save Map**. | "Saved Event sign-ups." The list shows **Event sign-ups**, filling **Contact**. |
| 4 | Select **New Map**, name it `event sign-ups` (lower case) with any one field filled, and select **Save Map**. | Refused: a map with that name already exists. Select **Cancel**. |
| 5 | On **Event sign-ups** select **Rename**, type `Event sign-ups 2026` and **Save Name**. | Renamed without a question (no tool links this map in Core). The list shows the new name. |
| 6 | Select **Open**, change any field and **Save Map**. | Saved without a question (no tool links this map in Core). The map keeps its place in the list. |
| 7 | Open **Org Optimizer**, **Field Usage**, **Contact**, and choose **Where Used** on **Email**. | **Event sign-ups 2026** is listed as a **Saved Map** with **Column "profile.email"** and **Matching field**; on **Birthdate**, with **Column "profile.born"**. |
| 8 | Back on **Saved Maps**, select **Delete** on the map, then **Cancel**; then **Delete** and confirm. | Cancel keeps it; confirming removes it from the list. |
| 9 | As a staff user (no Manage BarnCRM Settings), open **Data Manager**. | There is no **Saved Maps** tile. |

**Cleanup:** None.

## T-DM-17: The Job History Tab Lists Data Jobs and Job Runs

**Purpose:** Confirm the Job History tab lists data jobs and job runs in one list, filters them by kind, and opens a job run's record.
**Prerequisites:** admin; T-DM-05 done, and at least one auto-merge run (T-DUP-16) or one year-end statement run with Fundraising.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Admin Console** and look at the navigation. | It has a **Job History** tab and no **Job Runs** tab. |
| 2 | Open **Job History**. | One list, newest first: the Bulk Editor run and each job run, every row with its status badge and dates. A job run's line reads "N processed, N with errors." when it counted records. |
| 3 | Open **Show**. | **All**, the data job kinds you may see, then one entry per kind of job run in the list, such as **Merge** or **Receipt Run**. |
| 4 | Choose **Merge** (or **Receipt Run**). | Only runs of that kind are listed. Choose **All** again. |
| 5 | Select a job run's name. | Its **Job Run** record opens, numbered `JR-` with six digits. |
| 6 | Open **Data Manager**. | Its **Job History** section lists the same jobs and job runs. |
| 7 | Type **Job Runs** in the App Launcher and open it. | The **Job Runs** tab opens with the list views **All Job Runs**, **My Job Runs**, **Merges** and **Runs That Had Errors** (with Fundraising, also **Receipt Runs** and **Thank-You Runs**). |
| 8 | With Fundraising, as a Fundraising staff user, open **BarnCRM Fundraising**. | It has a **Job History** tab listing the statement and thank-you runs; no imports or other data jobs show unless the user may see them. |

**Cleanup:** None.
