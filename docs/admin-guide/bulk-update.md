# Bulk Editor

## 1. What It Does

**Bulk Editor** changes up to five fields on every record that matches its conditions, in one
go, without a file. It is the top of the **Bulk Editor** tab (the **Bulk Editor** tile on the
Data Manager tab opens it), and it walks you down one page in five numbered cards:

1. **Kind of Record**: search for and choose the kind of record to change, for example Contact. Only
   objects you may edit are offered.
2. **Which Records**: add conditions in plain words, the same condition rows Record Finder uses (for
   example **Mailing City** **equals** `springfield`). The number of matching records
   updates by itself as you type. With no condition, a warning says the change would reach
   every record of that object, and how many that is. Another warning says when more records
   match than one run may change (the **Most records one Bulk Editor run changes**).
3. **What to Change**: one row per field, up to five. For each field choose **Set To** (a
   value typed to the field: a dropdown for a picklist, a date picker for a date, a yes or no
   choice for a checkbox, a search for a lookup), **Clear**, **Copy From Another Field** (each
   record gets the value of another field on the same record, for example Work Email copied
   into Preferred Email), or **Change With Steps** (each record's own value is changed by a
   short list of steps, the same steps an import uses to tidy a column; section 6).
   Two ready-made step lists are offered on text fields: **Fix Name Capitals** and, on phone
   and short text fields, **Format Phone Number** (section 8). On **Copy From Another Field**,
   **Add Changes** opens the same step list under it: add steps to change the copied value on
   its way, for example **All capitals**. The fields offered to copy from are those whose type
   fits; a line filled in by **Apply a Map** may instead copy, with steps, from a field of any
   type you may read, and the result is saved as the field's type, as **Change With Steps** does.
   **Apply a Map**, above the rows when a saved map fills this kind of record, fills them in
   from a map made in the Field Mapper ([The Field Mapper and Saved Maps](mapper.md), section 6).
4. **Preview**: the first 25 matching records, each changed field shown as its old value and
   its new value, with the cells that change highlighted. A line under the table says how many
   of the records shown already hold the new values, and so will not be saved.
5. **Run**: press **Run Bulk Editor**. A confirmation names the object, the number of
   records and the fields. Over 200 records, you also type the number to confirm. The update
   then runs in the background, in chunks of up to 200 records (the **Batch size for bulk edit and delete** setting), and the page shows its progress and the result.

The same page opens from [Record Finder](find.md): run a search, then choose **Change Records**,
**Bulk Editor**, and Bulk Editor opens already filled in with the search's kind of record and
conditions (conditions on related records stay in the count but are not shown). Nothing runs
until you preview and run. The columns, sort order and **Rows to show** do not carry over: a
change always covers every record the conditions match. The **Open Record Finder**
button under **Job History** on the Bulk Editor page opens Record Finder with a note.

Every change is recorded in the import journal, and each run is listed under **Job History**
right below the cards with its **Undo**. For as long as an import can be undone (30 days unless
your administrator changed it) you can undo a run: each value goes back to what it was, except
where somebody has changed it since.

A Bulk Editor run acts with your own access. It changes only records you may edit, and only fields
you may edit. Your organization's validation rules, duplicate rules and automation run on every
record, as they do on any save. A record that is refused is listed with the reason; the rest
still save.

Values you change by editing Record Finder's results table ([Record Finder](find.md), section 7.6) are saved
the same way, and each save is listed with the Bulk Editor runs under **Job History** on the **Data Manager** tab, its
run log starting "Edited in Record Finder", with the same undo.

## 2. How to Turn It On

1. Bulk Editor needs two permissions: **Bulk Update Records**, and **Record Finder and Export Records**,
   because every Bulk Editor run selects its records with a Record Finder query, whether built in Record Finder or
   in Bulk Editor. The **BarnCRM Admin** role has both. To
   let a staff member run Bulk Editor without making them an admin, assign them the **BarnCRM Bulk
   Editor** and **BarnCRM Record Finder and Export** extra permissions (BarnCRM Settings, **Access**,
   **Extra Permissions**). Neither grants access to any record or field.
   A person without both sees a short message in place of the cards, no Bulk Editor runs under
   **Job History** on the **Data Manager** tab, and no error.
2. The **Data Manager** feature must be on (BarnCRM Settings, **General**), because the tab is
   one of its tools.
3. Optional: open **BarnCRM Settings**, choose **General**, open **Limits and Retention**, and set **Most records one Bulk Editor run changes**
   (default 48,000). A Bulk Editor run that matches more records than this is refused before it
   starts. It cannot be set higher than 48,000, because one Salesforce request can count just
   under 50,000 records, and the count before you confirm has to be exact. **Batch size for bulk edit and delete**, on the same page, also applies to every run, whether it starts on the
   tab or in Record Finder.
4. **Days an import can be undone**, on the same page, is also how long a Bulk Editor run can be
   undone. Each Bulk Editor run keeps the deadline it started with.

## 3. A Five-Minute Walkthrough (as Maria)

Maria wants every volunteer in Springfield whose **Title** is empty to read `Volunteer`.

1. Open the **Bulk Editor** tab (from **Data Manager**, or the App Launcher).
2. Under **1. Kind of Record**, type `con` in the search box and choose **Contact**.
3. Under **2. Which Records**, add the condition **Mailing City** **equals** `Springfield`,
   then **Add Condition**, **Title** **is blank**. The count reads, for example, "37 contacts
   match."
4. Under **3. What to Change**, choose **Title**, keep **Set To**, and type `Volunteer`. To
   change a second field, press **Add a Field** (up to five).
5. Under **4. Preview**, press **Preview**. The table lists up to 25 contacts with **Title**
   going from empty to `Volunteer`, highlighted.
6. Under **5. Run**, press **Run Bulk Editor**. The confirmation says "Change Title on 37
   contacts." Press **Run**.
7. The progress bar shows the percent done. It checks every 3 seconds for the first minute and
   every 10 seconds after that, and tries once more if a check fails before it shows an
   error. When it finishes, the card says how many were updated, how many already held the
   value and how many failed, with each reason. The job's run log, on the Data Job record, also
   says how many no longer matched the query.
8. To put it back, press **Undo** on the run under **Job History**, type the number, and confirm.
   The same runs are listed under **Job History** on the **Data Manager** tab (choose **Bulk
   Editor runs** in **Show** to list only those). The list shows your own runs; someone
   who manages BarnCRM Settings can tick **Show everyone's jobs** to see and undo anyone's.

**Starting from Record Finder.** Start there when you already have the query open, want to see
more columns, or want to save the query; start on the tab when you only want to change
something, since the count, warnings and preview come as you go. Both make the same job. For
example, to give every household in Springfield a capital S:

1. Open **Record Finder**. Choose **Account**, add the column **Billing City**, and add the condition
   **Billing City**, **equals**, `springfield`. Press **Run**.
2. Open the **Change Records** menu and choose **Bulk Editor**. The **Bulk Editor**
   page opens with **Account** and the **Billing City** condition already filled in, and a
   notice saying Record Finder handed them over and nothing has changed. The conditions are the search's
   own, including any conditions on related records (those stay in the count but are not shown
   on the page); changing the kind of record starts the page over.
3. Under **3. What to Change**, choose the field **Billing City**, **Set To**, and type
   `Springfield`, then preview and run as above.

## 4. What Can and Cannot Be Changed

- **Every matching record, not only the rows shown.** Record Finder's **Rows to show** and sort order
  only shape the results table. A Bulk Editor run covers every record the object and conditions
  match, and the preview count says how many that is.
- **Lookup values** are chosen by searching for the record when the lookup points at one kind
  of record. When it can point at several (Owner, for example), paste the record Id.
- **Fields you can choose** are the fields of the query's object that you may edit. Fields on a
  related record are not offered: a Bulk Editor run changes the records the query returns and
  nothing else.
- **Fields BarnCRM keeps itself** are not offered: every rollup total (any field a Rollup
  Definition writes), household greetings, custom names, roles and member counts, primary
  contacts and primary affiliations, last calculated times, the import tag and the sample data
  marks. These are the same fields an import never writes. Formula, auto-number and system fields cannot be edited by
  anyone, so they are not offered either. Change what they are calculated from instead.
- **Objects BarnCRM keeps itself** cannot be changed by Bulk Editor: imports and their journal, import
  templates, the error log, settings and setting changes, automation settings, rollup
  definitions, duplicate dismissals and saved queries. Salesforce's own setup objects (users,
  profiles, permission sets, record types and the like) cannot either; use Setup.
- **Copy from another field** offers only fields whose values fit: a field of the same type;
  any text, email, phone, URL or picklist into a text field; any number into a number field;
  and a lookup into a lookup that can point at the same kind of record.
- **Household names.** A household's name is kept by household naming, so a Bulk Editor run on
  **Account Name** leaves every household as it is and lists each one with the reason; the
  organizations in the same query are changed. To give one household a name of its own, open
  the household, check **Custom name** and type the name (see
  [Household naming](household-naming.md)).

## 5. Common Mistakes

- **"This changes every contact."** No condition is set. Add one, unless you mean every
  record.
- **"More records match than one run may change."** Narrow the conditions, or run it in parts
  (one filter per postal code range, for example). The **Run** card stays disabled until the
  count is within the limit.
- **"More records match now than the 37 you confirmed."** Somebody added or changed records
  between your preview and your confirmation. The run counts again; nothing was changed. Press
  **Preview** again and confirm the new number.
- **The preview shows a reason in place of a new value.** That record cannot take the value
  (for example a step result too long for the field, or a household name, which household
  naming keeps). The run leaves that record as it is and lists it with the reason.
- **Nothing is highlighted.** Every record shown already holds the new values. Check the field
  and value; the run would change only records outside the sample, if any.
- **Some records failed.** A record fails when a validation rule, a duplicate rule, a locked
  record (for example a posted gift) or your access refuses the save. Each is listed with the
  reason on the job. Fix those records by hand, or fix the cause and run a new Bulk Editor run over
  them.
- **Fewer records were updated than you confirmed.** A record that changed after you confirmed,
  so that it no longer matches the query, is left alone and counted as "no longer matched". A
  record that already held the new value is not saved, so it has nothing to undo.
- **The undo did not put everything back.** A value somebody changed after the Bulk Editor run is
  kept, on purpose, because putting back the old value would silently overwrite their
  correction.
- **The job was stopped part way.** A job stopped in Setup, or by Salesforce, saved the records
  of the chunks that ran before it stopped. It shows as **Failed**, and **Undo** asks you to
  confirm the number of values those chunks saved, then puts them back. A job also stops when
  your access to the object or a field is taken away while it runs; the run log says why, and
  the records it had not reached are left as they were. When Salesforce stopped part of the
  job, the run log also says how many of the confirmed records were not reached; run a new
  Bulk Editor run over them, in smaller parts if automation on them is heavy, or lower **Bulk
  chunk size** in BarnCRM Settings (Import) so each chunk saves fewer records.
- **"The old and new values of this record are too long to keep for an undo."** A very long
  text value (tens of thousands of characters) cannot be kept for an undo, so that record is
  left as it was rather than changed without one. Change it on the record itself.
- **Something went wrong and the message says to check the Error Log.** An unexpected error
  was recorded in the **Error Log** tab with the details your administrator needs.

## 6. Changing Values with Steps

**Change with steps** changes each record's own value rather than giving every record the same
one. Choose the field, choose **Change with steps**, then **Add a Change** (up to ten). Steps run
in the order listed; move one with its **Move Up** and **Move Down** arrows, or drag it by its
handle (press and hold on a touch screen; Space and the arrow keys from the keyboard):

| Step | What it does | Example |
|---|---|---|
| **Remove extra spaces** | Removes spaces at the start and end, and turns several in a row into one. | `  Ana   Ramirez ` becomes `Ana Ramirez` |
| **All capitals** | Writes every letter as a capital. | `ca` becomes `CA` |
| **All lower case** | Writes every letter small. | `ANA@EXAMPLE.ORG` becomes `ana@example.org` |
| **Capitalize each word** | A capital at the start of each word, the rest small. | `springfield` becomes `Springfield` |
| **Find and replace** | Replaces text you type with other text. Tick **Whole value only** to replace only a value that is exactly that text, and **Match capitals** to tell `st.` from `St.`. | `St.` becomes `Street` |
| **Value when empty** | Gives an empty field a value. | empty becomes `Unknown` |
| **Add other fields** | Adds the values of other fields of the same record after this one, with a separator you choose (a space unless you type another). An empty one is left out. | First Name with Last Name becomes `Ana Ramirez` |
| **Read as a date** | Reads a date written month first, day first or year first and writes it the way Salesforce reads it. | day first: `31/12/2025` becomes `2025-12-31` |
| **Map values** | Changes each value listed in a table (up to 100 rows) to the value beside it. A value not in the table is kept, or becomes the value in **Anything else** if you give one. | `M` becomes `Monthly` |
| **If, then** | When the value equals some text, contains it, or is empty, writes the value you give (empty clears the field); **Otherwise** is written when the test fails, or the value is kept. | contains `test`: becomes `Do not mail` |
| **Keep part** | Splits the value at a separator and keeps one part, from the start or the end. | separator `@`, part 2: `ana@example.org` becomes `example.org` |
| **First characters**, **Last characters** | Keeps the first or last number of characters you give. | first 5: `97201-1234` becomes `97201` |
| **Shift a date** | Adds or takes away days or months. Use it on date fields: a date and time field refuses the result, record by record. | minus 30 days: `2025-12-31` becomes `2025-12-01` |
| **Today's date** | Writes today's date, or only into empty fields if you tick **Only when empty**. | empty becomes today |
| **Format digits** | Keeps the digits and writes them into a **Pattern** (one `#` for each digit). **Country code to drop** removes a leading code such as `1`; an extension (`x12`, `ext 12`) is kept as ` x12`. A value whose digits do not fit is left as it is (section 8). | `555.123.4567` with `(###) ###-####` becomes `(555) 123-4567` |

The steps work on the value as text, and the result is then saved as the field's type: a
number field takes `1,250.00` as 1250 (a whole-number field refuses `12.5` rather than drop the
point). A number copied from a text field is read in your locale, as an import reads it: where
the comma is the decimal mark, `12,50` is twelve and a half, and a value that could be read two
ways (`12,50` where the point is the decimal mark) is refused for that record. A checkbox takes `true`, `yes` or `1` as ticked and `false`, `no`, `0` or nothing as
unticked (any other word is refused for that record), and a date field takes `2025-12-31`. A
step reads a date as `2025-12-31` and a date and time as `2025-12-31 09:30:00` in your own time
zone, so a step that changes nothing leaves the value as it was. A step never runs code and
never reads another record.

- **The preview shows each record's own result.** The records in the preview show the
  value before and after the steps, so you can see the change before you confirm.
- **A result the field cannot take is refused for that record only.** A result longer than a
  text field allows, a number field result that is not a number, or a value a restricted
  picklist does not list is not saved; the record is listed with the reason, and the rest still
  save. The preview says so for the records it shows.
- **An empty result clears the field**, as **Clear** would, unless the field is required, in
  which case that record is refused.
- **Text is compared exactly.** A step that only changes capitals (`springfield` to
  `Springfield`) still changes the record, and the undo puts the old capitals back.
- **Change with steps** is offered for text, email, phone, URL, picklist, number, date, date and
  time, and checkbox fields. Lookups are set or copied, not changed with steps.

Deleting the records a query returns is a separate tool with its own permission: see
[Bulk delete](bulk-delete.md).

## 7. Saved Step Lists

The **Saved Step Lists** card at the top of the page keeps a Bulk Editor you will want
again, for example a monthly cleanup of titles. A list holds the object, the conditions and the
changes (with their steps) exactly as they stand on the page.

- **Save as New List**: type a **List Name** (1 to 80 characters; no two lists may share a name,
  capitals ignored) and press **Save as New List**. The button is enabled once an object is
  chosen and the conditions are valid. A saved list is never overwritten: to change one, load it,
  edit it, and save it under a new name (then delete the old one).
- **Load List**: choose a list in **Saved List** (shown as name and object) and press **Load
  List**. The page fills in the object, the conditions and the changes, and counts the matching
  records again. Nothing runs: press **Preview** and **Run Bulk Editor** as usual. If a
  saved change names a field you cannot change on that object now, that change is left out and
  the page says how many (this can only narrow what the run does). If a saved **condition**
  names a field that is gone or that you cannot read, the list is **not loaded at all**: the page
  stays as it was and a message names the missing fields, because leaving a condition out would
  match more records than the list was saved to change. Delete the saved list and set the
  page up again.
- **Rename List**: choose a list, type the new name in **List Name**, and press **Rename
  List**. The list's content is untouched.
- **Delete List**: choose a list, press **Delete List** and confirm. Only the saved list is
  deleted; no record changes.

Lists are org-wide, as every BarnCRM setting is: everyone who can use Bulk Editor (anyone
with **Bulk Update Records**) sees, loads, renames and deletes every list, including lists
someone else saved, so name a list for what it does. A list keeps no records and gives no access: loading it
is the same as setting the page up by hand, and the preview, confirmation and run check
everything as the person running them.

A list is stored as one JSON document in the **Saved Transform** object (**Definition**):
`{ "version": 1, "object": "Contact", "filter": { ... }, "changes": [ ... ] }`. You do not edit
it by hand; Bulk Editor checks it whenever it is saved (an object a Bulk Editor run may not
write, more than five changes, or steps with a problem refuse the save, with the reason).

## 8. Format Phone Number and the Format Digits Step

**Format Phone Number** (an **Action** on phone and short text fields) sets up one ready-made
step, **Format digits**, with the pattern `(###) ###-####` and country code `1`. It shows as
**Change With Steps**, so you can change it. **Format digits** works like this:

- It keeps the digits of the value and writes them into the **Pattern**: each `#` takes the next
  digit and any other character is written as it is. `555.123.4567` becomes `(555) 123-4567`.
- **Country code to drop** (optional, up to three digits): when the digits are exactly that many
  too long and start with the code, it is dropped first. `+1 555 123 4567` and `15551234567`
  both become `(555) 123-4567`.
- An extension (`x12`, `ext 12`, `ext. 12`, `extension 12`) is kept and written ` x12` after the
  number: `555-123-4567 ext. 12` becomes `(555) 123-4567 x12`.
- A value whose digits do not fit the pattern (seven digits, a number from another country, or
  words) is left as it is, so a bad number is never changed into a wrong one. Preview shows such
  records unchanged.

Try another pattern, for example `###-###-####`, by editing the step. The pattern may have
1 to 15 `#` and at most 30 characters. **Format digits** is also offered in the import wizard
(**Change Values**, [Importing](importing.md), section 10).

## Field Reference

Bulk Editor adds one object, **Saved Transform**, for saved step lists. Its runs are Data Job
records with **Operation** Update.

| Where | Field | What it holds |
|---|---|---|
| Data Job | Operation | Import for a file import, Update for a Bulk Editor run, Delete for a bulk delete. |
| Data Job | Bulk Update Definition | The query, the changes (with any steps) and the confirmed count a Bulk Editor run ran with; for a bulk delete, the query and the confirmed count. Written only by Bulk Editor and bulk delete. |
| Data Job | Row Count | How many records matched when the Bulk Editor run started. |
| Data Job | Rows Updated | How many records the Bulk Editor run saved. |
| Data Job | Rows Matched | How many records already held the new values and were not saved. |
| Data Job | Rows Rejected | How many records the platform refused, each with its reason in the journal. |
| Saved Transform | Saved Transform Name | The list's name (1 to 80 characters, unique). |
| Saved Transform | Object | The API name of the object the list changes; set when the list is saved. |
| Saved Transform | Definition | The list as one JSON document; written only by Bulk Editor. |
| BarnCRM Settings, General, Limits and Retention | Most records one Bulk Editor run changes | The most records one Bulk Editor run may change. Default 48,000, at most 48,000. |
| BarnCRM Settings, General, Limits and Retention | Batch size for bulk edit and delete | Records each chunk of a Bulk Editor run or bulk delete handles. Default and highest 200, lowest 10; a job keeps the size it started with. |

The **BarnCRM Bulk Editor** and **BarnCRM Admin** permission sets grant read, create, edit,
delete, view all and modify all on Saved Transform (the last two so anyone can delete another
person's list). Sharing is public read and write, which is what makes a list org-wide.
