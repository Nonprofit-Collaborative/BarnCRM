# Memberships

## What It Does

Memberships keeps your members: people, households and organizations who belong to your
organization for a term, at a level. Each **membership** is one term (a year, say)
at one **level**, with a start and end date and a status. When a member renews, BarnCRM adds the
next term and marks the old one Renewed, so you keep each year's history and payment.

- **Levels** are what you sell: a type and tier (Individual, Family Gold, Corporate Partner), the
  dues, how many months a term lasts, and how many grace days a member keeps after it ends.
- **Renewals** come from staff, from Fundraising gifts to the level's fund when Fundraising is installed,
  from a recurring gift that keeps a membership going, or from dues paid online through BarnCRM
  Payments.
- **Lapse handling** runs each morning: an ended membership goes to Grace, then Lapsed.
- **Reminders** can email members before their membership ends (off until you turn them on).
- **A member directory** on your website lists members who opt in, through Portal Builder.

Memberships does not use Opportunities and does not need Fundraising or Payments; it uses them when
they are installed.

## How to Turn It On

### Before You Install

- Memberships is offered in **both editions** (see [Module Manager](module-manager.md)).
- It needs BarnCRM Core only. Fundraising (renewals from gifts) and Payments (dues paid online) are
  optional.

### Installing

Install it from **BarnCRM Settings**, **Modules** (see [Module Manager](module-manager.md)). When the install
finishes, BarnCRM gives you, the person who installed it, the **Memberships Admin** permission
set. Like every module it is installed **off**: turn it on in BarnCRM Settings, Modules when you are ready.
Its pages are in **BarnCRM Members and Partners**, a Core app shared with Governance Hub and
shown to everyone with a Memberships permission set: Governance Hub's pages when it is turned on
(the app then opens on Governance Hub Home), then Memberships Home, Memberships and Membership
Levels, Reports and Dashboards. **Membership Levels** is also in **BarnCRM Admin Console**.

### Memberships Home

**Memberships Home** is the app's first tab and follows the Module Home layout (see [Module
Homes](barncrm-app.md#module-homes)). It shows:

- **Active Members** (Current or Grace), **Expiring in 30 Days** (Current memberships whose End
  Date is today or in the next 30 days), **In Grace Period** and **Renewals, Last 30 Days**
  (memberships that follow an earlier one, added in the last 30 days) as figures; each opens the
  Memberships list.
- **Expiring Soon**: up to ten of those expiring memberships, soonest first, with member, level,
  End Date and status.
- **Recent Renewals**: up to ten of the newest renewals, with member, level, Start Date and status.
- **New Membership** at the top right, for anyone who may create memberships.

Before the first membership it shows a setup panel instead: **Set Up a Membership Level** with
**New Membership Level** when there is no level yet (for anyone who may create one), then **Add
Your First Member** with **New Membership**. Each person sees counts and rows for the memberships
they may read. It stores nothing and has no settings.

### Who Gets What

BarnCRM gives the Memberships permission sets from the roles on the **Access** page (see
[Access](access.md)), every night and whenever a role is given. It never takes one away.

| Role | Permission set | What they can do |
|---|---|---|
| BarnCRM Admin | Memberships Admin | Set up levels, see and change every membership |
| Team Member, Fundraising Staff | Memberships Staff | Add, renew and update memberships; read levels |
| Read Only | Memberships Read Only | Read memberships and levels |

## A Five-Minute Walkthrough

Do this as Maria, with the module turned on and the sample data loaded.

1. Open the **BarnCRM Members and Partners** app and **Memberships Home**. The figures **Active
   Members**, **Expiring in 30 Days**, **In Grace Period** and **Renewals, Last 30 Days** are
   shown, with **Expiring Soon** and **Recent Renewals** below.
2. Open the **Membership Levels** tab. The five sample levels are Individual, Family,
   Supporter, Business and Lifetime. Click **New**, enter a **Level Name**, **Dues**, and leave
   **Term Months** at 12 and **Grace Days** at 30, then save.
3. Back on **Memberships Home**, open a membership in **Expiring Soon**. Its status is Current.
4. In the membership panel click **Renew** and choose the level, then confirm. A next term is
   added with **Origin** Renewal, starting the day after the old one ends, and the old one is
   marked **Renewed**.
5. Return to **Memberships Home**. The new term is listed in **Recent Renewals** and
   **Renewals, Last 30 Days** has gone up by one.
6. Click **New Membership**, choose a person and a level, and save. The **End Date** and
   **Dues** are filled in from the level. Open that person's page: the **Membership at a
   Glance** card shows the Level, Status and End Date.

## Setting Up Levels

1. Open the **Membership Levels** tab and click **New**.
2. Fill in:
   - **Level Name**: what members see, such as Family Gold.
   - **Type** and **Tier**: optional, to group levels (Type Household, Tier 2, say). Tier 1 is
     the entry tier.
   - **Dues**: what one term costs.
   - **Benefits**: optional, what a member at this level receives (a newsletter, free admission,
     a discount), one per line. Staff read it on the level.
   - **Term Months**: how long a term lasts (default 12). Enter **0** for a membership that does
     not expire, such as a lifetime membership.
   - **Grace Days**: how long a member stays in **Grace** after the end before **Lapsed**
     (default 30).
   - **Fund ID**: only for renewals from gifts (see below). Leave blank otherwise.
   - **Active**: clear it to stop offering the level. Existing memberships keep it.
3. Save.

## Memberships and Their Status

| Status | Meaning |
|---|---|
| Pending | Made but not paid yet (waiting for an online payment) |
| Current | In its term |
| Grace | Ended, but still within the level's grace days |
| Lapsed | Ended and past the grace days |
| Renewed | Followed by a newer term |
| Cancelled | Ended early, or its online payment was refunded |

When a membership is saved, BarnCRM fills what is blank: the **Dues** from the level, a **Start
Date** of today for a Current membership, the **End Date** from the level's Term Months (less a
day), and **Member Since** from the term it renews. A membership names a contact, a household or
organization, or both (an organization member with its named contact).

Every Memberships "today" is the date in your organization's default time zone (**Setup**,
**Company Information**), whoever is working: the start date filled on save, a rejoin after a
lapse, when a term ends and moves to Grace or Lapsed, and reminders. A staff member whose own time zone has already moved to the next day
gets the same dates as everyone else.

**Origin** says whether a term is **New**, a **Renewal** (renewed while Current or in Grace, so
the new term starts the day after the old one ends) or a **Rejoin** (renewed after it lapsed, so
it starts on the renewal day). **Source** says how it was made: Staff, Gift, Recurring Gift,
Online Payment or Import.

## Renewing

### By Hand

On a membership, click **Renew** in the membership panel and choose the level (the same one by
default). BarnCRM adds the next term and marks this one Renewed.

### From Fundraising Gifts (When Fundraising Is Installed)

1. On each level that gifts should pay for, enter the **Fund ID**: open the fund in Fundraising,
   copy the record ID from the address bar (the 18 characters after `/Fund__c/`) and paste it.
2. Leave **Renew memberships from gifts** on in **BarnCRM Settings**, **Memberships** (it ships
   on).

Each morning, BarnCRM looks at received gifts from the last 45 days allocated to a level's fund.
A gift from a donor (a contact, or a household or organization) that meets a level's dues pays a
term at the **highest** level on that fund whose dues it meets: a renewal of the donor's latest
membership, or a new membership starting on the gift date. A gift is used once. A gift that meets
no level's dues is left for you to handle by hand.

A gift that is part of a **recurring gift** counts the recurring gift's yearly amount, so a
monthly sustainer at 10 a month meets dues of 120. The membership remembers the recurring gift,
and while that recurring gift stays Active, the membership renews itself when its term ends
instead of lapsing. The recurring gift's later payments do not renew it again: only a gift of
its own does that while the term is Current or in Grace.

### Online, Through Payments

With Payments turned on and connected (see [Payments](payments.md)), a member can pay dues
online on Stripe's or PayPal's own page:

- **Staff:** on a membership, click **Email Payment Link**. BarnCRM asks the processor for a
  checkout page for the level's dues and emails its link to the membership's contact with the
  template **BarnCRM: membership payment link** (`BarnCRM_Membership_Payment_Link`, in the
  BarnCRM Memberships email folder; edit it to suit your voice, and keep the Payment Link merge
  field). The link also shows on the membership as **Payment Link**.
- **Members:** on the member portal (see below), **Pay Dues** on My Membership sends the same
  email.

The link works for a short time (Stripe about a day), so the email tells the member to ask for a
new one after that. After paying, the member returns to your Salesforce Site's home page (or
your org's own address when you have no Site).

When the processor reports the payment as paid (up to 15 minutes later), BarnCRM dates the
membership on the payment: a **Pending** membership becomes Current from the payment date, and
any other membership is renewed, the new term carrying the payment. A refunded payment cancels
the term it paid; when that term was a renewal, the membership it renewed goes back to the status
its own dates give (Current, Grace or Lapsed), so the member is left as they were before paying. A failed or abandoned checkout changes nothing.

To sign up a new member who pays online: add a membership with Status **Pending**, then click
**Email Payment Link**.

## Lapse Handling and Reminders

The **Memberships** step of [BarnCRM Nightly Jobs](nightly-jobs.md) (6:55 AM) does, in order: renewals from gifts, renewals from active
recurring gifts, then lapse handling (Current to Grace to Lapsed by the level's grace days), then
reminders. A membership with no end date never lapses. Each part handles up to 2,000 memberships
a morning; any more are handled the next morning. A membership that cannot be saved during lapse
handling or a recurring-gift renewal (for example, one whose member was deleted) is logged in the
Error Log with its record, and the rest are still handled. A reminder is only kept as sent once the email
goes out: if the org's daily email limit refuses the send, the reminders are tried again the next
morning.

Reminders are **off** when you install, because they email your members. To turn them on, go to
**BarnCRM Settings**, **Memberships** (see [Saving Your
Changes](barncrm-settings.md#saving-your-changes)). Each setting's description there explains it:

| Setting | Default |
|---|---|
| Send renewal reminders | Off |
| Days before a membership ends to remind | 30 |
| Renewal reminder template name | BarnCRM_Membership_Renewal (shipped for you to edit) |
| Renew memberships from gifts | On |

A reminder goes to the membership's contact when they have an email address and have not opted
out of email. A membership with no contact (a household with no named contact) gets no reminder;
name a contact on it to include it.

## The Member Directory (Portal Builder)

With Portal Builder installed (see [Portal Builder](portal-builder.md)), paste the **member**
template (`portal-client/templates/member.json`) into a portal's Template field. Members sign in
with their email address and see:

- **My Membership**: their memberships, level, status and dates, with **Pay Dues** when Payments is
  connected.
- **My Directory Listing**: whether they are listed, the location and the short bio they choose to
  show.
- **Member Directory**: every current member who chose to be listed, with only their name, level,
  location and bio, and a search box.

Nobody is listed unless they opt in. No email address, phone number or address of another member
is shown.

## Memberships Essentials

If your org runs the community's **Memberships Essentials** app, both can be installed together:
BarnCRM's objects have different names (Membership Term, Membership Level),
and BarnCRM adds no field to Contact or Account. To move to BarnCRM Memberships, use the
**Memberships Essentials** kit in the [Migration Assistant](migration-assistant.md): it copies your
Essentials membership products that have a tier as levels, then your Essentials memberships as
membership terms (their account, primary contact, dates and level), each with Source Import. A
membership that has not ended is Current, one that has ended is Lapsed. Dues are not copied
(Essentials keeps prices in price books): enter them on each level. Essentials itself is never
changed; retire it with the kit's checklist when you are ready.

## Membership at a Glance

In the **BarnCRM Console** app, a person, household or organization opens on Core's page.
Memberships adds a **Membership at a Glance** card to that page's glance area: the **Level**, **Status** and **End Date** of the current membership (or the latest one when
none is current). It reads the membership records themselves, so a report on memberships shows
the same. A record with no membership gets no card, and nor does anyone who cannot read
memberships. There is nothing to set up.

## Sample Data

**BarnCRM Settings**, **Load Sample Data** (see [Sample Data](sample-data.md)) adds a small
example of Memberships after Core's people are loaded: five levels (Individual, Family,
Supporter, Business and Lifetime), and fourteen memberships for the sample
people, households and organizations. They show a renewal that points back to the term it
renewed, memberships due for renewal in 10 to 25 days, one in grace, two lapsed, one pending,
one cancelled, a lifetime membership with no end date, and three members listed in the
directory. The sample is not linked to Fundraising gifts. **Remove Sample Data** deletes only the
levels and memberships the loader created (they carry a Sample Data checkbox); your own levels
and memberships stay.

## Common Mistakes

**`Only a current, grace or lapsed membership can be renewed.`** or **`This membership has been renewed or cancelled, so there is nothing to renew here.`** The term you opened is already Renewed or Cancelled. Open the newest term for that member and renew that one.

**`Choose a membership level.`** Renew needs a level. Pick one in the panel before you confirm.

**`This membership's level has no dues, so there is nothing to pay.`** The level has no **Dues**, so no payment link can be made. Enter the dues on the level, then click **Email Payment Link** again.

**`The member has no email address. Add one to the contact first.`** A payment link goes to the membership's contact. Add an email address to the contact and send again.

**`Payments is not ready: turn it on in BarnCRM Settings and enter the processor keys on Payments Setup.`** Online dues need Payments turned on and connected. Finish Payments Setup first.

**`Renewal reminders are on but the reminder email template was not found or is not active.`** Check **Renewal reminder template name** in BarnCRM Settings, **Memberships**: choose an active template from its list, or make the chosen one active again.

## Erasing a Person

When you erase a person (see [Erase a Person](erase-a-person.md)), their memberships stay (as gifts
do) but their directory listing and the membership notes are cleared and the listing is turned
off.

## Troubleshooting

| Problem | What to check |
|---|---|
| A gift did not renew a membership | The level's Fund ID, the gift is Received and allocated to that fund, the gift meets the level's dues, Renew memberships from gifts is on, the gift is from the last 45 days |
| Email Payment Link says Payments is not ready | Payments is turned on in BarnCRM Settings and its keys are entered on Payments Setup |
| A paid membership is still Pending | Payments processing is scheduled (Org Checkup); payments are applied every 15 minutes |
| No reminder was sent | Reminders are on, the membership has a contact with an email address who has not opted out, and the reminder template exists and is active |
