# Archive by Query

## 1. What It Does

**Archive Records** frees storage by moving old records out of Salesforce into a file you
keep. You pick the records with a [Record Finder](find.md) query (for example, gifts closed before
2015), and BarnCRM:

1. counts the records that match and shows the first five by name, with the kinds of related
   records Salesforce deletes with them, exactly as [Bulk Delete](bulk-delete.md) does;
2. after you type that number to confirm, saves every matching record, with every field you
   can see, as a CSV file in your **Files**, and the related records Salesforce deletes with
   them, each kind in a file of its own;
3. only once the files are saved, deletes the records the way [Bulk Delete](bulk-delete.md) does,
   in the background, with your own access and journaled for undo;
4. only if you chose it and confirmed it a second time, empties those records from the
   Recycle Bin, so they no longer count against your storage and cannot be undone.

If the file cannot be saved, nothing is deleted. The delete takes only the records written to
the file, by their Ids, and never runs the query again to choose them, so a record that only
started to match after the file was saved (for example one that crossed a "more than 365 days
ago" condition at midnight) is never deleted. A record in the file that was changed after the
file was started, or no longer matches the query, is counted as no longer matching and left
where it is. Every deleted record is in the file. If the related records of the records cannot
all be read (for example, more than 10,000 for 100 records), the file is not saved in full and
nothing is deleted. A few kinds of related record cannot be read by their record, so no file
keeps them, though Salesforce still deletes them; the job's run log names any such kind.

Record Finder's Archive Records is the run-once way to use the archive engine that
[Archive Rules](archive-rules.md) (with BarnCRM Admin and Data Management) run on a schedule,
with the same promise: nothing is deleted until the records and their related records are saved.

Archive Records uses Bulk Delete's checks, limits and permissions. Everything in
[Bulk Delete](bulk-delete.md) sections 4 and 5 applies: the objects it refuses, the run limit,
locked records, and refusals listed with the reason.

## 2. How to Turn It On

There is nothing to turn on. Archive Records needs the same permissions as Bulk Delete:
**Bulk Delete Records** and **Record Finder and Export Records**, given by the **BarnCRM Bulk Delete**
permission set (BarnCRM Settings, Access, Extra Permissions). **Bulk Delete Records is in no
role, not even BarnCRM Admin**: give it only to the few people who should delete records in
bulk.

The **Most records one bulk delete removes** (BarnCRM Settings, General, Limits and Retention; default 10,000, at most 48,000) is
also the most records one archive may hold. Run a larger archive in parts, for example one
year at a time.

## 3. A Five-Minute Walkthrough (as Maria)

Maria's org is close to its data storage limit. She wants to keep gifts from before 2015 in a
file and take them out of Salesforce.

1. Run **Org Checkup** and read the **Storage and Limits** finding for **Data storage**. Select
   **Archive Records**: Record Finder opens, ready for an archive. (You can also start in **Record Finder**
   directly.)
2. In Record Finder, choose **Gift**, add the condition **Close Date**, **less than**, `2015-01-01`, and
   press **Run**. Check the results.
3. Open the **Change Records** menu and choose **Archive Records**. The panel opens under the
   buttons with its steps along the top: **Preview**, **Confirm**, **Run**.
4. Press **Preview**. BarnCRM says how many records match, for example 3,410, names the first
   five, and lists what Salesforce deletes with each one.
5. Type `3410` into **Type the number of records to confirm**.
6. Optional: tick **Also empty them from the Recycle Bin**. A warning says this cannot be
   undone. Type `3410` again into **Type the number again to empty the Recycle Bin**. Leave this
   off unless you need the storage back now: records in the Recycle Bin are emptied by
   Salesforce after 15 days anyway, and until then an undo can bring them back.
7. Press **Archive and Delete 3410 Records**. The progress bar first shows the file being
   saved, then the delete. You get a notification when the file is saved (it opens the file)
   and another when the delete finishes.
8. The file is in **Files**, owned by you, named like `Gift-2026-11-11-a1b2c3-part-1`. Each
   kind of related record deleted with the gifts has a file of its own, named by its object and
   the field that links it, like `Gift_Allocation__c.Gift__c-2026-11-11-a1b2c3-part-1`. A very
   large archive is saved in more than one part, each with the header row. Keep the files
   somewhere safe; download them if your org's file storage is also tight.

**Sending the archive to your own storage.** With BarnCRM Integration Builder installed and a connection
set as the **Backup Destination** ([Backup Sets](backup-sets.md#sending-backups-off-platform) and
[BarnCRM Integration Builder](connector.md#backup-destination)), the panel offers **Send the file to your
backup destination before deleting**. Tick it before step 7. BarnCRM saves the file in Files,
sends each part to your storage, and starts the delete only when every part was accepted. If any
part is not accepted, the job ends **Failed**, nothing is deleted, the file stays in Files and the
reason is in the job's log and the Error Log. Without the Integration Builder, a short note says so instead.

## 4. Bringing Records Back

- **Within the undo window, if you did not empty the Recycle Bin:** open **Data Manager**,
  **Job History**, and select **Undo** beside the job, as for any bulk delete. The records come
  back with their Ids, relationships and related records.
- **Later, or after emptying the Recycle Bin:** load the file with **Load one object** on the
  **Super Importer** tab ([Importing](importing.md)). The file's headings are field API names, so each
  column maps to its field. The records come back as new records with new Ids: fields Salesforce
  sets itself (Id, Created Date, Last Modified By and the like) are not loaded, and lookups to
  records that no longer exist stay empty. Load the related records' files after them, the same
  way, pointing their link at the new records.

## 5. Common Mistakes

- **"More records match now than the 3410 you confirmed."** Somebody added records between
  your preview and the delete. Nothing was deleted; the file that was saved is kept. Press
  **Preview** again and confirm the new number.
- **The delete deleted fewer records than the file holds.** Records changed after the file was
  started, or that no longer match the query, are left in Salesforce on purpose (section 1).
  Run the archive again to take them out.
- **Records that match now were left in Salesforce.** Records that started to match after the
  file was saved are not in the file, so the archive leaves them. Run the archive again to take
  them out.
- **The archive file could not be saved.** Your file storage may be full, or you may not be
  allowed to create files. Nothing was deleted; the job shows **Failed** with the reason in its
  run log.
- **Undo says the records cannot be brought back.** The archive emptied them from the Recycle
  Bin. Load the file instead (section 4).

## Field Reference

| Where | Field | What it holds |
|---|---|---|
| Data Job | Operation | Delete, as for a bulk delete. |
| Data Job | Bulk Update Definition | The query, the confirmed count, and for an archive the time the file was started and whether the Recycle Bin is emptied. |
| Data Job | Run Log | The file's name, any related records no file keeps, then the bulk delete's lines. |
| BarnCRM Settings, General, Limits and Retention | Most records one bulk delete removes | The most records one archive or bulk delete may hold. Default 10,000, at most 48,000. |
