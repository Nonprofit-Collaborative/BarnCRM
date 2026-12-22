# Money From Other Modules as Gifts

## What It Does

With Fundraising installed, money that comes in through another BarnCRM module is recorded as a
Fundraising gift, so giving totals, donor levels, receipts and reports count every dollar:

| Money | Module | The gift |
| --- | --- | --- |
| Dues paid online | BarnCRM Memberships | From the member: the household or organization on the term, else the person. The term's **Gift ID** names the gift, so renewal from gifts never renews from the same dues again. |
| Event tickets paid online | BarnCRM Events | From the registrant. Its **Benefit Value** is what the attendees receive: each ticket type's **Fair Market Value**, or the ticket's price when the ticket type has none. A receipt shows only the part above that as deductible. |
| Grant payments received | BarnCRM Grants | From the funder, payment method **Grant**, booked to the grant's fund when the grant names one. |

Each gift is written once per payment, even when the payment is reported twice, and follows its
payment afterwards:

- A refund reverses the gift the way **Refund** on a gift does.
- A grant payment whose amount or received date changes brings its gift in step.
- A grant payment that leaves **Received**, or is deleted, deletes its gift. A gift that cannot be
  deleted (receipted or posted to accounting) is kept and logged in the Error Log.

A payment that names no person or organization writes no gift, and the Error Log says which.

## Who Sees What

The gift is written as the person whose work causes it (the staff member marking a grant
payment received) or as the Payments processing user (online dues and tickets), so that person
needs Fundraising access to write gifts. Without it, the gift is not written and the Error Log
says why; the membership term, registration or grant payment is saved either way.

## How to Turn It On

It is on by default, one setting for each source. To keep a source out of giving, open
**BarnCRM Settings**, **Fundraising**, and clear the matching box:

| Setting | Default | What it does |
| --- | --- | --- |
| Record online dues as gifts | On | Dues paid online become gifts from the member. |
| Record paid event tickets as gifts | On | Tickets paid online become gifts from the registrant, with their fair market value as the benefit. |
| Record received grant payments as gifts | On | Received grant payments become gifts from the funder. |

Turning a setting off writes no new gifts for that source. Gifts already written stay and still
follow their payments. Each setting applies only when its module is installed; turning
Fundraising off in BarnCRM Settings, Modules stops all three.

## A Five-Minute Walkthrough

1. On a ticket type, set **Fair Market Value** to 40 (the dinner) and **Price** to 100.
2. Register one attendee for that ticket and pay online.
3. Open the registrant's gifts: one **Received** gift of 100, **Benefit Value** 40.
4. On a grant, mark an expected payment **Received**: the funder has a **Grant** gift for its
   amount on the received date.
5. Set that payment back to **Expected**: the gift is gone.

## Common Mistakes

- **Fair Market Value left empty on a ticket that is partly a gift.** Empty counts as the full
  price, so nothing is deductible. Enter what the attendee receives (0 when nothing).
- **Expecting dues entered by hand to become gifts.** Only dues paid online through BarnCRM
  Payments are recorded; enter a gift for dues paid another way when you count them as giving.
- **A grant payment gift missing.** The person who marked it received has no Fundraising access,
  or the grant names no funder. The Error Log says which.
