# Grants

Scripts for the funder pipeline, reporting requirements with reminders, award schedules, restricted funds, the Grant Calendar, government award fields, the answer library, links to logic model outcomes, funder report templates, the board dashboard, the Grant Finder, application checklists, grant documents, budget versus awarded and renewals. Setup detail: [Grants](../admin-guide/funders.md).

Before you start: an org from [Before you test](before-you-test.md), with Core, Rollup Builder
and Grants deployed. Programs and Fundraising are optional; T-FUN-04 needs Programs and T-FUN-10
Fundraising for their second halves. Grants
works on the platform-only shape. Give the testers their roles on the **Access** page: admin
(Admin role), staff (Fundraising Staff role) and read-only (Read Only role). Each gets its Grants
permission set from the role. Have one organization, `Lakeside Foundation`, with a contact,
`Pat Rivera`.

## T-FUN-01: Add a Grant and Watch the Stage Dates

**Purpose:** confirm a grant needs an organization funder and the stage dates fill themselves in.
**Prerequisites:** staff.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the **BarnCRM Grants** app. | It opens on **Grants Home** (first tab), then **Grant Pipeline**, **Grants**, **Reports**, **Dashboards** (last), and no **Error Log** tab. |
| 2 | **Grants**, **New**. Name `2027 Literacy Grant`, leave **Funder** empty, **Save**. | Refused: **Funder** is required. |
| 3 | Funder `Lakeside Foundation`, Funder Contact `Pat Rivera`, Amount Requested `25,000`, Application Deadline 10 days from today, **Save**. | The grant's page opens on **Overview** (details, and the **Program** card with Programs), with tabs **Money**, **Reporting**, **Writing** and **Related**; on a phone the same tabs. **Money** holds the Payment Schedule, the **Grant Payments** list (Name, Due Date, Amount, Status, Received Date; soonest due first) and the **Restricted Fund Entries** list (Name, Type, Amount, Entry Date, Description; newest first); **Reporting** the **Grant Requirements** list (Name, Type, Due Date, Status, Assigned To; soonest due first), Logic Model Outcomes and Funder Report; each list has **New** and **View All**; **Writing** the Answer Library. **Stage** is **Prospect**; **Submitted Date** and **Decision Date** are empty. |
| 4 | **Edit**, Stage **Applied**, **Save**. | **Submitted Date** is today. |
| 5 | **Edit**, Submitted Date one week ago, Stage **Invited to Apply**, **Save**; then Stage **Applied** again. | **Submitted Date** stays one week ago. |
| 6 | **Edit**, Amount Requested `-5`, **Save**. | Refused: `Amount Requested and Amount Granted can't be negative.` |
| 7 | **Edit**, Grant Start Date today, Grant End Date yesterday, **Save**. | Refused: `Grant End Date can't be before Grant Start Date.` |
| 8 | Try to delete `Lakeside Foundation`. | Refused; Salesforce names the grant. |

**Cleanup:** None (T-FUN-02 uses this grant).

## T-FUN-02: The Grant Pipeline Board

**Purpose:** confirm columns, totals, Mine and the deadlines list.
**Prerequisites:** staff; the grant from T-FUN-01 moved back to **Prospect**; a second grant `Arts Grant` owned by the admin at **Letter of Inquiry**, Amount Requested `10,000`, Application Deadline 3 days ago.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Grant Pipeline**. | Columns **Prospect**, **Letter of Inquiry**, **Invited to Apply**, **Applied**, each with a count and an amount. **Open Requests** counts both grants; **Amount Requested** is 35,000. The number of grants awarded shows as a badge inside the **Awarded This Fiscal Year** tile, not under the tiles. **New Grant** shows once, at the top of the page. |
| 1a | In an org with no open grants, open **Grant Pipeline** as staff. | The empty state shows one **New Grant** button; the top of the page has none. |
| 2 | Read **Upcoming Deadlines**. | `Arts Grant` first with a red `3 days overdue` badge; then `2027 Literacy Grant` with an amber `10 days left` badge. The `2027 Literacy Grant` card shows the same amber badge, its amount in larger type and the owner's initials. |
| 3 | Choose **My Grants**. | Only `2027 Literacy Grant` (the staff user owns it). |
| 4 | Choose **Everyone's Grants**, then a card's menu, **Open**. | The grant's page opens. |
| 5 | Back on the board, click a card's grant name. | The grant's page opens. The totals are tiles; the intro reads `Click a grant to open it`. |

**Cleanup:** None.

## T-FUN-03: Move and Award a Grant

**Purpose:** confirm moving from the menu and recording the award.
**Prerequisites:** staff, the grants from T-FUN-02.

| Step | Action | Expected result |
|---|---|---|
| 1 | On `2027 Literacy Grant`, menu, **Move to Applied**. | `Moved to Applied.`; the card is in **Applied**, and the grant leaves **Upcoming Deadlines**. |
| 2 | Menu, **Move to Awarded**. | A **Record the Grant** dialog asks **Amount Granted** (showing 25,000), **Grant Start Date**, **Grant End Date** and **Restricted**. Tab and Shift+Tab stay inside it; Escape closes it with nothing saved. |
| 3 | Set an end date before the start date, **Save**. | The dialog stays open with the reason. |
| 4 | Change the amount to `24,000`, dates January 1 to December 31 next year, tick **Restricted**, **Save**. | `Awarded. Open 2027 Literacy Grant to build its payment schedule.` with the name as a link. The card leaves the board. **Awarded This Fiscal Year** shows 24,000 and `1 grants awarded`. The grant has **Decision Date** today, **Amount Granted** 24,000, the award dates and **Restricted** ticked. |
| 5 | On `Arts Grant`, menu, **Move to Withdrawn**. | It leaves the board and the deadlines list. |
| 6 | Open `2027 Literacy Grant`'s **Grant History** related list. | Each move is listed. |
| 7 | Create `Drag Grant` at **Prospect**. On the board drag its card by the handle to **Applied**. | `Moved to Applied.`; the card is in **Applied**. The column under the pointer is outlined while dragging. |
| 8 | Tab to `Drag Grant`'s handle, press Space, Right Arrow once, then Escape. | A screen reader hears it picked up, the column and position, then cancelled; nothing moves. |
| 9 | Press Space, Right Arrow until **Awarded**, then Space. | **Record the Grant** opens; close it: the card stays in **Applied**. |
| 10 | On a touch device (or browser touch emulation), press and hold the handle, then drag to **Declined**. | It leaves the board. A quick swipe on the board scrolls instead of dragging. |
| 11 | As read-only, open **Grant Pipeline**. | No handles and no Awarded, Declined or Withdrawn zones; the menu offers only **Open**. |

**Cleanup:** Delete `Drag Grant` as the admin.

## T-FUN-04: The Program a Grant Pays For

**Purpose:** confirm the Program card with and without Programs.
**Prerequisites:** staff; a grant.

| Step | Action | Expected result |
|---|---|---|
| 1 | In an org without Programs, open a grant. | There is no **Program** card. |
| 2 | In an org with Programs and a program `After School`, open a grant. | The card offers **No program** and `After School`; **Save** is disabled. |
| 3 | Choose `After School`, **Save**. | `Program saved.` Reload: `After School` is chosen. |
| 4 | As the admin, delete `After School`, then open the grant. | The card says the program has been deleted or you cannot see it. |
| 5 | Choose **No program**, **Save**. | Saved; the message is gone. |

**Cleanup:** None.

## T-FUN-05: Access, Org Checkup and Sample Data

**Purpose:** confirm the role sets, the read-only view, the Org Checkup finding and sample data.
**Prerequisites:** admin, staff and read-only; `Arts Grant` moved back to **Prospect** with its deadline in the past.

| Step | Action | Expected result |
|---|---|---|
| 1 | In Setup, look at each tester's **Permission Set Assignments**. | Staff holds **Grants Staff**, read-only **Grants Read Only**, the admin **Grants Admin**. |
| 2 | As staff, try to delete a grant. | No **Delete** is offered. |
| 3 | As read-only, open **Grant Pipeline**. | `You can look at the pipeline but not change it.`; card menus offer only **Open**; no **New Grant**. |
| 4 | As the admin, open **Org Checkup**. | `1 grant application is past its deadline`, linked to `Arts Grant`. |
| 5 | Move `Arts Grant` to **Applied** and run Org Checkup again. | The finding is gone. |
| 6 | **BarnCRM Settings**, **Load Sample Data**. | Eight sample grants on the sample organizations: two Prospect, one Letter of Inquiry, one Invited to Apply, one Applied, two Awarded (Youth Programs Award and Summer Reading Sponsorship), one Declined. The Grant Pipeline, Grant Calendar and Board Dashboard tabs show them. |
| 7 | **Remove Sample Data**. | The sample grants are gone; your own grants stay. |

**Cleanup:** Delete the test grants as the admin.

## T-FUN-06: Grant Requirements and the Submitted Date

**Purpose:** confirm requirements belong to their grant and the submitted date fills itself in.
**Prerequisites:** staff; an Awarded grant `Youth Grant`.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | Open `Youth Grant`. In **Requirements**, click **New**. Name `Year 1 report`, leave **Due Date** empty, **Save**. | Refused: **Due Date** is required. **Type** shows Narrative Report and **Status** Not Started. |
| 2 | Due Date 5 days from today, **Assigned To** the staff user, **Save**. | The requirement is in the grant's **Requirements** list. |
| 3 | **Edit**, Status **In Progress**, **Save**. | **Submitted Date** stays empty. |
| 4 | **Edit**, Status **Submitted**, **Save**. | **Submitted Date** is today. |
| 5 | Add `Site visit`, Type **Site Visit**, Status **Accepted**, Submitted Date last week, **Save**. | **Submitted Date** stays last week. |
| 6 | As staff, delete `Site visit`. | Deleted (staff may delete requirements, not grants). |

**Cleanup:** Set `Year 1 report` back to **Not Started** and clear its Submitted Date (T-FUN-07 uses it).

## T-FUN-07: Reminders and Their Settings

**Purpose:** confirm one task and one email per due date, to the right person, as the settings say.
**Prerequisites:** admin and staff; `Year 1 report` from T-FUN-06; the nightly run scheduled ([BarnCRM Nightly Jobs](../admin-guide/nightly-jobs.md); Org Checkup, **Schedule all nightly jobs**).

| Step | Action | Expected result |
|---|---|---|
| 1 | **BarnCRM Settings**, **Grants** (under Fundraising). | **Create tasks for grant deadlines** on, **Email staff about grant deadlines** off, **Days before a deadline to remind** 14. Turn **Email staff about grant deadlines** on and save: **Saving**, then **Saved**; reload and it is still on. |
| 2 | BarnCRM Settings, General, Nightly Jobs panel. | **Grant Requirement Reminders** is listed as a step of the scheduled nightly run. |
| 3 | In the Developer Console run `GrantReminderBatch.startMorning();`, or wait until the next morning. | The staff user has a task `Year 1 report due for Youth Grant` on the grant, due on the due date, and an email with a link to the grant. **Reminder Sent For** on the requirement shows the due date. |
| 4 | Run it again. | No second task or email. |
| 5 | Change the requirement's **Due Date** to 7 days from today and run it again. | A new task and email for the new date. |
| 6 | Clear **Assigned To** and change the due date again; run it. | The task goes to the grant's owner. |
| 7 | Set **Days before a deadline to remind** to `120`. | Refused: from 1 to 90. |
| 8 | Turn both reminder settings off and run it after changing the due date. | Nothing is made. Turn **Create tasks for grant deadlines** back on and leave **Email staff about grant deadlines** off (the shipped values). |

**Cleanup:** Delete the test tasks.

## T-FUN-08: Requirement Deadlines on the Pipeline and in Org Checkup

**Purpose:** confirm requirement rows, Mark Submitted and the overdue finding.
**Prerequisites:** admin, staff and read-only; `Year 1 report` open and due in 7 days; a second open requirement `Q1 financial` due 3 days ago.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open **Grant Pipeline**, **Upcoming Deadlines**. | `Q1 financial` first with a red `3 days overdue` badge, then `Year 1 report` with `7 days left`; under each, its type and `Youth Grant`. Each has **Mark Submitted**. |
| 2 | Click **Mark Submitted** on `Year 1 report`. | `Marked submitted.` with an **Undo** link; the row leaves the list; its **Submitted Date** is today. |
| 2a | Click **Undo**. | `Undone.`; the row is back with **Mark Submitted**; the requirement's **Status** is what it was and **Submitted Date** is empty. Mark it submitted again. |
| 3 | As read-only, open **Grant Pipeline**. | `Q1 financial` is listed with no **Mark Submitted**. |
| 4 | As the admin, open **Org Checkup**. | `1 grant requirement is overdue`, linked to `Q1 financial`. |
| 5 | Set `Q1 financial` to **Waived** and run Org Checkup again. | The finding is gone. |
| 6 | Load sample data. | The **Youth Programs Award** has three requirements: Site visit (Accepted), Quarter 1 financial report (In Progress, due in 10 days), Interim narrative report (Not Started). |

**Cleanup:** Remove sample data; delete the test grants as the admin.

## T-FUN-09: Payment Schedules

**Purpose:** confirm Build Schedule, its checks, Mark Received and the totals.
**Prerequisites:** admin, staff and read-only; a grant `Two Year Award` to `Lakeside Foundation`, **Awarded**, **Amount Granted** 25,000, **Grant Start Date** January 1 next year, **Grant End Date** December 31 the year after.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open `Two Year Award`. | The **Payment Schedule** card shows Amount Granted 25,000, Amount Scheduled 0, Amount Received 0, **Payment Frequency** Annual and **Build Schedule**. |
| 2 | Choose **Quarterly**, then **Annual**. | Eight payments of 3,125, then two of 12,500 on January 1 of each year. |
| 3 | Click **Build Schedule**. | `Saved.`; two **Expected** payments; Amount Scheduled 25,000; **Build Schedule** is gone. The grant's **Payment Frequency** is Annual. |
| 4 | Click **Mark Received** on the first payment. | `Saved.` with **Undo**; it is **Received** with today's date; Amount Received 12,500, on the card and on the grant; the received bar shows 50%. |
| 4a | Click **Undo**, then **Mark Received** on the first payment again. | `Undone.`; the payment is **Expected** with no Received Date and Amount Received is 0; then Received again as in step 4. |
| 5 | In the **Payments** list, set the second payment to **Cancelled**. | Scheduled 12,500. **Build Schedule** stays hidden (a payment is Received). |
| 6 | Create a grant `Not Yet` at **Applied** and open it. Then set it **Awarded** with Amount Granted and Grant Start Date only. | First the card says to record the award first; then `Add the Grant End Date to build a schedule.`; no **Build Schedule**. |
| 7 | As read-only, open `Two Year Award`. | The payments show; no **Mark Received** and no **Build Schedule**. |
| 8 | Load sample data and open **Youth Programs Award**. | Two payments of 17,500: the first Received on the award start date, the second Expected six months later. |
| 9 | As the admin, delete `Two Year Award`. | Its payments go with it. |

**Cleanup:** Remove sample data; delete `Not Yet` as the admin.

## T-FUN-10: Restricted Funds and the Fund Card

**Purpose:** confirm the restricted ledger, its totals, the entries written for received payments, and the Fund card with and without Fundraising.
**Prerequisites:** admin, staff and read-only; a grant `Restricted Award` to `Lakeside Foundation`, **Awarded**, **Amount Granted** 10,000, award dates this year, with **Restricted** ticked and one **Expected** payment of 10,000.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open `Restricted Award` and click **Mark Received** on the payment. | A **Received** entry of 10,000 dated today appears in **Restricted Fund Entries**; **Restricted Received** and **Restricted Balance** are 10,000. Staff cannot edit the entry's **Payment**. |
| 2 | Add a **Spent** entry of 12,000, description `Tutor salaries`. | **Restricted Spent** 12,000; **Restricted Balance** -2,000 (shown, not refused). |
| 3 | Add a **Released** entry of 0. | Refused: the amount must be above zero. |
| 4 | Change the payment's **Amount** to 9,000, then its **Received Date** to the first of the month. | The Received entry follows: 9,000, dated the first. |
| 5 | Set the payment to **Expected**. | The Received entry is removed; the Spent entry stays. |
| 6 | Untick **Restricted**, add a second payment of 500 as **Received**. | No entry is added. |
| 7 | Without Fundraising: look for the **Fund** card. | There is none. Typing text into **Fund** on the grant is refused. |
| 8 | With Fundraising: choose an active fund on the card and click **Save**. | `Saved.` and the fund's name; the grant's **Fund** holds an 18-character ID. Choose **No fund** and save to clear it. |
| 9 | As read-only, open the grant. | The entries and totals show; no **New** on the entries and the fund is shown by name. |
| 10 | Load sample data and open **Youth Programs Award**. | **Restricted** is ticked: Received 17,500, Spent 6,000 (`Tutor stipends`), balance 11,500. |
| 11 | As the admin, delete `Restricted Award`. | Its entries and payments go with it. |

**Cleanup:** Remove sample data.

## T-FUN-11: The Grant Calendar

**Purpose:** confirm the calendar shows the same deadlines as the pipeline, plus expected payments, by month and scope.
**Prerequisites:** admin, staff and read-only; load sample data. As staff, create a grant `Calendar Test` at **Prospect** with **Application Deadline** in 10 days, owned by staff.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open the **Grant Calendar** tab in **BarnCRM Grants**. | This month, today in bold. `Application: Calendar Test` on its day; the sample requirements and the sample award's expected payment on theirs if they fall this month. The tab is next to **Grant Pipeline**. |
| 2 | Open **Grant Pipeline**. | Every application and requirement under **Upcoming Deadlines** that falls this month is on the calendar too; when overdue it has a red badge on the pipeline and is marked with the warning icon and **Overdue** on the calendar (see step 10). |
| 3 | Click **Next Month** until the sample award's second payment shows. | `Grant Payment: Youth Programs Award $17,500.00` (in your currency) on its due date. |
| 3a | Click **Print**. | The print preview shows the month without the app's header, navigation or buttons. |
| 4 | Click the payment, then go back and click `Calendar Test`. | Each opens its record. |
| 5 | Mark the payment **Received** and return to the calendar. | It is gone: only expected payments show. |
| 6 | Choose **My Grants**. | Only `Calendar Test` and requirements assigned to staff or on staff's grants. |
| 7 | As read-only, open **Grant Calendar**. | The same entries for **Everyone's Grants**; nothing to change. |
| 8 | Narrow the window to phone width (or use the Salesforce mobile app). | Only days with entries are listed, one under another, with no sideways scrolling. |
| 9 | With a screen reader, step through the calendar. | The month is announced; each entry is a button that says what it is. |
| 10 | Set `Calendar Test`'s **Application Deadline** to 3 days ago and reload **Grant Calendar** on this month. | The entry shows a warning icon, the word **Overdue** (in its hover text and read out by a screen reader) and bold text, not red text alone. |
| 11 | Look under the month heading. | A legend names the border colours: **Application** (blue), **Grant Requirement** (orange), **Grant Payment** (green), plus the **Overdue** mark. Each entry's border matches its legend colour. |

**Cleanup:** Remove sample data; delete `Calendar Test` as the admin.

## T-FUN-12: Government Award Fields

**Purpose:** confirm the government award fields and their checks.
**Prerequisites:** staff and read-only; a grant `Youth Grant` to `Lakeside Foundation`.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open `Youth Grant` and click **Edit**. | A **Government Award** section with Assistance Listing Number, Grant Number, Federal Agency, Indirect Cost Rate and Match Required; **Funding Source** in the first section. |
| 2 | Set **Funding Source** to `Federal Pass-Through`, **Assistance Listing Number** `84.287`, **Grant Number** `S287C250001`, **Federal Agency** `Department of Education`, **Indirect Cost Rate** `15`, **Match Required** `5000`; **Save**. | Saved; the values show as typed, the rate as `15.00%`. |
| 3 | Change **Assistance Listing Number** to `84287` and **Save**. | Refused: `Assistance Listing Number must be two digits, a point and three digits or capital letters, for example 84.287.` |
| 4 | Set it back to `84.287`, set **Indirect Cost Rate** to `120` and **Save**. | Refused: `Indirect Cost Rate must be from 0 to 100.` |
| 5 | Set the rate to `15` and **Match Required** to `-1`; **Save**. | Refused: `Match Required can't be negative.` |
| 6 | As read-only, open `Youth Grant`. | The Government Award section shows the values; nothing can be edited. |

**Cleanup:** none.

## T-FUN-13: Answer Library

**Purpose:** confirm the answer library: topics, search, copying and the last used date.
**Prerequisites:** staff and read-only; a grant `Youth Grant`; no grant answers yet.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open `Youth Grant`. | An **Answer Library** card: `No answers yet. Keep the application answers you reuse in Grant Answers, a tile on Grants Home.` and a **New Answer** button. |
| 2 | Click **New Answer**: **Answer Title** `Mission (50 words)`, **Topics** `Mission, Organization`, **Answer** `We teach children to read.`; **Save**. Add `Need statement`, **Topics** `need`, with a paragraph of over 60 words. | Both saved; **Last Used Date** is blank. |
| 3 | Back on `Youth Grant`, open the **Topic** list. | `All topics`, `Mission`, `need`, `Organization`. |
| 4 | Choose `Mission`. | Only `Mission (50 words)`, with badges `Mission` and `Organization` and `6 words | Never used`. |
| 5 | Choose `All topics` and search `CHILDREN teach`. | Only `Mission (50 words)`: every word must appear, in any case. Search `zebra`: `No answer matches. Try other words or another topic.` |
| 6 | Clear the search. On `Need statement` click **Show All**, then **Show Less**. | The whole text, then the start with `...`. |
| 7 | Click **Copy** on `Mission (50 words)` and paste into a text editor. | `Copied. Paste it into the application.`; the text pastes exactly; the card shows `Last used` with today's date; the record's **Last Used Date** is today. |
| 8 | As read-only, open `Youth Grant`, click **Copy** on `Need statement`. | The text is copied; no **New Answer** button; its **Last Used Date** stays blank. |
| 9 | As read-only, on **Grants Home** click the **Grant Answers** tile. | The answers are listed; **New** is not offered. |

**Cleanup:** delete the two answers as staff.

## T-FUN-14: Requirements Linked to Logic Model Outcomes

**Purpose:** confirm the optional link from a requirement to a logic model outcome.
**Prerequisites:** Logic Model Builder deployed (steps 1 to 6) and an org without it (step 7); admin and staff with Logic Model Builder access; a logic model "Reading" with an outcome "Students read at home" carrying an indicator "Students reading daily" (unit students) with periods 2024 (target 30, result 20) and 2026 (target 30, result 25), and an activity "Tutoring"; an awarded grant `Youth Grant` with award period 1 January to 31 December 2026 and a requirement `Final report`.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open `Youth Grant`. | A **Logic Model Outcomes** card listing `Final report (Narrative Report)` with **No outcome**. |
| 2 | Open the list. | `No outcome` and `Reading: Students read at home`; the activity is not offered. |
| 3 | Choose the outcome and click **Save**. | `Outcome saved.`; under the requirement `Students reading daily (students)` and `2026: target 30, result 25`; the 2024 period is not shown. |
| 4 | Open `Final report`. | **Logic Model Outcome** holds an 18-character record ID. |
| 5 | Edit `Final report` and type `abc` into **Logic Model Outcome**; **Save**. | Refused: `Choose an outcome or output from a logic model in the Logic Model Outcomes card on the grant's page. This is not one.` |
| 6 | As the admin, delete the outcome in the Logic Model Builder, then reopen `Youth Grant`. | The card says `The outcome this requirement named cannot be found. Choose another.` |
| 7 | In an org without Logic Model Builder, open a grant. | There is no **Logic Model Outcomes** card. |

**Cleanup:** none.

## T-FUN-15: Funder Report from a Template

**Purpose:** confirm the funder report merge template.
**Prerequisites:** admin, staff and read-only users; the awarded grant `Youth Grant` from T-FUN-14 with its requirement `Final report` linked to the outcome; Grant Number `S287C250001`.

| Step | Action | Expected result |
|---|---|---|
| 1 | As the admin, on **Grants Home** click the **Document Templates** tile. | One active template of Kind **Funder report**, **Grant report**. |
| 2 | As staff, open `Youth Grant`. | A **Funder Report** card with **Grant report** chosen. |
| 3 | Click **Download Printable**, then open the downloaded file. | `Report downloaded.`; the file shows the grant name, funder, amount awarded in currency, the award period, `S287C250001`, a requirements table with `Final report`, and the outcome with `2026: target 30, result 25`. |
| 4 | As the admin, add a template `Short` of Kind **Funder report** with body `<p>{GrantName} for {FunderName} {Unknown}</p>`. As staff, reload the grant, choose `Short` and download. | The file shows `Youth Grant for` the funder's name, and `{Unknown}` as typed. |
| 5 | As the admin, rename the grant `Youth <Grant>` and download again as staff. | The name shows as typed, not as markup. |
| 6 | As the admin, clear **Active** on both templates; reload the grant as staff. | The card says no active template is available. |
| 7 | Make **Grant report** active again. As read-only, open the **BarnCRM Grants** app, then `Youth Grant`. | No **Document Templates** tile on Grants Home; the **Funder Report** card still downloads the report. |
| 8 | With Volunteers installed, as a Volunteers Admin who is not a Grants Admin, open **Grant report** from the **Document Templates** tab and change its body. | Refused: "You cannot change templates of this kind. Ask your BarnCRM admin for the permission the module that issues these documents needs." |

**Cleanup:** delete `Short`, rename the grant `Youth Grant`.

## T-FUN-16: Grants Home

**Purpose:** confirm Grants Home's revenue mix, concentration flags and restricted balances.
**Prerequisites:** Fundraising installed; staff with Fundraising read access and staff without it; no other grants awarded this fiscal year. Two organizations, `Lakeside Foundation` and `State Agency`. Awarded with a decision date this fiscal year: `Federal award` (Lakeside, 30,000, Funding Source Federal) and `State award` (State Agency, 20,000, no funding source). Awarded two fiscal years ago: `Old award` (Lakeside, 99,000). In Fundraising, gifts this fiscal year of 12,000 to an active restricted fund `Scholarships` and 38,000 to an unrestricted fund, 5,000 of it from `Lakeside Foundation`.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff with Fundraising access, open the **BarnCRM Grants** app. | It opens on **Grants Home**. Tiles: **Revenue This Fiscal Year** 100,000, **Awarded This Fiscal Year** 50,000, **Gifts to Funds** 50,000. A **Tools** group has a tile per Grants page and list staff can open: Grant Pipeline, Grant Calendar, Grants, Grant Requirements, Grant Answers and Grant Checklist Items (no Document Templates); each opens its page or list. The app menu lists Grants Home, Grant Pipeline, Grant Calendar, Grant Finder and Grants, then the Grantmaking pages, Reports and Dashboards; no setup list. **Revenue Mix**: a bar per line, `Gifts to Funds` 50,000 (50%), `Federal` 30,000 (30%), `Not set` 20,000 (20%). `Old award` is not counted. |
| 2 | Read **Concentration**. | `Lakeside Foundation` 35,000 (35%) first, then `State Agency`, each with a bar; one amber notice holding the two warnings: Lakeside gives 35% (above 25 percent), and the five largest give more than half. |
| 3 | Read **Restricted Balances**. | Under **Restricted Funds: Raised This Fiscal Year**, `Scholarships` 12,000; the unrestricted fund is not listed. |
| 4 | As staff without Fundraising access, open the tab. | Revenue Mix shows `Federal` and `Not set` only, total 50,000; Restricted Balances says `Nothing to show for this fiscal year yet.` |
| 5 | As the admin, give `State award` the Funding Source **State**; reload as staff. | `Not set` is replaced by `State`. |
| 6 | With restricted fund tracking installed, mark `Federal award` restricted and record 10,000 received; reload. | Under **Restricted Grants: Balance**, `Federal award` 10,000, and a **Restricted Grants: Balance** tile of 10,000. |
| 7 | Click **Print**. | The print preview shows the dashboard without the app's header, navigation, Print button or tool tiles. |
| 8 | At phone width, open the tab. | Tiles two to a row; the restricted tables stack each row. |
| 9 | Open `Federal award`. | Its money fields read **Amount Granted**, **Grant Number**, **Grant Start Date** and **Grant End Date**, and its schedule card is **Payment Schedule**; no field of an incoming grant says Award. |

**Cleanup:** none.

## T-FUN-17: Grant Finder

**Purpose:** confirm searching Grants.gov and saving a result as a prospect.
**Prerequisites:** staff and read-only users; the org can reach `https://api.grants.gov`; no organization named after the agency of the result you save.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open the **Grant Finder** tab, type `literacy`, keep **Posted** and click **Search**. | Up to 25 results, each with title, agency, opportunity number, open and close dates and assistance listing number; each title links to its Grants.gov page in a new tab. |
| 2 | Click **Save to Pipeline** on a result. | `Saved to the pipeline as a prospect.`; the result shows **Saved** with a link. The grant is at Prospect with the title, close date as Application Deadline, Funding Source Federal, the agency as Federal Agency and Funder (a new organization), and the Funding Listing Link. |
| 3 | Search `literacy` again. | The same result shows **Saved**, not **Save to Pipeline**. |
| 4 | Search `zzqqxxnothing`. | `No open opportunities match. Try other words.` |
| 5 | As read-only, open the tab and search. | Results show; no **Save to Pipeline** buttons. |
| 6 | As the admin, turn **Turn on Grant Finder** off in BarnCRM Settings, Grants; reload the tab as staff. | The tab says the Grant Finder is off and shows no search. Turn it back on. |

**Cleanup:** delete the saved grant and the organization it made.

## T-FUN-18: Application Checklists

**Purpose:** confirm checklist items become tasks by stage.
**Prerequisites:** admin and staff users; `Lakeside Foundation`.

| Step | Action | Expected result |
|---|---|---|
| 1 | As the admin, on **Grants Home** click the **Grant Checklist Items** tile and add `Call the program officer` (Stage Prospect, Days Before Deadline 7, Assigned To staff) and `Attach the budget` (Stage Applied, blank days). | Both saved. As staff, the list is read only. |
| 2 | As staff, create `Checklist Grant` for Lakeside at Prospect with Application Deadline 30 days ahead. | Its **Checklist** card (Writing tab) shows `Call the program officer`, due 23 days ahead, assigned to staff, 0 of 1 done. |
| 3 | Tick the task. | 1 of 1 done; the requirement's Status is Done. Untick it: Not Started. |
| 4 | Move the grant to Applied. | `Attach the budget` is added, due on the deadline; the Prospect task is not added again. |
| 5 | Click **Add Checklist Tasks**. | `No checklist tasks to add.`; nothing changes. |
| 6 | As the admin, switch off **Grant: add checklist tasks** on the Automation page; create another Prospect grant. | No task is added. Click **Add Checklist Tasks** on it: the Prospect task is added. Switch the automation back on. |

**Cleanup:** delete the grants and the checklist items.

## T-FUN-19: Grant Documents

**Purpose:** confirm document requirements and their files.
**Prerequisites:** staff and read-only users; `Checklist Grant` from T-FUN-18, or any grant.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, on the grant's **Documents** card click **New Document**; save `Letter of inquiry`, Type Letter of Inquiry, due in 10 days. | The card lists it with Not Started, its due date and no file. |
| 2 | Click **Upload** on it and upload `loi.pdf`. | `loi.pdf` shows with version 1. |
| 3 | Open the file, **Upload New Version**, then reload the grant. | Still one file, version 2. |
| 4 | Set the requirement's Status to Submitted. | The card shows Submitted and today as the submitted date. |
| 5 | As read-only, open the grant. | The document and its file show; no **Upload** or **New Document**. |

**Cleanup:** delete the requirement and the file.

## T-FUN-20: Budget Versus Awarded

**Purpose:** confirm budget lines against the award and restricted spending.
**Prerequisites:** staff user; an Awarded restricted grant `Budget Grant` with Amount Requested 30,000 and Amount Granted 25,000, and a second grant `Other Grant`.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, on `Budget Grant` add lines `Staff` (requested 20,000, awarded 18,000) and `Supplies` (requested 10,000, awarded 5,000). | The **Budget** card shows both lines and totals 30,000 requested and 23,000 awarded, with a note that the awarded lines differ from the grant's Amount Granted by 2,000. |
| 2 | Add a Spent fund entry of 4,000 with Budget Line `Staff`, and a Spent entry of 1,000 with no line. | `Staff`: spent 4,000, remaining 14,000; **Not on a line** 1,000. |
| 3 | Add a Spent entry on `Other Grant` and choose `Staff` as its Budget Line. | Refused: `Pick a budget line of this entry's grant.` |
| 4 | Set a line's Amount Requested to -1. | Refused: `A budget line's amounts can't be below zero.` |

**Cleanup:** delete the entries and lines.

## T-FUN-21: Renewals

**Purpose:** confirm the renewal requirement, Start Renewal and the history.
**Prerequisites:** staff user; `Budget Grant` from T-FUN-20 with its lines, Grant End Date 200 days ahead.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, tick **Renewable** on `Budget Grant`. | A **Renewal** requirement is added, due 110 days ahead (90 before the end date). |
| 2 | Move the Grant End Date 30 days later. | The Renewal requirement's due date moves 30 days later. |
| 3 | On the **Renewals** card click **Start Renewal**. | `Renewal started.`; the new grant opens at Prospect, Amount Requested 25,000, Renewal Of `Budget Grant`, Renewable ticked, with copies of `Staff` and `Supplies` asking their awarded amounts. The old Renewal requirement is Done. |
| 3a | On the original grant, start a renewal again (the card button, or a second tab opened before step 3). | Refused: "A renewal of this grant already exists." No second grant is made. |
| 4 | Read the **Renewals** card on either grant. | Both grants, oldest first, with stage, award period and amounts; the grant you are on is marked. |
| 5 | As the admin, set **Renewal due days before an award ends** to 0 in Settings. | Refused: from 1 to 365. |

**Cleanup:** delete the renewal grant.

## T-FUN-22: The Module Is Named Grants

**Purpose:** confirm the module is called BarnCRM Grants (short name Grants) everywhere a person sees it.
**Prerequisites:** admin; Grants deployed.

| Step | Action | Expected result |
|---|---|---|
| 1 | **BarnCRM Settings**, **Modules**. | The row reads **BarnCRM Grants**. On the Home page **Modules** card the same name shows. |
| 2 | **BarnCRM Settings**: read the Fundraising group. | It lists **Fundraising**, **Receipts** and **Grants**; **Grants** shows the five reminder, Grant Finder and renewal settings. |
| 3 | In Setup, **Permission Sets**. | The three sets read **Grants Admin**, **Grants Staff** and **Grants Read Only**; Setup, **Custom Settings** lists **Grants Settings**. |
| 4 | Open the **BarnCRM Grants** app, then **Grant Finder** with the Grant Finder setting off. | The tab says to turn it on in **BarnCRM Settings, Grants**. |
| 5 | In App Builder, find the Grants Home component. | It is named **Grants Home**. |

## T-FUN-23: Grants Home First Run

**Purpose:** confirm Grants Home opens on a first-run panel before the first grant (Module Home pattern).
**Prerequisites:** admin; an org with Grants and no grant yet; a Grants Read Only user.

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, open **Grants Home**. | **Track Your First Grant** with the setup picture and **New Grant**; no figures or deadlines. |
| 2 | As the Read Only user, open it. | No first-run panel; the figures show at 0. |
| 3 | As admin, click **New Grant**. | The new Grant form opens. Save a grant and reload: the panel is gone and the figures show. |

**Cleanup:** delete the grant from step 3.

## T-FUN-24: Grants at a Glance

**Purpose:** confirm a funder's page shows its grants in the BarnCRM Console app.
**Prerequisites:** Grants Staff user; a funder organization with one Applied grant (Application Deadline in two weeks, a Funder Contact) and one grant Awarded this fiscal year (Amount Granted 25,000); an organization with no grants; a Read Only user without Grants.

| Step | Action | Expected result |
|---|---|---|
| 1 | In **BarnCRM Console**, open the funder. | **Grants at a Glance**: **Open Grants** 1, **Granted This Fiscal Year** 25,000, **Next Deadline** the Applied grant's deadline. |
| 2 | Open the Funder Contact. | The card shows **Open Grants** 1. |
| 3 | Open the organization with no grants. | No card. |
| 4 | As the user without Grants, open the funder. | No card. |

**Cleanup:** None.
