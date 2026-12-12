# Grantmaking (Scholarships and Awards)

## What It Does

BarnCRM Grantmaking (Scholarships and Awards) is an optional Nonprofit Edition module for
organizations that give money: scholarships, fellowships, mini-awards and other awards.

- **Programs and cycles**: a program (a scholarship fund, a mini-award program) runs in
  cycles, each with open and close dates, eligibility in words and as rules, a budget and a planned
  number of awards.
- **Applications**: each from a BarnCRM person or organization, with the answers and files
  from a BarnCRM Form Builder application form, or entered by staff.
- **Reviews**: scoring rubrics, a reviewer panel, Assign Reviewers that spreads the
  work evenly, conflict-of-interest recusal, optional blind review, total and average scores and
  a ranked review board.
- **Awards**: the decision, an award letter as a PDF, acceptance and terms.
- **Disbursements**: a payment schedule, the payee, Paid with its date and
  reference, conditions that hold a payment back until met, and a CSV export for your accounting
  system. **BarnCRM moves no money**: it records payments you make elsewhere.
- **Recipient reports**: progress and final reports with due dates, reminders and renewal
  of multi-year awards.
- **Applicant portal**: with Portal Builder, applicants apply, follow their applications,
  accept awards and send reports (see [Portal Builder](portal-builder.md)).
- **Reports and dashboard**: standard Salesforce reports and one dashboard.

Organizations on Nonprofit Cloud Grantmaking or Outbound Funds keep those tools; BarnCRM never
changes them. An organization moving from Outbound Funds can copy its records in with the
Migration Assistant (see [Moving From Outbound Funds](#moving-from-outbound-funds)).

## Install and Turn On

1. Deploy or install the `BarnCRM Nonprofit` package after Core. Grantmaking is part of it.
2. In BarnCRM Settings, **Modules**, turn on **BarnCRM Grantmaking**. It ships off.
3. The Scholarships Home, Award Programs, Award Applications and Awards tabs are added to
   **BarnCRM Grants**, after the grant pages and before Reports and Dashboards, and to
   the end of the BarnCRM Console app (in a package install the admin adds them in App
   Manager; the Module Manager lists the tab names). The Grantmaking permission sets show
   BarnCRM Console; BarnCRM Grants is shown by the Grants permission sets.

For applications with files, also install BarnCRM Form Builder and set up its public site (see
[Form Builder](forms.md)). For the applicant portal, install Portal Builder.

## A Five-Minute Walkthrough

Do this as Maria, who holds Manage Scholarships, with the module on and the sample data loaded.

1. Open the **BarnCRM Grants** app and **Scholarships Home**. The figures **Active Award
   Programs**, **My Reviews to Do**, **Applications in Review** and **Awards This Year** are
   shown.
2. Open **Award Programs** and then **Neighborhood Small Awards**. Open its cycle, which is in
   review. The **Review Board** ranks the applications by Average Score.
3. On a row with no award yet, press **Award**, enter an amount and confirm. An Offered award is
   created and the application is marked Awarded.
4. Open the award and press **Make Letter**. A PDF is filed on the award, under Files.
5. Record the answer with **Accepted**. Then press **Build Schedule**, choose a number of
   payments and the months between them. Equal payments are listed.
6. On the first payment press **Mark Paid** and enter the date, method and reference. A payment
   marked this way is recorded only: BarnCRM moves no money.
7. On **Scholarships Home** press **Export Disbursements**, choose a date range that includes the
   payment and download the CSV. The payment's Exported Date is stamped.

## Access

| Permission set | Who gets it | What it allows |
|---|---|---|
| Grantmaking Admin | BarnCRM Admin holders | Everything, delete, and Manage Scholarships |
| Grantmaking Staff | Team Member and Fundraising Staff roles | Create and edit everything, no delete |
| Grantmaking Read Only | Read Only role | Read everything |

BarnCRM gives these sets from the roles on the Access page (see [Access](access.md) for when); it
never takes them away. **Manage Scholarships** (in Grantmaking Admin) is needed
to assign reviewers, decide awards, waive conditions and mark disbursements Paid. A reviewer who is
not on staff (a volunteer committee member with a Salesforce login) needs Grantmaking Staff
assigned by hand.

Award Programs are shared Public Read/Write so every reviewer can save a review; cycles,
applications, reviews, awards, disbursements and requirements follow their program. To limit a
program to a team, set the Award Program default to Private in Sharing Settings and share it.

## Settings

BarnCRM Settings, **Grantmaking (Scholarships and Awards)** (see [Saving Your
Changes](barncrm-settings.md#saving-your-changes)). Each setting's description there explains it.

| Setting | Default | What it does |
|---|---|---|
| Notify program owners before deadlines | On | Sends the owner of the award's program a bell notification before a report or condition is due, once per date. |
| Days before a deadline to remind | 14 | How far ahead. |
| Also email award recipients | Off | Also emails the award's Recipient their own report link. Uses your org's daily email limit. |

The reminders are the **Scholarships reminders** step of [BarnCRM Nightly Jobs](nightly-jobs.md)
(6:50 AM). The same step opens a Planned cycle on its Open Date and moves an Open cycle to
Reviewing after its Close Date.

## Programs and Cycles

Until the org has an award program, **Scholarships Home** opens with **Set Up Your First Award
Program** for anyone who may create one. Its **New Award Program**
button opens the new program form, step 1 below. It goes away once the first program is saved.
From then on, **New Award Program** is in the page header for anyone who may create programs,
above four figures that each open their list: **Active Award Programs**, **My Reviews to Do**,
**Applications in Review** and **Awards This Year** (declined and cancelled awards left out).

1. On **Award Programs**, press **New**: a name, a Type (Scholarship, Award, Fellowship, Other),
   a public description and, if you like, an award letter template (see Award Letters).
2. On the program, add an **Award Cycle**: name (for example "2027 Spring"), Open Date, Close
   Date, Budget, Planned Awards, and Eligibility in words.
3. Optional fields:
   - **Application Form**: the record ID of a published BarnCRM Form Builder form. The cycle page then
     shows the public application link to put on your website.
   - **Report Form**: the record ID of the form recipients use for progress and final reports.
   - **Eligibility Rules**, **Rubric**, **Reviewer Panel**, **Reviewers per Application** and
     **Blind Review**, below.

### Eligibility Rules

A JSON list, each rule naming a form answer by its field key:

```json
[
  { "answer": "gpa", "op": "atLeast", "value": 3.0 },
  { "answer": "county", "op": "equals", "value": "Marion" },
  { "answer": "enrolled", "op": "isTrue" }
]
```

Ops: `equals`, `notEquals`, `atLeast`, `atMost`, `isTrue`, `contains`. When an application
arrives, all rules met makes it Eligible; any not met makes it Ineligible and lists the unmet rules
in Eligibility Notes. With no rules it is Submitted. Staff can change the status by hand. Rules
that cannot be read are ignored and written to the Error Log.

### Rubric

A JSON list of criteria. Each has a key, a label, the highest score and a weight:

```json
[
  { "key": "need", "label": "Financial need", "max": 10, "weight": 2 },
  { "key": "essay", "label": "Essay", "max": 10, "weight": 1 }
]
```

A review's Score is each criterion's score times its weight, added together. With no rubric,
reviewers give one overall score from 0 to 10.

### Reviewer Panel

Create a public group (Setup, Public Groups) with the reviewers as members and put its API name in
**Reviewer Panel**. On the cycle page, **Assign Reviewers** gives each Submitted, Eligible or In
Review application reviews up to **Reviewers per Application** (default 2): each next review goes
to the panel member with the fewest open reviews in the cycle, never to someone who already has a
review of that application, including one they recused from. Press it again after a recusal to
fill the gap. Reviewers get a bell notification.

### Blind Review

With **Blind Review** checked, the review screen and the review board hide the applicant's name and
organization from reviewers. This is a display rule, not a security control: a reviewer who opens
the application record or the person can still see who it is. If your program needs more, give
reviewers a custom permission set without access to the applicant fields.

## Applications

With an Application Form set, each submission from the form's public link (or from the applicant
portal) creates an Award Application with the matched person and organization, the answers in Form
Answers, and the uploaded files linked to the application. A second submission for the same person
and cycle updates their application while it is Draft, Submitted, Eligible or Ineligible, rather
than creating a second one, when it comes from the application's own signed link (the form link a
portal draft and its reminders carry) or from staff.

The cycle's public link is not signed: anyone can fill it in with any email address. So a public
submission that matches a person who already has an application in the cycle never changes that
application. The submission goes to Needs Review with a message saying so; check who sent it, then
copy what belongs on the application by hand. A public submission from a person with no
application in the cycle still creates one.

Staff can also add an application on the cycle's Applications related list.

## Reviews and Decisions

- A reviewer opens an application from the Scholarships Home tab (**My Reviews**). The
  review panel shows the rubric; **Save** keeps a draft, **Submit Review** counts it, **Recuse**
  steps aside with a reason. Only the reviewer, or a holder of Manage Scholarships, can change a
  review.
- The cycle page shows the **Review Board**: applications ranked by Average Score, with reviews
  submitted, the amount requested and the budget remaining. A holder of Manage Scholarships
  presses **Award** (with an amount) or **Decline** on each row. Award creates an Offered award
  and marks the application Awarded. Only a Submitted, Eligible or In Review application with no
  award is decided, so two managers pressing Award on the same row, or an old browser tab, cannot
  award it twice: the second press is refused.

## Award Letters

On the award, **Make Letter** creates a PDF from the program's Award Letter Template and files it
on the award (Files). Merge tags: `{Recipient}`, `{Program}`, `{Cycle}`, `{Amount}`,
`{Conditions}`, `{Organization}` (your organization's name from BarnCRM Settings) and `{Date}`.
With no template, the shipped letter is used. Send the PDF yourself; BarnCRM does not email it.

Record the answer with **Accepted** or **Declined** on the award, or let the recipient press
**Accept Award** in the applicant portal.

## Disbursements and Conditions

- **Build Schedule** on the award splits the amount not yet scheduled into equal payments, a chosen
  number of months apart. Edit any payment's Payee (for example the school), date or amount. A
  schedule that would leave payments of less than one cent is refused; choose fewer payments.
  An Offered or Accepted award can be scheduled, so a schedule can be ready before the recipient
  answers. A Declined or Cancelled award cannot: **Build Schedule** is unavailable on its panel,
  and any other attempt is refused with "This award is Declined or Cancelled, so nothing can be
  scheduled or paid on it."
- Add a **Condition** requirement (Award Requirements related list) for anything that must happen
  first, such as proof of enrollment. Name a disbursement in **Blocks Disbursement** to hold back
  that one payment, or leave it blank to hold back every payment of the award.
- **Mark Paid** records the date, method and reference after you pay in your accounting system. It
  is refused while a holding condition is Open or Submitted, for anyone without Manage
  Scholarships, and on a Declined or Cancelled award (with the message above, from the panel, the
  payment record or an import). **Met** and **Waive** on a condition release it. A payment
  scheduled before the award was declined or cancelled stays on record; cancel it by setting its
  Status to Cancelled.
- **Export Disbursements** on the Scholarships Home tab downloads a CSV of the payments
  scheduled or paid in a date range (number, award, recipient, payee, amount, dates, method,
  reference, program, cycle) and stamps their Exported Date. Import it into your accounting
  system. One file holds up to 2,000 payments; a range with more is refused (nothing is stamped),
  so export it in shorter ranges.

## Recipient Reports and Renewals

Add **Progress Report** and **Final Report** requirements with due dates. With a Report Form on the
cycle, each requirement carries the recipient's own signed report link; a submission from that
link fills Report or Evidence, links the files and marks the requirement Submitted. Staff then mark
it **Met**. Signed links expire after **Days a personal form link works** in the Form Builder settings
(default 30), so the nightly run renews the link kept on each open requirement and Draft
application once it is a week old, and each report reminder carries a fresh one (see the Form Builder
guide, Personal Links Expire).

On a Renewable award, **Start Renewal** creates a Draft application in the program's next Planned
or Open cycle, linked to the award by Renewal Of.

## Reports

The **BarnCRM Grantmaking** folder holds Applications by Cycle and Status, Applications Ranked by
Score, Awards by Program, Disbursements Due Next 30 Days and Recipient Reports Due, and the
**Scholarships and Awards** dashboard. Copy them to change them.

The dashboard runs as one specified user, the admin who installed or deployed the package, so
everyone who opens it sees what that user can see. Share the folder only with people who are
allowed to see all applications and awards. To change the running user, open the dashboard,
choose **Edit**, open the dashboard's properties, and in **View dashboard as** choose another
person. BarnCRM has no dashboard that reads as each viewer.

## Moving From Outbound Funds

When the Outbound Funds Module (the free Salesforce.org package for awards you give) is installed
in the same org, the [Migration Assistant](migration-assistant.md) copies its records into this
module, with a preview, a check that the numbers match and undo for each step. Open the
**Migration Assistant** tab, find **Outbound Funds Programs and Awards** and click **Start**. You
need Manage BarnCRM Settings and Manage Scholarships, and you
should see every Outbound Funds record.

| Step | What it does |
|---|---|
| Programs | Copies each funding program as an award program of type **Award**, with its description; a Completed or Closed program is inactive. |
| Cycles | Outbound Funds has no cycles, so each copied program gets one cycle named after the funding program, with its start and end dates as open and close dates, its total amount as the budget, and its status (In progress becomes Open, Completed becomes Closed). |
| Applications | Copies each funding request as an application in that cycle: its name as the title, applying contact and organization, requested amount, application date, what it is for as the summary, and status (In progress becomes Draft, Under Review becomes In Review, Rejected becomes Declined). |
| Awards | Copies each funding request with an awarded amount as an award on its application: recipient, amount, award date as the decision date, and status (Awarded becomes Active, Closed becomes Completed, Withdrawn becomes Cancelled). |
| Disbursements | Copies each disbursement of an awarded request onto its award: amount, scheduled and paid dates, status (Pending and Approved become Scheduled) and method (EFT, ACH and wire become Bank Transfer; any other becomes Other). A Paid disbursement is only saved by someone with Manage Scholarships, so run this step as that person. |
| Requirements | Copies each requirement of an awarded request onto its award, linked to its disbursement: its name as the instructions, due date, type (a report becomes Progress Report or Final Report, anything else Condition) and status (Complete and Accepted become Met). |

Before you load requirements, switch **Notify program owners before deadlines** off (BarnCRM Settings,
**Grantmaking (Scholarships and Awards)**) if you do not want reminders for old requirements, and switch it back
on afterwards. The retire checklist reminds you
to point applicants at BarnCRM, deactivate your own flows on Outbound Funds objects, and rebuild
your reports. Review scores, the review board and award letters start fresh in BarnCRM: Outbound
Funds' reviews, notes and files are not copied.

The Outbound Funds names the kit reads come from its public repository, not from a current
package version: if your version differs, the step stops before reading anything and names the
field it could not find.

## Common Mistakes

**`You need the Manage Scholarships permission (in Grantmaking Admin) to do this.`** Assigning reviewers, deciding awards, waiving conditions and marking payments Paid need Manage Scholarships. Give the person Grantmaking Admin, or have a holder do it.

**`This application is already decided, or is not ready to decide. Refresh the page to see where it stands.`** Another manager pressed **Award** or **Decline** first, or the application is still a Draft. Refresh the Review Board and check its status.

**`A condition of this award is still open. Mark it Met or Waived before marking this disbursement Paid.`** A holding condition on the award is Open or Submitted. Mark it **Met** (or **Waive** it, with Manage Scholarships), then mark the payment Paid. A condition with a name in **Blocks Disbursement** holds only that payment.

**`This award is Declined or Cancelled, so nothing can be scheduled or paid on it.`** **Build Schedule** and **Mark Paid** are refused on a Declined or Cancelled award. Check the award's status before scheduling.

**Applications arrive as Submitted when you expected Eligible or Ineligible.** The cycle has no **Eligibility Rules**, or the rules could not be read and were ignored (the Error Log says so). Fix the list and check each rule names an answer by its field key.

## Scholarships at a Glance

In the **BarnCRM Console** app, a person or organization opens on Core's page. Grantmaking adds
a **Scholarships at a Glance** card to that page's glance area for an
award's recipient or **Recipient Organization**: **Awards Held** (Accepted or Active), **Amount
Awarded** and **Amount Paid**, over the awards that are not declined or cancelled. It reads the
awards themselves, so an awards report shows the same. A record with no awards gets no card, and
nor does anyone who cannot read awards. There is nothing to set up.

## Sample Data

**BarnCRM Settings**, **Load Sample Data** (see [Sample Data](sample-data.md)) adds a small
example of Grantmaking (Scholarships and Awards) after Core's people and organizations are loaded:
the Harvest Community Scholarship (a decided cycle, Last Spring, and an open one, This Fall) and
Neighborhood Small Awards (a cycle in review). Fourteen applications sit at every stage (Draft,
Submitted, Eligible, Ineligible, In Review, Awarded, Declined, Withdrawn) with scored, unscored
and recused reviews; three awards (Active, Completed, Accepted) carry five disbursements (two
paid) and four requirements, one an open condition that holds the next payment back. Reviews are
all assigned to the person who loads the set. **Remove Sample Data** deletes only the sample
programs and everything under them; your own programs stay.

## Removing the Module

Turn it off in BarnCRM Settings, **Modules**; the records stay. Uninstalling BarnCRM Nonprofit
deletes the seven objects and their records, with those of its other areas; the Module
Manager's uninstall report counts them all first.
