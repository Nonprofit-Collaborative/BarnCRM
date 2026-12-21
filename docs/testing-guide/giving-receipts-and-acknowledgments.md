# Fundraising: Receipts and Thank-Yous

Scripts for gift receipts, year-end statements, the receipt lock, receipt letters, thank-yous, donor levels and stewardship plans. Setup detail: [Receipts and year-end statements](../admin-guide/receipts.md), [Thank-Yous](../admin-guide/acknowledgments.md), [Donor levels](../admin-guide/donor-levels.md), [Stewardship plans](../admin-guide/stewardship-plans.md), [Email addresses](../admin-guide/emails.md).

Before you start: an org from [Before you test](before-you-test.md), with Core and Fundraising deployed and sample data loaded unless a script says otherwise.

For every script on this page:

- Open gifts from the **BarnCRM Fundraising** app, so they open on the packaged **Gift Record Page** with its **Receipts** panel. Outside that app, assign the page as the org default for Gift first ([Receipts](../admin-guide/receipts.md), step 2).
- In **BarnCRM Settings**, **Fundraising**, set **Default fund** to **General Fund** and save.
- "Enter a gift" means: in the **BarnCRM Fundraising** app, open **Quick Gift Entry**, choose **Person**, pick the **Donor**, type the **Amount**, set **Payment Method** to **Check** and **Fund** to **General Fund**, then select **Save**. A **Gift Saved** toast names the new gift number.
- **Rosa Hall** and **Susan Ortiz** have no gifts in the sample data, so their totals start empty.

## T-RCPT-01: Set Receipt Numbering and Check the Shipped Letters

**Purpose:** Confirm the Receipts settings save and both shipped letters exist.
**Prerequisites:** admin (see [Test users](before-you-test.md#test-users)). No receipt issued yet in this org.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, then the **Organization** section. | Your legal name and tax ID are filled in. If the legal name is blank, fill it in and select **Save** (receipts need it). |
| 2 | Open the **Receipts** section. Set **Receipt number prefix** to `TEST`, leave **First receipt number each year** at 1, and leave **Year-end statement tax year** at 0 (last year) or set it to last year. Select **Save**, then reload the page. | **Saving** shows, then **Saved**. After the reload **Receipt number prefix** still reads `TEST`. |
| 3 | Open the **Fundraising** section and select **Open Fundraising Settings**. | Fundraising Settings opens on the **Receipts and Letters** tab, with its purpose line, then the **Receipt Templates** tab. |
| 4 | Open the **Letter** list. | Two letters are listed: the per gift receipt and the consolidated statement. Neither ends in ", not in use". |
| 5 | Read the notes under the editor. | The tax note starts "The tax wording is not in this letter and cannot be edited." and a token list follows "Tokens you can use." |

**Cleanup:** None. Later scripts use the `TEST` prefix.

## T-RCPT-02: Issue a Receipt for a Gift

**Purpose:** Confirm a staff user can issue a numbered PDF receipt from the gift.
**Prerequisites:** staff. T-RCPT-01 done.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Enter a gift from **Rosa Hall** for 125. Open the gift. | The **Receipts** panel reads "No receipt has been issued for this gift yet." and shows **Issue Receipt**. |
| 2 | Select **Issue Receipt**. | Toast **Receipt Issued**: "Receipt TEST-<this year>-000001 has been issued. Click View PDF beside it to open the file." |
| 3 | Read the panel row. | **Number** TEST-<this year>-000001, **Status** Issued, **Amount** 125.00, **Issued** today, and a **View PDF** link. **Issue Receipt** is gone; a **Why is this receipt being voided?** box and **Void and Reissue** button show instead. |
| 4 | Refresh the page and read **Receipt Number** on the gift. | It holds the same number. |
| 5 | Select **View PDF**. | The file preview opens. The PDF shows the organization's name and address at the top, the amount 125.00, the gift date, the tax ID, and the sentence "No goods or services were provided in exchange for this contribution." |
| 6 | Enter a gift from **Rosa Hall** for 40 with **Status** Pending. Open it and select **Issue Receipt**. | Refused: "A pending or cancelled gift cannot be receipted, because no money has arrived. Mark the gift Received first." No receipt number is added. Set **Status** to Received and select **Issue Receipt**: it is issued. |

**Cleanup:** None. T-RCPT-03 and T-RCPT-04 use the 125 gift.

## T-RCPT-03: The Receipt Lock Refuses Changes to a Receipted Gift

**Purpose:** Confirm amount, date and donor cannot change once a gift carries a receipt number.
**Prerequisites:** staff, then admin for step 5. The receipted gift from T-RCPT-02.

| Step | Action | Expected result |
|---|---|---|
| 1 | On the gift, select **Edit**, change **Amount** to 150, select **Save**. | The save is refused: "This gift has a receipt number, so its amount, date, donor and in-kind description cannot change. Void the receipt and reissue it, or record a refund." |
| 2 | Cancel. Edit again, change **Gift Date** to yesterday, select **Save**. | The same message. |
| 3 | Cancel. Edit again, set **Payment Reference** to `Check 9001`, select **Save**. | It saves: fields not printed on the receipt stay editable. |
| 4 | Edit again. Look at **Receipt Number**. | It is read only. |
| 5 | As admin, open the same gift and select **Delete**, then confirm. | The delete is refused: "This gift has a receipt number, so it cannot be deleted: a donor is holding the receipt. Record a refund or a write-off instead." |

**Cleanup:** None.

## T-RCPT-04: Void and Reissue a Receipt

**Purpose:** Confirm a void needs a reason, keeps the original, and issues the next number.
**Prerequisites:** staff, then admin for steps 5 to 6. The receipted gift from T-RCPT-02.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | On the gift, leave **Why is this receipt being voided?** empty and select **Void and Reissue**. | Toast **Reason Needed**: "Say why this receipt is being voided. A void needs a reason and a date." Nothing changes in the panel. |
| 2 | Type `Amount was entered wrongly` and select **Void and Reissue**. | A dialog **Void Receipt TEST-<this year>-000001?**: "The receipt stays on file as Void and a new one is issued with the next receipt number. This cannot be undone." with **Void and Reissue** (red) and **Cancel**. |
| 2a | Select **Cancel**. | The dialog closes; nothing changes in the panel. |
| 2b | Select **Void and Reissue** again, then **Void and Reissue** in the dialog. | Toast **Receipt Reissued**: "Receipt TEST-<this year>-000001 has been voided and reissued as TEST-<this year>-000002. The original file is unchanged." |
| 3 | Read the panel. | Two rows: 000001 with a grey **Void** badge and **Void Reason** "Amount was entered wrongly"; 000002 with a green **Issued** badge. Each row has **View PDF**. On a phone the rows stack, each value under its column name. |
| 4 | Open **View PDF** on each row. | Both files open; the first is the original PDF, unchanged. |
| 5 | As admin, open the **Receipts** tab in the BarnCRM Fundraising app and choose the list view **Voided Receipts**. Open 000001. | **Replaced By** points at 000002, **Voided On** is today. Opening 000002 shows **Replaces** pointing back at 000001. |
| 6 | On 000002 select **Edit**, change **Issue Date** to yesterday, select **Save**. | The save is refused: "A receipt cannot be changed once it exists. Void it and issue a new one instead." |
| 7 | Open the gift's donor from its **Donor Contact** link. | The **Receipts** list shows 000001 (Void) and 000002 (Issued). |

**Cleanup:** None.

## T-RCPT-05: Generate Year-End Statements

**Purpose:** Confirm a statement run issues one consolidated statement per donor and skips donors on a rerun.
**Prerequisites:** admin. T-RCPT-01 done (statement year is last year). Sample data loaded at least a few weeks ago, or in a month after January, so last year holds gifts.

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Settings**, **Fundraising**, select **Open Fundraising Settings**, then on the **Receipts and Letters** tab the **Year End Statements** tab. | **Year-end statement tax year** shows last year. The runs table, or the **No Statement Runs Yet** empty state. |
| 2 | Select **Generate**. | A success notice above the tabs: "Year end statements are being generated. Click Refresh to see the run's progress below." |
| 3 | Select **Refresh** until the run's **Status** badge stops changing (Queued, then Running, then Completed in green). | One row for last year with **Donors** and **Issued** above zero and **Errors** 0. |
| 4 | Open the **Receipts** tab in the BarnCRM Fundraising app, list view **Year End Statements**. Open one record. | **Type** Consolidated statement, **Statement Year** last year, **Status** Issued, a **Total Amount**, and no **Gift**. Its **Receipt Number** is not the number of any gift receipt from that year: receipts and statements share one counter. |
| 5 | Open the record's file. | One line per gift in that year; the total at the bottom equals the sum of the lines. |
| 6 | Back on **Year End Statements**, select **Generate** again, then **Refresh** until it finishes. | A second row with **Issued** 0: donors who already hold a statement for the year are skipped. |

**Cleanup:** None. Statements cannot be deleted.

## T-RCPT-06: Edit a Receipt Letter, and Only an Admin May

**Purpose:** Confirm the letter editor saves and previews for admins and is read only for others.
**Prerequisites:** admin for steps 1 to 4; staff and read-only for step 5.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the **Receipt Letters** tab in the BarnCRM Fundraising app, **Receipt Templates** tab. Choose the per gift letter in **Letter**. | The editor **The letter donors read** shows the wording, with tokens such as `{{DonorName}}`. |
| 2 | Add the sentence `Testing the letter editor.` at the end. Select **Preview**. | A **Preview for a Sample Gift** section shows the letter filled in for a sample donor, with your sentence and the tax sentences BarnCRM adds. |
| 3 | Select **Save**. | A success notice above the tabs: "Your receipt letter has been saved." |
| 4 | Remove the test sentence and select **Save**. | The same notice again. |
| 5 | Log in as staff, then as read-only, and open the same tab. | Each sees an info notice: "You do not have permission to change the receipt letters. Ask your BarnCRM admin for the BarnCRM Admin role, which carries Manage BarnCRM Settings." The editor and **Save** are disabled. |

**Cleanup:** Step 4 restores the wording.

## T-RCPT-07: Who Can Issue and Who Can Open Receipt Files

**Purpose:** Confirm read-only users cannot issue, and users without a Fundraising permission set cannot open receipt files.
**Prerequisites:** read-only, admin and staff. The gift from T-RCPT-02 (with two receipts).

| Step | Action | Expected result |
|---|---|---|
| 1 | As read-only, open the gift. | The **Receipts** panel lists both receipts with **View PDF**, and shows no **Issue Receipt**, no void reason box and no **Void and Reissue**. |
| 2 | Select **View PDF** on 000002. | The PDF opens: Fundraising Read Only may read receipts. |
| 3 | As admin, open receipt 000002 from **Receipts** and copy its browser address. Open **Rosa Hall**'s household and look at its **Files**. | The receipt PDF is not in the household's files. |
| 4 | As admin, in Setup, **Users**, open the staff user, **Permission Set Assignments**, and remove **Fundraising Staff Access**. | The staff user now holds BarnCRM Staff only. |
| 5 | As staff, open **Rosa Hall**. | The contact opens. |
| 6 | As staff, paste the receipt address from step 3. | Salesforce says you do not have access to the record; the receipt and its file do not open. |

**Cleanup:** Give the staff user **Fundraising Staff Access** again.

## T-RCPT-08: Thank-You Rules and an Emailed Thank You

**Purpose:** Confirm rules queue a gift, an email send records the thank you, and it goes to the preferred email.
**Prerequisites:** admin for steps 1 to 4, staff for steps 5 to 8. Setup, **Deliverability**, **Access level** set to **All email**. A scratch org sends only a few emails a day, so the rules below match only the test amounts.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Settings**, **Fundraising**, turn on **Queue new gifts for thank-yous** and select **Save**. On the **Thank-Yous and Reminders** row select **Open Thank-Yous and Reminders**. | The **Thank-Yous and Reminders** page opens with **Waiting to Go**, then **Recent Runs**, then **Rules (Admin)**, which is open for an admin, then the **Pledge Reminders** section with no card or icon of its own. |
| 2 | Select **New Rule**. **Rule Name**: `Test email`, **Order** 10, **Active** on, **Channel** Email, **Email Template** **BarnCRM: thank you for your gift**, **Minimum Amount** 7777, **Maximum Amount** 7777. Select **Save**. | Toast "The rule has been saved." The rule is listed with **Matches** "7777 and up, up to 7777". |
| 3 | Select **New Rule**, **Channel** Email, leave **Email Template** at **Choose a template**, select **Save**. | Refused: "An email rule needs an email template. Choose one from the list." Select **Cancel**. |
| 4 | Open **Susan Ortiz**. Set **Work Email** to `susan.work@example.org`, **Preferred Email** to **Work**, select **Save**. | The ordinary **Email** now reads `susan.work@example.org` ([Email addresses](../admin-guide/emails.md)). |
| 5 | As staff, enter a gift from **Susan Ortiz** for 7777. Open the gift. | **Thank-You Status** is **To acknowledge**. |
| 6 | Open the **Thank-Yous and Reminders** tab in the BarnCRM Fundraising app. | **Emails Ready to Send** is at least 1. |
| 7 | Select **Send Emails Now**. | "The email send has started. The run below shows how it goes." After a refresh, a run under **Recent Runs** with **Sent** 1 and **Did Not Go** 0. |
| 8 | Open the gift again, then the newest row in its **Thank-Yous** list. | The gift's **Thank-You Status** is **Acknowledged** with today's **Thank-You Date**. The thank-you has **Status** Sent, **Recipient Email** `susan.work@example.org`. |

**Cleanup:** On the rules list, **Edit** `Test email` and clear **Active**. Leave the gift (T-RCPT-10 uses Susan Ortiz).

## T-RCPT-09: Letter Thank Yous, No Double Thanks, and Who May Send

**Purpose:** Confirm the letter file and Mark as sent, that a sent gift is never queued again, and the permission split.
**Prerequisites:** admin for steps 1 and 9 to 11; staff for steps 2 to 6 and 8; read-only for step 7. T-RCPT-08 done.

| Step | Action | Expected result |
|---|---|---|
| 1 | On the Thank-Yous and Reminders page select **New Rule**: `Test letter`, **Order** 5, **Channel** Letter, **Minimum Amount** 8888, **Maximum Amount** 8888. **Save**. | The rule is listed first (lowest order). |
| 2 | As staff, enter a gift from **Rosa Hall** for 8888. Open the Thank-Yous and Reminders page. | **Letters Ready to Merge** is at least 1. **Rules (Admin)** is closed; opened, it shows no **New Rule**, **Edit**, **Move Up** or **Move Down** buttons and no drag handles for staff. |
| 3 | Select **Download Letters to Merge**. | "The letter file is ready on the run below. Merge it, print it, and then choose Mark as Sent." The run shows **Download File** and **Mark as Sent**. |
| 4 | Select **Download File**. | A CSV with a row for the 8888 gift: donor name, greeting, address, amount, gift date, appeal, fund. |
| 5 | Select **Mark as Sent**. | "Those letters are recorded as sent." The 8888 gift's **Thank-You Status** is **Acknowledged**. |
| 6 | Select **Download Letters to Merge** again (or note it is disabled). | The 8888 gift is not in a new file: a thanked gift never returns to the queue by itself. |
| 7 | As read-only, open the Thank-Yous and Reminders page. | The queue counts show. **Send Emails Now**, **Download Letters to Merge** and **Send Emails Nightly** are disabled; no **New Rule** or **Edit**. |
| 8 | As staff, set Rosa Hall's mailing street to `=1+1`, enter another 8888 gift from her, select **Download Letters to Merge** and open the file in a spreadsheet. | The street cell reads `'=1+1` as text, not `2`. On the run, **Files** shows the CSV; in Setup, the file's sharing lists the run with **Internal users** where the org has a site or portal (otherwise **All users**). |

| 9 | As admin, in **Rules (Admin)** select **Move Down** on `Test letter`. | It is listed second, and "Test letter is now rule 2 of 2." is shown. |
| 10 | Drag `Test letter` by its handle back above `Test email`. Then focus `Test email`, press Space, Down arrow and Enter. | Each move saves and is announced; the order numbers read 10, 20 in the new order. |
| 11 | Edit `Test email`, choose a template, then delete that template in Setup (or use a scratch one). Enter a 7777 gift and select **Send Emails Now**. | The failed thank-you's **Failure Reason** names the template and rule `Test email`, and says to edit the rule on the Thank-Yous and Reminders page. |

**Cleanup:** As admin, **Edit** `Test letter` and clear **Active**. Put `Test email` back on **BarnCRM: thank you for your gift**. Put Rosa Hall's street back and mark the second letter sent.

## T-RCPT-10: Donor Levels Place a Donor and Follow a Refund Down

**Purpose:** Confirm the ladder assigns levels from total giving and moves a donor down after a refund.
**Prerequisites:** admin. **Susan Ortiz** holds only the 7777 gift from T-RCPT-08 (or enter it now).

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Settings**, **Fundraising**, select **Open Fundraising Settings**, then the **Donor Levels and Scores** tab. | The **Donor Levels and Scores** section. With no rungs: the **No Levels Yet** empty state reading "You have not created any levels yet. Choose New Level to add the first rung of your ladder." An inactive level shows an **Inactive** badge. |
| 2 | Select **New Level**: **Level Name** `Friend`, **Minimum Amount** 100, **Maximum Amount** 1000, **Active** on. Save. Repeat for `Sustainer` 1000 to 5000 and `Leadership Circle` 5000 with no maximum. | The page lists three rungs, lowest first; the top one reads "and above". |
| 3 | Try a fourth level with **Minimum Amount** 500 and **Maximum Amount** 200. | Refused: "The maximum amount has to be greater than the minimum amount. Leave the maximum empty for the top level of your ladder." Cancel. |
| 4 | In **BarnCRM Settings**, **Fundraising**, turn on **Place donors on levels automatically**, leave **Giving total that sets each level** at total giving, **Save**. Back on the page select **Recalculate Now**. | "Placing every donor on the ladder. This runs in the background and the counts below update when it finishes." After a refresh, **Donors** counts appear and **Donors last placed** shows a time. |
| 5 | Open Susan Ortiz's household. | **Donor Level** reads `Leadership Circle` (total giving 7777). |
| 6 | Open the 7777 gift and select **Refund or Write Off**. Refund 5000 with reason `Level test`. Open the household again after a few seconds. | **Total Giving** 2777, **Donor Level** `Sustainer`. |
| 7 | On the **Households** tab choose the list view **Donor Level Changed This Month** and find the household. | **Donor Level** `Sustainer`, **Previous Donor Level** `Leadership Circle`, **Donor Level Changed** today. The **Contacts** tab has a list view of the same name for people. |
| 8 | As read-only, open the **Donor Levels and Scores** page. | The ladder shows; **Recalculate Now** is disabled. |
| 9 | As admin, note **Donors last placed**, then wait for the next nightly run without changing a level or a donor setting. | **Donors last placed** is unchanged: a quiet night only rescores donors crossing a recency cutoff. |
| 10 | Edit the `Friend` level's **Minimum Amount** to 150 and wait for the next nightly run. | **Donors last placed** shows that night's time: a ladder change places every donor again. |

**Cleanup:** In **BarnCRM Settings**, **Fundraising**, turn **Place donors on levels automatically** off. Clear **Active** on the three test levels.

## T-RCPT-11: A Stewardship Plan Lays Out Tasks on a First Gift

**Purpose:** Confirm a First gift plan creates its tasks once, and the save checks on plans and steps.
**Prerequisites:** admin. A donor with no gifts (for example **Valentina Singh**).

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Settings**, **Fundraising**, select **Open Fundraising Settings**, then the **Stewardship Plans** tab. With no templates yet the section shows **No Templates Yet**. Select **New Plan**: **Plan name** `First gift welcome`, **What Starts It** Manual, **Smallest gift that starts it** 100. **Save**. | Refused: "A minimum amount applies only to the First gift and Gift received events. Clear it, or choose one of those events." |
| 2 | Change **What Starts It** to **First gift**, clear the minimum, leave **On** off. **Save**. | "Saved." The plan is listed with **On** Off, **Steps** 0, **Running Now** 0. |
| 3 | Select the plan, then **Add Step**: **Subject** `Call to say thank you`, **Days after start** 1, **Assign to** Specific user, no **Assigned user**. **Save**. | Refused: "Choose the person this task goes to, or change Assign To." |
| 4 | Change **Assign to** to **Record owner**, **Save**. Add `Send the welcome packet`, 7 days, Record owner. | Two steps listed in order; **Move Up** and **Move Down**, dragging a step by its handle, and Space, arrow keys and Enter on a focused step each reorder them, and each move is announced ("... is now step 1 of 2."). |
| 5 | Select **Turn On** in the plan's row. | **On** reads On. |
| 6 | Enter a gift from **Valentina Singh** for 50. | **Gift Saved**. |
| 7 | Open **Stewardship Plans** in the BarnCRM Fundraising app, list view **Running Plans**. Open the new plan. | **Plan Template** `First gift welcome`, **Status** Running, **Started Date** today, **Contact** Valentina Singh. Its activity shows two open tasks due tomorrow and in 7 days, assigned to the contact's owner. |
| 8 | Enter a second gift from Valentina Singh for 50. Reopen **Running Plans**. | Still one plan for her: the same plan does not start twice while running. |
| 9 | Open Valentina Singh in the BarnCRM Fundraising app. | Her **Stewardship Plans** list shows the one running plan. |
| 10 | As read-only, open Fundraising Settings. Then, as a user with **Fundraising Admin** but without the Manage BarnCRM Settings permission, open its **Stewardship Plans** tab. | Read-only: no **Stewardship Plans** tab. Fundraising Admin without Manage BarnCRM Settings: "You can read the plans here. Changing them needs the Manage BarnCRM Settings permission." **New Plan** is disabled. |
| 11 | As the admin, open the running plan, select **Edit**, set **Status** to **Complete** and leave **Completed Date** empty. **Save**. | Saved, with no error. **Completed Date** is today. |
| 12 | Edit the plan again and set **Status** back to **Running**. **Save**. | Saved. **Completed Date** is empty. |

**Cleanup:** Set the plan's **Status** to Cancelled (its tasks stay). Select **Turn Off** on `First gift welcome`.

## T-RCPT-12: Start a Stewardship Plan by Hand

**Purpose:** Confirm staff can start a plan on a person or organization, the same plan does not start twice, and a read-only user cannot start one.
**Prerequisites:** admin for step 1; staff for steps 2 to 6; read-only for step 7.

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Settings**, **Fundraising**, select **Open Fundraising Settings**, then the **Stewardship Plans** tab. **New Plan**: `After a meeting`, **What Starts It** Manual, a **description** `Use after a donor meeting`. **Save**, add one step `Send a note`, 2 days, Record owner, then **Turn On**. | The plan is listed with **On** On. |
| 2 | As staff, open **Harper Garcia** in the BarnCRM Fundraising app and select **Start Stewardship Plan**. | The **Start a Stewardship Plan** window lists the plans that are on, including `After a meeting`. |
| 3 | Select **Start Plan** without choosing. | Toast "Choose the plan to start." Nothing starts. |
| 4 | Choose `After a meeting`. | "Use after a donor meeting" shows under the list. Select **Start Plan**. Toast "The plan has started. Its tasks are in the task lists of the people they are assigned to." |
| 5 | Refresh Harper Garcia. | Her **Stewardship Plans** list shows the plan, **Status** Running. Start the same plan again: toast says it is already running for her. |
| 6 | Open **The Summit Foundation** and start `After a meeting` there. | Started; the organization's **Stewardship Plans** list shows it. |
| 7 | As read-only, open Harper Garcia and select **Start Stewardship Plan**. | "You can see stewardship plans but not start one. Ask your BarnCRM admin for the Fundraising Staff role, together with the Fundraising Staff Access permission set." No **Start Plan** button. |
| 8 | Covered by `StewardshipStartControllerTest` rather than on screen: starting a plan on a donor the person cannot see (for example a deleted person) is refused with "You cannot see this donor, so no plan was started." | Nothing starts. |

**Cleanup:** As admin, set both plans' **Status** to Cancelled and select **Turn Off** on `After a meeting`.

## T-RCPT-13: List Views for Thank-Yous, Rules, Plans and Templates

**Purpose:** the thank-you and stewardship objects open with All, status and (where it applies) My views.
**Prerequisites:** staff user.

| Step | Action | Expected result |
|---|---|---|
| 1 | From the App Launcher open the **Messages** tab and the list view menu. | **All Messages**, **All Thank-Yous**, **My Thank-Yous**, **Queued Thank-Yous**, **Failed Thank-Yous**, **All Pledge Reminders** and **My Pledge Reminders** are listed. Open a thank-you: its **Kind** is **Thank-You**. |
| 2 | Open **Thank-You Rules**, then **Job Runs** from the App Launcher, and open each list view menu. | **All Thank-You Rules**, **Active Thank-You Rules**, **Inactive Thank-You Rules**; on Job Runs, **Receipt Runs** and **Thank-You Runs** among the views. |
| 3 | Untick **Active** on a rule and refresh **Active Thank-You Rules**. | The rule has left **Active Thank-You Rules** and shows in **Inactive Thank-You Rules**. Tick it again. |
| 4 | Open **Stewardship Plan Templates**. | **All Plan Templates**, **Active Plan Templates**, **Inactive Plan Templates** and **Automatic Plan Templates** are listed. |
| 5 | Open **Stewardship Plans**. | **All Stewardship Plans**, **Running Plans** and **My Stewardship Plans** are listed. A plan you start shows in **My Stewardship Plans**. |

**Cleanup:** none.

## T-RCPT-14: A Donor Who Opted Out of Email Is Thanked by Letter

**Purpose:** Confirm an opted-out donor is never emailed a thank-you and their gift goes in the letter file instead.
**Prerequisites:** admin for steps 1 and 2, staff for steps 3 to 7. T-RCPT-08 done.

| Step | Action | Expected result |
|---|---|---|
| 1 | On the Thank-Yous and Reminders page, **Edit** `Test email` and tick **Active**. Select **Save**. | The rule is listed as active (Email, 7777 to 7777). |
| 2 | Open **Rosa Hall**, tick **Email Opt Out**, select **Save**. | Saved. |
| 3 | As staff, enter a gift from **Rosa Hall** for 7777. Open the Thank-Yous and Reminders page. | **Opted Out of Email, Sent by Letter** is at least 1, and **Letters Ready to merge** counts it too. **Emails ready to send** does not. |
| 4 | If **Send Emails Now** is enabled, select it and refresh after the run finishes (it is greyed out when Rosa's gift is the only email gift waiting). | Any new run shows **Did Not Go** 0. The 7777 gift has no row in its **Thank-Yous** list and its **Thank-You Status** is still **To acknowledge**. Rosa receives no email. |
| 5 | Select **Download Letters to Merge**, then **Download File**. | The CSV has a row for Rosa's 7777 gift, with **Rule** `Test email`. |
| 6 | Select **Mark as Sent** on that run. | The 7777 gift's **Thank-You Status** is **Acknowledged**; its thank-you row has **Channel** Letter. |
| 7 | Open an organization with a primary contact, tick **Email Opt Out** on that contact, and enter a 7777 gift from the organization. Open the Thank-Yous and Reminders page. | The gift is counted under **Opted Out of Email, Sent by Letter**: an organization's thank-you follows its primary contact's opt-out. |

**Cleanup:** As admin, **Edit** `Test email` and clear **Active**. Clear **Email Opt Out** on Rosa Hall and the primary contact, and mark the step 7 gift **Do not acknowledge**.

## T-RCPT-15: One-Step Actions on Gift and Plan Pages

**Purpose:** confirm Cancel Pending Gift, Thank Again, Do Not Thank and Mark Plan Complete change one field after a confirm, and show only where they apply (people-giving-19).
**Prerequisites:** a user with Fundraising Staff Access; a Pending gift; a Received gift whose **Thank-You Status** is **Acknowledged**; a Running stewardship plan.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the Pending gift. | **Cancel Pending Gift** is at the top of the page. |
| 2 | Click **Cancel Pending Gift** and confirm. | A success toast. **Status** is **Cancelled**; the button is gone. |
| 3 | Open the Received, acknowledged gift. | **Thank Again** shows; **Do Not Thank** and **Cancel Pending Gift** do not. |
| 4 | Click **Thank Again** and confirm. | **Thank-You Status** is **To acknowledge**; the gift is counted on the Thank-Yous and Reminders page. **Do Not Thank** now shows instead of **Thank Again**. |
| 5 | Click **Do Not Thank** and confirm. | **Thank-You Status** is **Do not acknowledge**; the gift leaves the Thank-Yous count. |
| 6 | Open the Running plan and click **Mark Plan Complete**, then confirm. | **Status** is **Complete** and **Completed Date** is today. Its open tasks are untouched. |
| 7 | Click **Mark Plan Complete** again. | The window says the plan is not running and offers only **Close**. |
| 8 | As a read-only user, open a Pending gift and click **Cancel Pending Gift**, then confirm. | The window shows the save was refused and stays open; the gift is unchanged. |

**Cleanup:** delete the test gifts and set the plan back to **Running** if it is shared test data.

## T-RCPT-16: Statement and Thank-You Runs in Job History

**Purpose:** confirm receipt and thank-you runs are Job Run records every Fundraising user can see, with only the run fields, and that the letter merge file stays with the person who made it.
**Prerequisites:** admin A and admin B (both Fundraising Admin), a staff user, a read-only user (Fundraising Read Only), and a user without BarnCRM Admin; receipting and thank-yous set up (T-RCPT-01, T-RCPT-08); one letter gift queued.

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin A, start a year-end statement run on the receipt settings page, then open the **Job History** tab in **BarnCRM Fundraising**, and **Job Runs** from the App Launcher with its **Receipt Runs** list view. | The tab sits after **Thank-Yous and Reminders** and lists the run as **Receipt Run**; the list view lists it with a `JR-` number, Kind **Receipt Run**, its status, counts and dates. Selecting the run on Job History opens its record, which shows Receipt Type, Statement Year, Started, Finished, Processed, Produced, Errors and the **Receipts** related list. No merge, adoption or snapshot field shows. |
| 2 | As the staff user and as the read-only user, open the same list view and record. | Both see the run admin A started, with the same fields; neither has **Edit** or **New**. The receipt settings page lists it under recent runs. |
| 3 | As admin A, on the Thank-Yous and Reminders page press **Download Letters to Merge**. | The CSV downloads. The run is listed under **Thank-You Runs** with Channel **Letter** and Status **Ready to merge**; its **Thank-Yous** related list has the letter row. The run record has no file in **Notes and Attachments** or **Files**. |
| 4 | As admin B, open the Thank-Yous and Reminders page. | Admin A's letter run is listed, without a **Download** link. **Mark as Sent** works on it. |
| 5 | As that user, open the **All Job Runs** list view of **Job Runs**, if the user can open it, or query `SELECT Name, Kind__c, Merge_File_Document_Id__c FROM Job_Run__c`. | The receipt and thank-you runs show their number, kind and dates only: Giving's fields are not readable, and querying `SELECT Id FROM ContentDocument` returns no merge file. |

**Cleanup:** delete the two Job Run records as BarnCRM Admin, and the merge file as admin A.
