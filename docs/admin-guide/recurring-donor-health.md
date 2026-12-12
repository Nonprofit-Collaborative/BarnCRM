# Recurring Donor Health

## What It Does

Recurring donors (sustainers) are usually lost quietly: a card fails or expires and nobody
notices until the gifts have stopped. **Recurring Donor Health** brings those
signs together for every open-ended recurring gift (a Commitment of Type **Recurring**):

- **Monthly Recurring Revenue**: what your active recurring gifts bring in a month, with each
  gift's amount turned into a monthly value (a yearly gift of 120 counts as 10 a month).
- **Recurring Gifts Received, Last 12 Months**: received gifts on recurring commitments, by
  month.
- **Gifts That Need Attention**: the active recurring gifts that need attention, largest first, with
  the reasons and a **Create Follow-Up Task** button.

A gift is on the Gifts That Need Attention list when any of these is true:

| Reason | Where it comes from |
|---|---|
| Failed charges | The processor reported a failed charge and no successful one since. |
| Card expires soon | The card's expiry month is within **Days before card expiry to flag a gift** (default 60). |
| Cancelled at the processor | The processor reported the recurring gift cancelled. |
| Payment overdue | A scheduled payment is Overdue (see [Commitments](commitments.md)). |

The commitment's Status never changes by itself: when a sustainer has really stopped, you set
the commitment to Cancelled.

## Where the Processor News Comes From

BarnCRM calls no payment processor and stores no card data; a card is known only by its expiry
month. The news arrives as **Recurring Gift Event** records, written by a Zapier recipe from your
own Stripe, PayPal or giving tool account (the same approach as
[Online giving through Zapier](online-giving-zapier.md)), or entered by hand. With BarnCRM
Payments as the processor, BarnCRM writes the failed charges, card updates and cancellations as
events itself; a successful charge is recorded as its payment and its gift only, and sets Failed
Charges back to 0 and clears Cancelled at Processor without an event, so the event list shows
only what needs attention.

Each event has an **Event Type** (Charge Failed, Charge Succeeded, Card Expiring, Card Updated or
Cancelled), an **Event Date**, and a way to find the gift: a **Subscription Id** that matches the
commitment's **Processor Subscription Id**, or the donor's **Donor Email**. Use the processor's
event id as **External Id** with Zapier's upsert action, so a recipe that runs twice records the
event once.

When the event is saved, BarnCRM finds the recurring gift:

1. The commitment whose **Processor Subscription Id** equals the event's **Subscription Id**
   (case is ignored).
2. Otherwise, the one Active or Paused recurring gift whose donor's email equals **Donor
   Email**. If the donor has two or more, none is chosen.

A found event is **Matched** and updates the gift: **Failed Charges**, **Last Failed Charge**,
**Card Expires** and **Cancelled at Processor** on the commitment. A successful charge sets
Failed Charges back to 0 and clears Cancelled at Processor. An event that matched nothing is
**Unmatched**; the page counts them. Open **Recurring Gift Events**, list view **Unmatched
Events**, choose the **Commitment** on each, and it is applied then.

### A Zapier Recipe

1. Trigger: your processor's event in Zapier (for example Stripe **Failed Payment** or
   **Canceled Subscription**).
2. Action: Salesforce **Create Record** (or **Create or Update Record** on External Id),
   object **Recurring Gift Event**. Map the event type as one of the five values, the date,
   the subscription id, the customer email, the card expiry (last day of the month), the
   amount, the decline reason and the event id.
3. Run it as a Salesforce user with **Fundraising Staff Access**; that user does not need to see the
   commitments.

Store each gift's subscription id in **Processor Subscription Id** on its commitment when you
can: matching by id is exact, matching by email is a fallback.

## Settings

**BarnCRM Settings**, Fundraising section:

| Setting | Default | What it does |
|---|---|---|
| Days before card expiry to flag a gift (`Recurring_Card_Expiry_Days__c`) | 60 | How many days before a card's expiry month ends the gift joins the list. 0 to 365. |

The matching and updating can be switched off on the **Automation** page (registry row
**Recurring Gift Event: match and apply**).

## A Five-Minute Walkthrough

Do this as Maria (Fundraising Admin, who sees every commitment), with the sample data loaded.

1. Open **Recurring Donor Health** from Fundraising Home. It shows **Monthly Recurring
   Revenue**, **Active Recurring Gifts**, **Monthly Revenue at Risk** and **Recurring Gifts
   Received, Last 12 Months** by month. The sample data's active recurring gifts are counted.
   When the last 12 months hold more than about 40,000 received recurring gifts, the monthly
   chart says it is too large to total here (use the Giving reports for monthly totals) and
   the rest of the page still loads.
2. Open the **Commitments** tab and open an active recurring commitment. Type `sub_test_1` in
   **Processor Subscription Id** and save.
3. Open the **Recurring Gift Events** tab and create an event: **Event Type** **Charge
   Failed**, **Event Date** today, **Subscription Id** `sub_test_1`. Save.
4. Open the event. **Match Status** is **Matched**. Open the commitment: **Failed Charges** is 1
   and **Last Failed Charge** is today.
5. Return to **Recurring Donor Health**. **Gifts That Need Attention** lists the gift with the
   reason `1 failed charges, last on` today's date.
6. Select **Create Follow-Up Task** on that row. A message says `Follow-up task created for
   you, due today.`
7. Create a second event with **Event Type** **Charge Succeeded** and the same **Subscription
   Id**. The commitment's **Failed Charges** goes back to 0 and the gift leaves the list.
8. Create a third event with **Subscription Id** `sub_nobody`. Its **Match Status** is
   **Unmatched**, and the page shows a warning that one processor event matches no recurring
   gift.

## Who Can Use It

| Permission set | Recurring Donor Health page | Recurring Gift Events | Health fields on Commitment |
|---|---|---|---|
| Fundraising Admin | Yes | Create, edit, delete; sees all | Edit |
| Fundraising Staff Access | Yes | Create and edit their own | Read; edit Processor Subscription Id |
| Fundraising Read Only | Yes | Read their own | Read |

The page shows each person only the commitments they may see (commitments are private), so its
figures are that person's share. Fundraising Admin sees all.

## Good to Know

- At most 200 gifts are listed; the largest monthly values come first.
- Monthly values: Weekly x 52 / 12, Every two weeks x 26 / 12, Monthly x 1, Quarterly / 3,
  Twice a year / 6, Yearly / 12.
- **Create Follow-Up Task** makes a task for you, due today, on the commitment and its donor.
- Nothing here is paid or sends anything; the recipe runs in your own Zapier account.

## Common Mistakes

**A processor event is Unmatched.** The page warns that processor events match no recurring
gift. The event's **Subscription Id** equals no commitment's **Processor Subscription Id**, or
the **Donor Email** fits no donor or fits a donor with two or more active recurring gifts (none
is chosen then). Open **Recurring Gift Events**, list view **Unmatched Events**, choose the
**Commitment** on each, and the event is applied. Fill in **Processor Subscription Id** on
each commitment so matching is exact.

**The page shows fewer gifts than expected.** Commitments are private, so each person sees only
the ones they may see, and the page lists at most 200 gifts. Check as Fundraising Admin, who
sees all.

**A gift is not on the list although the card is about to expire.** The list uses **Days before card expiry to flag a gift** (default 60). Raise it in **BarnCRM Settings**, Fundraising, if you want
earlier warning.

**A commitment stays Active after the donor has really stopped.** BarnCRM never changes the
Status by itself. A **Cancelled at the processor** reason tells you to look; set the
commitment to Cancelled when the donor has stopped.

**The same event recorded twice.** A recipe that creates events without an **External Id**
adds one every time it runs. Use the processor's event id as **External Id** with Zapier's
upsert action.
