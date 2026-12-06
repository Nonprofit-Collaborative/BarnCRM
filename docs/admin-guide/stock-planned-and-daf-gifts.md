# Stock, Planned and Donor-Advised Fund Gifts

## What It Does

Five fields on a gift describe where it came from when it was not a simple gift of money from
the donor:

| Field | Shown | What it holds |
|---|---|---|
| **Stock Symbol** | When **Payment Method** is Stock | The ticker symbol |
| **Shares** | When **Payment Method** is Stock | How many shares |
| **Planned Gift Type** | Always | Bequest, Beneficiary Designation, Charitable Gift Annuity, Charitable Remainder Trust, Life Insurance or Other (record a charitable lead trust as Other); empty for any other gift |
| **Gift Source** | Always | Donor-Advised Fund, Family Foundation, IRA Charitable Distribution, Employer Giving Program or Other; empty for a gift straight from the donor |
| **Gift Source Name** | When **Gift Source** is filled in | The fund's sponsor or the foundation, for example the donor-advised fund's sponsor |

The donor stays the person or organization you credit, so the gift counts in their giving totals,
levels and scores as usual. The fields describe the gift; nothing reads them for a total, the
accounting export or the posting lock.

They are on the gift page (**Details** tab, **Gift** section), on the standard New and Edit
form, and in the **Gifts** report type. Fundraising Admin and Fundraising Staff Access edit them; Fundraising Read
Only sees them.

## How to Turn It On

Nothing to turn on: the fields and the report come with the Fundraising module.

## A Five-Minute Walkthrough

Do this as David, with the sample data loaded.

1. Open the **Gifts** tab and find a gift whose **Payment Method** is **Stock**. The sample
   data has many, with the symbols `EXMP`, `SMPL` and `DEMO`.
2. Open it and look at the **Gift** section of the **Details** tab. **Stock Symbol** and
   **Shares** are filled in, and **Amount** holds the value that was recorded.
3. Go back to the **Gifts** tab and find a gift whose **Gift Source** is **Donor-Advised
   Fund**. One of the sample gifts has the **Gift Source Name** `Example Charitable Giving
   Account`.
4. Open it. **Gift Source** and **Gift Source Name** are shown, and **Stock Symbol** and
   **Shares** are not, because the payment method is not Stock.
5. Open the **BarnCRM Fundraising** report folder and run **DAF and Stock Gifts This Year**. It
   lists this year's gifts that came through a donor-advised fund or were gifts of stock, with
   the sponsor, the symbol and shares, and the total.
6. On the donor of either gift, check that the gift is in their giving total: the donor is
   credited as for any other gift.

## The DAF and Stock Gifts Report

**DAF and Stock Gifts This Year**, in the **BarnCRM Fundraising** report folder, lists this year's
gifts that came through a donor-advised fund or were gifts of stock, with the sponsor, the
symbol and shares, and the total. Pending and Cancelled gifts are left out. Change the date
filter or add **Planned Gift Type** to make your own planned giving report.

## Things to Know

- **The amount is yours to enter.** BarnCRM does not price stock. Enter the value you record,
  usually the average of the high and low price on the day the shares arrived.
- **Receipts are unchanged.** A gift through a donor-advised fund is legally the sponsor's gift,
  so many organizations send the donor a thank-you without a tax receipt. BarnCRM does not
  change receipt wording for these fields; use **Do Not Thank** on the gift, or a receipt
  template of your own, as your accountant advises.
- **A planned gift is a gift received.** Record a bequest or an annuity payment when the money
  arrives. An intention that has not paid yet is not a gift; keep it as a note or an ask.

## Common Mistakes

**Stock Symbol and Shares are not on the form.** They show only when **Payment Method** is
**Stock**. Choose **Stock** first, and the two fields appear.

**The gift is not on the DAF and Stock Gifts This Year report.** The report lists only gifts
dated this year, with a status of Received, Refunded or Written off, that have **Gift Source**
set to **Donor-Advised Fund** or **Payment Method** set to **Stock**. A Pending or Cancelled
gift, a gift from an earlier year, or a donor-advised fund gift left with an empty **Gift
Source** will not appear. Fix the field on the gift, or change the date filter on your own copy
of the report.

**`A gift amount cannot be zero.`** BarnCRM does not price stock, so a gift of shares still
needs the value you record in **Amount**. Enter it, usually the average of the day's high and
low price. For goods or services, set **Payment Method** to **In-kind** and put their worth in
**Fair Market Value** instead.

**A pledged bequest recorded as a gift.** An intention that has not paid is not a gift. Record
the bequest or annuity payment when the money arrives, with **Planned Gift Type** filled in,
and keep the intention as a note or an ask.
