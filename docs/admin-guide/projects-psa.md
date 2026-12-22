# Projects: Rates, Approvals, Billing and Resources (PSA)

## What It Does

The PSA (professional services automation) parts of BarnCRM Projects are for organizations that staff, bill or account for project work, such
as a consultant running Salesforce implementations for clients, or a nonprofit that bills a
partner for program work. **Allow professional services tools** ships off and hides every part while it is off; with it
on, each part still has its own setting and ships off, so nothing changes until you turn a part
on. Turning Track time and budgets off also hides every part. Requests (staff-logged requests,
shared comments and the Requests queue) stay available whether PSA is on or off. Turning PSA off
hides the parts and keeps their records; a project's Actual Cost keeps following the Bill and cost time by person and role setting, so no cost is recalculated.

| Part | Setting | What you get |
|---|---|---|
| Rate cards | Bill and cost time by person and role | Bill and cost rates by person and role, kept on each time entry when it is logged |
| Timesheets and approvals | Approve timesheets before time counts | A weekly timesheet; submit, approve or reject; approved time locked; only approved time counts |
| Expenses | Track expenses | Project expenses with a receipt, through the same approvals |
| Resource management | Plan staffing by skills and capacity | Skills and capacity per person, resource requests, a Staffing page and weekly allocation |
| Billing and invoices | Create invoices | Billing types, invoice records, a printable invoice, Export Invoices, and Pay Online through Payments when it is on |
| Financials and revenue | Show financials and recognize revenue | Revenue, cost and margin against budget, and recognized revenue for each closed month |
| Change requests | Track change requests | Scope changes with hours and an amount; approved ones add to the budget |

Projects processes no payment of its own. Invoices are records for your own accounting; with
Payments turned on in BarnCRM Settings, a client can pay an invoice online through your own Stripe or
PayPal account, and the payment marks the invoice Paid.

## Settings

BarnCRM Settings, **Projects** (see [Saving Your Changes](barncrm-settings.md#saving-your-changes)):

| Setting | Default | What it does |
|---|---|---|
| Allow professional services tools | Off | Shows the PSA parts below, each still turned on by its own setting, and their tiles on Projects Home. Off: every part is hidden and its records are kept. |
| Bill and cost time by person and role | Off | Rates by person and role. Off: one Hourly Rate per project. |
| Approve timesheets before time counts | Off | Timesheets and approvals. Off: time and expenses count as soon as they are saved. |
| Track expenses | Off | The Project Expenses tab, Add Expense and expenses on the timesheet. |
| Plan staffing by skills and capacity | Off | The Staffing page, resource requests and the allocation view. |
| Create invoices | Off | Billing Type on projects, New Invoice, the invoice actions and Export Invoices. |
| Take invoice payments online | Off | Send Payment Link on a sent invoice. Needs Create invoices, and Payments turned on in BarnCRM Settings. |
| Page clients see after paying online | Your My Domain address | The https page a client returns to after paying online, such as your website's thank you page. While it is blank, your My Domain address is used. |
| Days until an invoice is due | 30 | Days from the invoice date to its due date (1 to 365). |
| Show financials and recognize revenue | Off | The financials card on the project page and the monthly recognized revenue rows. |
| Track change requests | Off | New change requests are refused while it is off. Requests saved while it was on keep counting and can still be edited (see below). |

What a setting set to Off hides is exactly what its row says: the tab, button, card or page.
The related lists on the project page (Expenses, Invoices, Revenue, Resource Requests, Change
Requests) are part of the page layout and are not hidden by any setting; remove one from the
Project Layout in Setup if you do not want your team to see it. Change requests already saved,
and approved ones already counted, keep counting toward the budget whatever the setting says.

## A Five-Minute Walkthrough

Do this as Maria, with the sample data loaded. It takes time from logged to invoiced.

1. In BarnCRM Settings, **Projects**, turn on **Allow professional services tools**, **Bill and cost time by person and role**, **Approve timesheets before time counts** and **Create invoices**, and save.
2. Open the **Project Rates** tab (BarnCRM Admin Console app) and add a rate for yourself as
   the **Person**, with a **Bill Rate** and a start date.
3. Open **Projects Home** and click **Apply Rates**. Time logged before you turned rates on
   now has its rates.
4. Open the **My Timesheet** page, fill in the week on one of the sample projects and click
   **Submit Week**.
5. Open **Approve Time** as the project's owner and approve the entry. Only approved time counts
   in Actual Hours.
6. On the project page set **Billing Type** to Time and Materials, then click **New
   Invoice** and choose the period. A **Draft** invoice is built with one line per person and
   rate.
7. Check the lines, click **Send**, then **Mark Paid** with a Paid Date. The invoice becomes
   **Paid** and its Amount Paid is the invoice total.

## Who Approves

The project manager is the project's **owner**. The owner approves or rejects time, expenses and
change requests on the project; Projects Admin holders can approve anything. Anyone else is
refused, whatever page or tool they use. To hand a project to another manager, change its owner.

| Permission set | PSA access |
|---|---|
| Projects Admin | Everything: rates, invoices (build, send, mark paid and undo it, void, print, export, payment links), Apply Rates, Recognize Revenue, cost and margin |
| Projects Staff | Timesheets, expenses, resources, resource requests and change requests; read rates (bill rates only), invoices and revenue; no cost or margin |
| Projects Read Only | Read everything except cost and margin |

Cost rates are close to salaries, so Cost Rate, Cost Amount, Labor Cost and margin are seen only
with Projects Admin. A bookkeeper who is not a BarnCRM admin needs Projects Admin.

## Rate Cards

1. Turn on **Bill and cost time by person and role**.
2. Open the **Project Rates** tab (BarnCRM Admin Console app) and add rates. Each rate is for one
   **Person** or one **Role** (the same words as the Role on Project Assignments, such as Project
   Manager or Data Migration), with a **Bill Rate**, an optional **Cost Rate** and the dates it
   applies.
3. When time is logged, its rates are worked out in this order and kept on the entry:
   - the person's rate for that date;
   - else the rate for their role on that project (their assignment), else their resource's
     Default Role;
   - else the project's **Hourly Rate** (bill rate only).
4. **Apply Rates** on Projects Home fills the rates of time logged before you turned rates on
   (entries not yet invoiced). Run it once after turning rates on.

A rate change never reprices time already logged. To reprice an entry, change it (its date or
person) before it is approved. With rate cards on, **Actual Cost** is the sum of each entry's
hours times the rate it was logged at.

**Actual Cost** is saved on the project and updated whenever the project or its counted time
changes. After you turn **Bill and cost time by person and role** on or off and save, every project's Actual Cost
follows the new setting within a few minutes (a background pass starts with the save); the
nightly Projects step repeats the pass if one did not finish.

Two cost figures on a project differ on purpose: **Actual Cost** is time at the **bill rate**
(the billed value of the time), and **Labor Cost** is time at the **cost rate** (what the time
costs you; Projects Admin only).

## Timesheets and Approvals

With **Approve timesheets before time counts** on:

- New time starts **Open**. People fill in the week on the **My Timesheet** page (Monday to Sunday)
  and **Submit Week**; they can **Recall** it until it is decided.
- The project owner opens **Approve Time** and approves or rejects each entry or a person's whole
  week. A rejection needs a reason, and the person fixes and resubmits.
- **Submitted** time can be changed only by the project owner or Projects Admin. **Approved**
  time is locked: only Projects Admin can change it. **Invoiced** time cannot change at all until
  its invoice is voided.
- Only approved time counts in Actual Hours, Billable Hours, utilization, Export Billable Time,
  invoices and revenue.

Time logged while approvals were off (and all time from before 1.20) has no Status and keeps
counting, so turning approvals on never removes hours from a project. Turning approvals off later
does not approve Open or Submitted time: approve it first.

## Expenses

With **Track expenses** on, add expenses from the project page (**Add Expense**), the timesheet,
or the **Project Expenses** tab: date, category, amount, billable, description, and the receipt
as a file on the expense, attached when the Timesheet prompts for it or from the expense's Files
list (Add Expense on the project page does not prompt). With approvals on, expenses go through the same
submit, approve and lock steps as time. Expense categories can be added in Setup (Project
Expense, Category field).

## Resource Management

With **Plan staffing by skills and capacity** on:

- **Project Resources** tab: one record per person who can be staffed, with **Skills**, **Weekly Capacity Hours** (blank uses the Standard weekly hours per person setting, so part-time people can have
  their own) and a **Default Role**. Edit the skills list in Setup, Picklist Value Sets,
  **Project Skills**.
- **Resource Requests** on a project: a role, skills, hours and dates the project needs.
- The **Staffing** tab lists open requests and the people who can be staffed (add or edit a
  person there; each person has one row). **Fill** shows people with all the requested skills
  first, then those whose Default Role is the requested role, then those with the most free
  capacity in the request's dates (their capacity for its working days less the hours already
  planned on their assignments), and creates the Project Assignment for the one you pick. People
  with only some of the skills are still listed, with the count.
- The **Weekly Allocation** view (below Staffing, 4 to 26 weeks) shows, week by week, each
  person's planned hours (assignments spread over their working days) against capacity, red when
  over, with logged hours on hover and unfilled requests as demand. Only active people with a
  Project Resource row appear; assignments of people without one are not shown.
- Utilization on Projects Home uses a person's own Weekly Capacity Hours when this is on, and
  counts only approved time as logged when approvals are on.

## Billing and Invoices

With **Create invoices** on, set each project's **Billing Type**:

| Billing Type | What New Invoice adds |
|---|---|
| Time and Materials (also blank) | Approved billable time in the period, one line per person and rate |
| Fixed Fee | Each milestone that is Done with a **Billing Amount** (set on the milestone task) |
| Retainer | One line per month at the project's **Retainer Amount** |
| Not Billed | No invoice |

Every billing type also adds approved billable expenses. Add other lines by hand while the
invoice is Draft.

1. **New Invoice** on the project page (Projects Admin) builds a **Draft** for a period. Work on
   it is marked invoiced so it is never billed twice; deleting a Draft frees it. Only a Draft
   can be deleted (use Void on the others), and a project with a Sent, Paid or Void invoice
   cannot be deleted. A period with more than about 9,000 records of work is refused with a
   message asking for a shorter period; build the invoice in parts.
2. Check the lines, then **Send**: the Invoice Date and Due Date (plus Days until an invoice is due) are filled
   in and the lines are locked.
3. **Print** saves a PDF of the invoice to its Files, to email from Salesforce or your mail.
4. When the client pays you directly, **Mark Paid** with the Paid Date; Amount Paid is set to the
   invoice total. **Undo Mark Paid** sets a Paid invoice back to Sent and clears the Paid Date and
   what Mark Paid recorded, for one marked by mistake or whose money you returned. It keeps any part
   paid online, and it is refused when the whole invoice was paid online (refund that in Stripe or
   PayPal instead). If a payment link was ever sent, it needs someone who can also open Payments,
   because BarnCRM checks that payment first.
5. **Void** cancels a Draft or Sent invoice and frees its work to be billed again; a void invoice
   stays void. A **Paid** invoice cannot be voided, from the button or by changing its Status: set it
   back to Sent first, with **Undo Mark Paid** or a refund of the online payment.
6. **Export Invoices** on Projects Home downloads sent and paid invoices with their lines as a
   CSV for your accounting system (up to 500 lines for each invoice).

Invoice numbers are automatic (INV-000001 and up) and never reused.

### Pay Online (With Payments)

With Payments turned on and set up (your own Stripe or PayPal keys), turn on **Take
invoice payments online**. On a Sent invoice, **Send Payment Link** emails the Bill To Contact a
secure checkout link for the amount still owed. When the processor reports the payment paid,
**Amount Paid** rises and, once it reaches the total, the invoice becomes **Paid** with the
payment's date. A refund made in Stripe or PayPal lowers Amount Paid and sets the invoice back to
Sent. Sending a new link replaces the old one. Without Payments the action does not show.
Projects never sees card details.

## Financials and Recognized Revenue

With **Show financials and recognize revenue** on, the project page shows a **Financials** card:
budget (Budget Amount plus approved changes), revenue to date, cost (Projects Admin), margin,
invoiced and unbilled, with a month by month table.

Revenue is earned by billing type: Time and Materials, approved billable time and expenses;
Fixed Fee, the fee (Budget Amount plus approved changes) times Percent Complete; Retainer, the
Retainer Amount for each month the project has run.

Each month, the **Project revenue** step of [BarnCRM Nightly Jobs](nightly-jobs.md) (6:42 AM,
switched off on the **Nightly Jobs** panel) stores a **Project Revenue** row for the month just closed:
what was earned through that month less what earlier rows recognized. Stored months never move:
time approved late for a closed month, or a lower percent complete, lands in the next month. Edit
a row to adjust it, or delete it and use **Recognize Revenue** on the project to redo that month.

## Change Requests

Turn on **Track change requests** to use them. While it is off, a new change request is refused;
requests saved while it was on keep counting. To hide the Change Requests related list, remove it
from the Project page layout in Setup.
Add **Change Requests** on a project: a title, description, and
the hours and amount it adds (or removes, as a negative). Submit it; the project owner or Projects
Admin approves or rejects it. Approved changes are added to **Change Hours** and **Change Amount**
on the project, and the project is measured against Budget plus changes (Remaining Budget,
health, financials). Budget Hours and Budget Amount stay the original budget. Only Projects Admin
can change an approved request. The history of each request's status, hours and amount is kept.

## Reports

The BarnCRM Projects folder gains Time Awaiting Approval, Expenses This Month, Open Resource
Requests, Unbilled Approved Time, Invoices Outstanding and Recognized Revenue by Month.

## Common Mistakes

- A project's Actual Hours dropped after approvals were turned on: new time is Open until
  approved. Approve it, or look at the Awaiting Approval list view.
- Actual Cost shows 0 after turning on rate cards: run **Apply Rates** on Projects Home.
- New Invoice adds no time: the time is not approved, not billable, outside the period, already
  invoiced, or the project is Not Billed.
- Someone cannot approve: only the project's owner or Projects Admin can. Change the owner.
- Send Payment Link is missing: Payments is turned off or not set up, Take invoice payments online
  is off, or the invoice is not Sent.

## Removing the Module

Turning a PSA part off hides it and keeps its records. Uninstalling Projects deletes
rates, expenses, resources, requests, invoices, invoice lines, revenue rows and change requests
with everything else; the Modules page counts them first. Payments records stay in Payments.
