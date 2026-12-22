# Entering Gifts

A gift is one thing that arrived: money, stock or goods, from one donor, on one date. This page covers entering a gift, reading the gift page, and recording who else deserves credit for it. To change a gift after it is entered, see [Refunds and write-offs](refunds.md); a gift is never edited away.

Before you start: open the **BarnCRM Fundraising** app. You need the **Fundraising Staff** role (it carries the **Fundraising Staff Access** permission set). If the **Quick Gift Entry** tab is missing, ask your admin ([Access](../admin-guide/access.md)).

## To Enter a Gift with Quick Gift Entry

Quick Gift Entry is the second tab of the BarnCRM Fundraising app, after Fundraising Home. On a computer it is also in the utility bar at the bottom of the screen, so you can open it over whatever page you are on.

1. Open the **Quick Gift Entry** tab, or click **Quick Gift Entry** in the utility bar.
2. Under **Who Gave This Gift**, choose **Person** or **Organization**.
3. Search for the donor in **Donor** (or **Organization**). Each name in the list shows the person's email and city (an organization's city), so you can tell two people with the same name apart. If the person is not there, click **Not in the list? Add a new person**: a window asks for their name, email and address, and on **Save** the new person becomes the donor, with everything you already typed kept. If the window says someone with that name is already in BarnCRM, choose that person instead.
4. Type the **Amount**.
5. Check the **Gift Date**. It starts at today.
6. Choose the **Payment Method** (for example **Check**, **Card** or **Cash**).
7. Type the **Check or Reference Number** if there is one.
8. Check **Appeal** and **Fund**. They start at your organization's defaults; change them if the donor said otherwise. To split the gift across two or more funds (for example half to the building fund), open **Split Across Funds** and add a row per fund; **Fund** is then turned off, and **Save** needs the rows to add up to the amount.
9. Click **Save**, or **Save and New** to start the next gift straight away.

You should see: a green notice with a check icon saying "Gift G-000123 saved" and an **Open This Gift** link. **Save and New** keeps the date, the appeal, the fund and the payment method, and clears the rest.

If the donor still owes a pledge or recurring payment, a **Pays a Scheduled Payment** list appears. See [To pay a scheduled payment](#to-pay-a-scheduled-payment) below.

When you choose the donor, an **About This Donor** panel opens under the donor box. It shows their household, total giving, last gift, their three most recent gifts, and any open pledges or recurring gifts with the balance left and the next payment due. Click a gift or pledge to open it in a new browser tab. The panel is only for looking; if it says it could not load, carry on and save the gift as usual.

## To Pay a Scheduled Payment

When you choose a donor who has an active or paused pledge or recurring gift, Quick Gift Entry shows **Pays a Scheduled Payment**.

1. Enter the donor, **Amount** and **Gift Date** as usual.
2. Read the note under **Pays a Scheduled Payment**:
   - "Chosen because it is due near the gift date and expects this amount" means one payment matched and is already picked.
   - "2 payments could be this gift, so none was chosen" means you pick.
3. Choose the right payment, or **None: a new gift on its own** if this gift is not for a pledge.
4. Click **Save**.

You should see: the payment on the commitment turn **Paid** (or **Partially paid**), and the commitment's **Paid To Date** go up. More in [Pledges and recurring gifts](commitments.md).

## To Enter a Gift of Goods (In-Kind)

1. In Quick Gift Entry, choose the donor and the **Gift Date**.
2. Set **Payment Method** to **In-kind**. The **Amount** box goes away: a gift of goods has no amount.
3. In **What Was Given**, describe the goods so a stranger would recognize them a year from now. This text is printed on the donor's receipt word for word.
4. Type a **Fair Market Value** if you have one. It is for your reporting only, never printed on the receipt and never added to giving totals. Leave it empty if you do not know.
5. Click **Save**.

You should see: the gift page shows an **In-kind Gift** section with **In-kind Description** and **Fair Market Value**. A gift that was part money and part goods is two gifts.

## To Record a Gift of Stock, a Planned Gift or a Donor-Advised Fund Gift

1. Enter the gift as usual, in Quick Gift Entry or on the **Gifts** tab, with the donor you are crediting and the value you record as **Amount**. For stock, set **Payment Method** to **Stock**.
2. Open the gift and click **Edit**.
3. For stock, fill in **Stock Symbol** and **Shares**.
4. For a bequest, an annuity or a trust payment, choose the **Planned Gift Type**.
5. When the money came through a donor-advised fund, a family foundation, an IRA or an employer program, choose the **Gift Source** and type the sponsor or foundation in **Gift Source Name**.
6. Click **Save**.

You should see: the fields on the gift's **Details** tab. The gift still counts in the donor's giving. The report **DAF and Stock Gifts This Year** lists gifts of stock and gifts through a donor-advised fund.

## To Add a Gift From a Person's or Organization's Page

1. Open the person, household or organization in the BarnCRM Fundraising app.
2. Click **Enter a Gift** in the action bar. Quick Gift Entry opens in a window with the donor already filled in.
3. Fill in the gift as in [To enter a gift with Quick Gift Entry](#to-enter-a-gift-with-quick-gift-entry): amount, date, payment method, appeal and fund, a scheduled payment, goods, a tribute or a match all work here.
4. Click **Save** (the window closes) or **Save and New** (the window stays open for the next gift from this donor).

You should see: the gift in the record's **Gifts** list. For money promised but not arrived yet, an admin can use **New** on the **Gifts** tab and set **Status** to `Pending`.

## To See Giving From the BarnCRM App

In the **BarnCRM Console** app, a person, household or organization page has a **Giving at a Glance** card at the top of the sidebar: **Total Giving**, **Last Gift Date** and **Donor Level**.

1. Open the person, household or organization in the **BarnCRM Console** app.
2. Read the **Giving at a Glance** card.
3. To record a gift, click **Enter a Gift** on the card. Quick Gift Entry opens with the donor filled in.

You should see: the card's figures move once the gift is saved and the page is refreshed. No card means you have no Fundraising permission set; no **Enter a Gift** button means you can read gifts but not enter them.

## To Read a Gift Page

A gift opens on the gift record page, with three tabs: **Details** (open first), **Credits and Tributes** and **Related**. From top to bottom:

- The action bar: **Edit**, **Refund or Write Off** (only while **Status** is `Received`) and **Delete**.
- On **Details**, **Gift**: donor, **Household** (filled in from the donor, so you never set it), **Appeal**, **Commitment** and **Scheduled Payment** (the payment of a pledge or recurring gift the gift pays, if any), **Amount**, **Gift Date**, **Payment Method**, **Status**, **Payment Reference**.
- **Thank-You, Receipt and Recognition**: **Thank-You Status**, **Thank-You Date**, **Receipt Number**, **Matched Gift**, **Tribute**, and on a refund, **Original Gift** and **Refund Reason**.
- **In-kind Gift**, only on an in-kind gift.
- Side panels: **Posting**, **Gift Allocations** (which funds the gift went to, with **Edit Funds**: see [To split a gift across funds](#to-split-a-gift-across-funds)), **Receipts** and **Activity**.
- On **Credits and Tributes**: the **Soft Credits** and **Tribute** panels.
- On **Related**, lists: **Gift Allocations** (which funds the gift went to), **Refunds and Write-Offs**, **Tributes** and **Thank-Yous** (each thank-you sent for the gift).

Gift statuses:

- **Received**: the money arrived. It counts in giving totals.
- **Pending**: expected, not yet arrived. It counts in no total, export, receipt or thank-you.
- **Refunded** and **Written off**: set for you when the whole gift has gone back. See [Refunds and write-offs](refunds.md).
- **Cancelled**: a Pending gift that will never be paid. See [Refunds and write-offs](refunds.md#to-cancel-a-pending-gift).

A gift without a fund goes in full to your organization's default fund, as one line in **Gift Allocations**. Allocations always add up to the gift.

## To Split a Gift Across Funds

Use this when a donor asks for part of a gift to go to another fund, for example "half to the building fund".

1. Open the gift.
2. In the **Gift Allocations** card, click **Edit Funds**.
3. Change the first row's **Amount** or **Percent**, click **Add a Fund**, and choose the other **Fund**. The new row starts with what is left.
4. Check that the badge reads "Left to assign: $0.00", then click **Save**.

You should see: "Funds saved. The gift's allocations now match the split." and one row per fund. With two or more funds you can also drag a divider on the bar under the rows, or select it and press the arrow keys, to move money between the two funds beside it.

If **Edit Funds** is missing and the card says "This gift is in the books", the gift is posted to accounting or dated in a closed period: record a refund instead, or ask your bookkeeper. **Fundraising Staff Access** and **Fundraising Admin** can remove a fund from a gift; if the editor says you cannot, ask your BarnCRM admin.

## To Add a Soft Credit

A soft credit recognizes someone who influenced a gift but did not give it, such as the board member who asked. It never changes the money.

1. Open the gift.
2. Click the **Credits and Tributes** tab. In the **Soft Credits** panel, click **Add Credit**.
3. Choose the **Person to recognize**. Each name in the list shows the person's email and mailing city under it, so two people with the same name look different.
4. Choose **Why they are recognized**: **Solicitor**, **Honoree**, **Influencer**, **Household Member**, **Matched Donor** or **Other**. With **Other**, type **Your own wording**.
5. Check the **Amount** and click **Save**.

You should see: the person in the panel with no badge. To take it off, click **Remove** beside it.

Credits marked **Automatic** are made by BarnCRM. When a household member gives, every other current member of that household is credited for the full amount. They follow the gift and the household, so they have no **Remove** button. To change one, fix the gift or the household, or add a credit of your own.

## To Record a Tribute (in Honor or in Memory)

The **Tribute** panel on the gift's **Credits and Tributes** tab shows the tribute and whether the family has been told. The tribute itself is a separate record.

1. Open the gift and click the **Related** tab. In its **Tributes** list, click **New**. The gift is filled in for you.
2. Choose the **Type**: **In honor of** or **In memory of**.
3. Type the **Honoree Name**, or choose **Honoree Contact** if the person is already in BarnCRM.
4. Fill in who should be told: **Notification Recipient Contact**, or type **Notification Recipient Name** if they are not in BarnCRM.
5. Type any **Message** from the donor and click **Save**.
6. When the letter has gone out, open the gift, click **Credits and Tributes**, and click **Mark Notification Sent** in the **Tribute** panel.

Quicker, while entering the gift in Quick Gift Entry: open **This Gift Honors Someone** under **Fund**, choose the **Type**, pick the **Honoree Contact** or type the **Honoree Name**, and fill in who to notify. The tribute is saved with the gift. Add a **Message** afterwards from the gift's **Tributes** list if there is one.

You should see: the panel reads "In memory of ..., Notify ..." and then **Notification sent** with the date. BarnCRM does not send the letter; the button records that you did. The **Notifications to Send** list view on Tributes shows the ones still waiting.

## To Link a Matching Gift

When an employer matches an employee's gift, the employer is the donor of its own gift, and the employee gets a soft credit for causing it.

1. Open the employee's person page and check that **Employer** names the company. If it is blank, click **Edit**, fill it in and click **Save**.
2. Enter the employee's gift, and then the employer's gift (donor: the organization), as usual.
3. Open the employer's gift and click **Edit**.
4. In **Matched Gift**, choose the employee's gift. Click **Save**.

You should see: on the employer's gift, the employee in **Soft Credits** as **Matched Donor**, marked **Automatic**. The employee's gift shows the link in its own **Matched Gift**. You enter the link once, from the employer's side. To undo it, clear **Matched Gift**. If you change the employer's gift amount, the credit changes with it. A deleted gift restored from the Recycle Bin gets its link and its automatic credits back.

Quicker, when you enter the employer's gift in Quick Gift Entry: with the organization as donor, open **Matches an Employee's Gift** under **Fund** and choose the employee's gift from the list (gifts from people whose **Employer** is this organization, not matched yet, newest first). Saving the gift links both sides.

## To Find Gifts Made on a Donation Page

When your admin has given an appeal an online donation page, BarnCRM writes each online gift
for you once the donor's form is processed.

1. Open the appeal and look at its gifts.
2. An online gift has a **Payment Reference** and a **Payment Method** of **Card** (Stripe) or
   **Other** (PayPal).

You should see: **Pending** while the payment is being confirmed, then **Received**, dated the
day it was paid. **Cancelled** means the donor left the checkout without paying; you can keep
or delete it. A refund made at Stripe or PayPal sets the gift to **Refunded** by itself, so do
not record that refund again. A gift under your organization's minimum, or one of too many
tried on the same appeal in an hour, is refused before checkout, so no gift is written for it.

A donor who pays a pledge with **Pay Online** in the donor portal gets the same kind of gift, on
the pledge instead of an appeal: it appears as **Received** once the payment is confirmed and
counts against the pledge's next payment.

When your admin has turned on automatic recurring payments, a donor who chooses Pay Online on a
recurring gift is charged automatically each period by Stripe. Each charge appears as
a **Received** gift on the recurring gift without anyone entering it. The recurring gift shows
**Processor Subscription Id**, and a failed charge, a new card or a cancellation at the processor
shows in **Failed Charges**, **Card Expires** and **Cancelled at Processor**, as on the Recurring
Donor Health page. A donor fixes a failed or expiring card with **Update Card** in the donor
portal; nobody at your organization handles the card. To stop the charges, cancel the
subscription in Stripe, then set the gift's Status yourself.

## Common Problems

- "This gift has a receipt number, so its amount, date, donor and in-kind description cannot change. Void the receipt and reissue it, or record a refund." The donor holds a receipt for this gift. Use **Void and Reissue** ([Receipts and thank-yous](receipts-and-acknowledgments.md)) or record a refund.
- "This gift has been posted to accounting, so its date, amount, donor, payment method, reference and funds cannot change and it cannot be deleted." The bookkeeper has exported it. Record a refund, or ask whoever posts gifts to unpost it.
- "This gift is dated in a closed accounting period (the books are closed through ...)" The books for that month are closed. Record a refund instead: it is dated today.
- "The books are closed through ..., so a gift dated on or before that day cannot be added to them." Date the gift after the close date, or ask your admin.
- "Choose one donor: a person or an organization, not both." Clear one of the two donor fields.
- "A gift amount cannot be zero." Enter the amount received. For goods, set **Payment Method** to **In-kind**.
- "The gift was saved, but it is already split across more than one fund, so the fund you chose was not applied." Open the gift to check its **Gift Allocations**.
- "The donor's scheduled payments could not be loaded." You can still save the gift on its own and link it to the payment later.
- "The matching gift must come from an organization. Open the company's gift and link the employee's gift to it." You opened the employee's gift. Link from the company's gift.
- "That gift is from someone whose employer is a different organization." Check **Employer** on the person, or clear it if you are not sure.
- "A gift that has been refunded or written off cannot be part of a matching gift pair." Link the replacement gift instead.
- "This gift is in memory of the person you have chosen to notify." Choose a family member or friend as the notification recipient.
- "This gift already has a tribute." One tribute per gift: put a second name in the **Message**.
- "The gift could not be saved. Your administrator can find the details in the Error Log." Try again; if it repeats, tell your admin.

## Related

- [Gift batches](gift-batches.md), [Pledges and recurring gifts](commitments.md), [Refunds and write-offs](refunds.md), [Receipts and thank-yous](receipts-and-acknowledgments.md)
- [People and households](people-and-households.md)
- Admin Guide: [Gifts](../admin-guide/gifts.md), [Quick Gift Entry](../admin-guide/quick-gift-entry.md), [Soft credits](../admin-guide/soft-credits.md), [Tributes](../admin-guide/tributes.md), [In-kind gifts](../admin-guide/in-kind-gifts.md), [Matching gifts](../admin-guide/matching-gifts.md), [Funds](../admin-guide/funds.md), [Posting and closed periods](../admin-guide/posting-and-closed-periods.md)
