# Golden Money Scenarios

Seven small scenarios, one for each area where BarnCRM adds up money. Each uses a few records
with fixed amounts, and every expected total is worked out by hand below, so a wrong total is
plain to see without trusting the code that produced it.

Each scenario has an Apex test class that builds the same records and asserts the same totals,
with the arithmetic written above each assertion. Walk through the scenarios in a test org
before a package version is promoted: enter the inputs, read the totals, and compare them with
the tables. A difference is a bug; [report it](before-you-test.md#report-a-failure) with the
scenario name.

Before you start: an org from [Before you test](before-you-test.md), with the packages each
scenario names deployed. Use people and organizations that have no gifts yet, or read each
expected total as a change from what the record showed before. Totals are recalculated a few
seconds after a save; refresh the record page before reading one.

| Scenario | Apex test class | Package |
|---|---|---|
| [Gifts, Allocations and Fund Totals](#gifts-allocations-and-fund-totals) | `GoldenGiftFundTotalsTest` | BarnCRM Nonprofit |
| [Soft Credits, Donor Totals and Levels](#soft-credits-donor-totals-and-levels) | `GoldenSoftCreditTotalsTest` | BarnCRM Nonprofit |
| [Pledge Installments](#pledge-installments) | `GoldenInstallmentTotalsTest` | BarnCRM Nonprofit |
| [Receipt Deductible Amounts](#receipt-deductible-amounts) | `GoldenReceiptAmountsTest` | BarnCRM Nonprofit |
| [Membership Dues](#membership-dues) | `GoldenMembershipDuesTest` | BarnCRM Memberships |
| [Event Tickets With Fair Market Value](#event-tickets-with-fair-market-value) | `GoldenEventTicketTotalsTest` | BarnCRM Events |
| [Grant Payments and Restricted Balance](#grant-payments-and-restricted-balance) | `GoldenGrantPaymentTotalsTest` | BarnCRM Nonprofit |

## Gifts, Allocations and Fund Totals

Ana Nolan, in the Nolan household, gives three gifts and asks for part of one back. Funds:
**General** (the default fund) and **Building**.

| # | Input |
|---|---|
| 1 | Gift 1: 100 from Ana, Received, all to General. |
| 2 | Gift 2: 250 from Ana, Received, split 150 to Building and 100 to General. |
| 3 | Gift 3: 40 from Ana, Pending. |
| 4 | Refund 50 of Gift 2. |

| Total | Expected | Worked out |
|---|---|---|
| Refund taken from Building | -30 | 150 / 250 x 50 = 30 |
| Refund taken from General | -20 | 100 / 250 x 50 = 20 |
| Ana: Total Giving | 300 | 100 + 250 - 50 = 300 (the Pending 40 is not received yet) |
| Ana: Gift Count | 2 | Gift 1 + Gift 2; a refund is not a gift, and a Pending gift is not yet one |
| Ana: Largest Gift | 250 | the larger of 100 and 250, as given before the refund |
| Nolan household: Total Giving | 300 | 100 + 250 - 50 = 300 |
| General: Total Raised | 180 | 100 + 100 - 20 = 180 |
| Building: Total Raised | 120 | 150 - 30 = 120 |
| Both funds together | 300 | 180 + 120 = 300, the same as Ana's total |
| General: Gift Count | 2 | Gift 1 and Gift 2 |
| Building: Gift Count | 1 | Gift 2 only |

## Soft Credits, Donor Totals and Levels

Ana and Luis Garcia share the Garcia household, and **Automatic household soft credits** is on.
Donor levels: **Friend** from 100 to under 1,000, **Sustainer** from 1,000 to under 5,000,
**Leadership Circle** from 5,000. A minimum is included and a maximum is not.

| # | Input |
|---|---|
| 1 | Ana gives 250. Luis is credited automatically. |
| 2 | Ana gives 100. Luis is credited automatically. |
| 3 | Riverbend Manufacturing gives 1,000. Add a soft credit by hand: Luis, role **Solicitor**, 1,000. |
| 4 | Refund 40 of Ana's 250. |

| Total | Expected | Worked out |
|---|---|---|
| Ana: Total Giving | 310 | 250 + 100 - 40 = 310 |
| Ana: Gift Count | 2 | the 250 and the 100 |
| Garcia household: Total Giving | 310 | what Ana gave; soft credits are not giving |
| Riverbend: Total Giving | 1,000 | one gift of 1,000 |
| Luis: Total Soft Credits | 1,310 | 250 + 100 + 1,000 - 40 = 1,310 |
| Luis: Soft Credit Count | 3 | the 250, the 100 and the 1,000; the refund is not a gift |
| Ana: donor level | Friend | 100 <= 310 < 1,000 |
| Riverbend: donor level | Sustainer | 1,000 is the Sustainer minimum, which is included |
| Luis: donor level | none | he gave 0 himself, below 100; soft credits do not count toward a level |

## Pledge Installments

Ana Nolan pledges 1,000 in three monthly payments of 333.33, starting 15 January 2027: Type
**Pledge**, **Expected Total** 1,000, **Amount** 333.33, **Installments Planned** 3, **Frequency**
Monthly.

| # | Input |
|---|---|
| 1 | Save the pledge. |
| 2 | A gift of 333.33 from Ana on the pledge. |
| 3 | A gift of 200 from Ana on the pledge. |

| Total | Expected | Worked out |
|---|---|---|
| Payment 1 expected | 333.33 | the even amount |
| Payment 2 expected | 333.33 | the even amount |
| Payment 3 expected | 333.34 | 1,000 - 333.33 - 333.33 = 333.34 |
| The three payments | 1,000 | 333.33 + 333.33 + 333.34 = 1,000 |
| Due dates | 15 January, 15 February, 15 March 2027 | one a month from the start |
| Paid To Date | 533.33 | 333.33 + 200 = 533.33 |
| Balance | 466.67 | 1,000 - 533.33 = 466.67 |
| Payment 1 | Paid, 333.33 | 333.33 paid of 333.33 |
| Payment 2 | Partially paid, 200 | 200 paid of 333.33, 133.33 to go |
| Ana: Pledge Balance | 466.67 | what the pledge still owes |
| Nolan household: Pledge Balance | 466.67 | what the pledge still owes |

## Receipt Deductible Amounts

Gifts where the donor received something: the receipt states the value received and the
deductible amount, which is the payment less that value and never less than zero. Enter each as
a gift with **Benefit Value** and **Benefit Description**, then issue its receipt.

| # | Gift | Benefit |
|---|---|---|
| 1 | 350 | a dinner, 85 |
| 2 | 825 | four gala tickets, 245 (the event ticket scenario below) |
| 3 | 1,500 | a weekend retreat, 250.50 |
| 4 | 50 | a concert ticket, 60 |

| Receipt | Expected deductible amount | Worked out |
|---|---|---|
| Gift 1 | $265.00 (value stated: $85.00) | 350 - 85 = 265 |
| Gift 2 | $580.00 | 825 - 245 = 580 |
| Gift 3 | $1,249.50 | 1,500 - 250.50 = 1,249.50 |
| Gift 4 | $0.00 | 50 - 60 = -10, below zero, so 0 |

A year end statement for one donor with a cash gift of 100, Gift 1 above (350), and a gift of two
laptops (in-kind, fair market value 900):

| Total | Expected | Worked out |
|---|---|---|
| Statement total | $450.00 | 100 + 350 + 0 = 450. The statement states what was paid (350, not 265), and goods are never valued, so the laptops' 900 is not stated anywhere. |

## Membership Dues

Three levels on one fund: **Individual** 50, **Family** 120, **Patron** 500, each 12 months. A
gift to the fund buys the highest level whose dues it meets. Five people each give one gift to
the fund; run the nightly membership step (or wait for it).

| # | Person | Gift |
|---|---|---|
| 1 | Amaya | 75 |
| 2 | Brooks | 120 |
| 3 | Chen | 499.99 |
| 4 | Diaz | 500 |
| 5 | Evans | 49.99 |

| Total | Expected | Worked out |
|---|---|---|
| Memberships made | 4 | five gifts, but 49.99 is under the lowest dues of 50 |
| Amaya | Individual | 50 <= 75 < 120 |
| Brooks | Family | 120 meets the Family dues exactly |
| Chen | Family | one cent short of 500 |
| Diaz | Patron | 500 meets the Patron dues exactly |
| Evans | no membership | 49.99 < 50 |
| Amount Paid, all terms | 1,194.99 | 75 + 120 + 499.99 + 500 = 1,194.99 |
| Dues, all terms | 790 | 50 + 120 + 120 + 500 = 790 |
| Paid above dues | 404.99 | 1,194.99 - 790 = 404.99 (25 + 0 + 379.99 + 0) |

## Event Tickets With Fair Market Value

The Spring Gala sells three tickets: **Dinner** 150 (fair market value 60), **Patron** 500 (fair
market value 100) and **Student** 25 (no fair market value, so its price is its value). Payments
must be set up for the online payment step.

| # | Input |
|---|---|
| 1 | Jane registers with a Dinner ticket, and adds guests: Kim (Dinner), Lee (Patron), Max (Student). |
| 2 | Jane pays 825 online. |
| 3 | Max cannot come: set his attendee status to Cancelled and refund his 25. |

| Total | Expected | Worked out |
|---|---|---|
| Amount Owed after step 1 | 825 | 150 + 150 + 500 + 25 = 825 |
| Benefit value on Jane's gift after step 2 | 245 | 60 + 60 + 100 + 25 = 245 |
| Deductible on Jane's receipt | $580.00 | 825 - 245 = 580 |
| Amount Owed after step 3 | 800 | 825 - 25 = 800 |
| Amount Paid after step 3 | 800 | 825 - 25 refunded = 800 |
| Benefit value after step 3 | 220 | 245 - 25 = 220 |

## Grant Payments and Restricted Balance

The Lakeside Foundation awards 25,000, **Restricted**, for 1 January 2027 to 31 December 2028.

| # | Input |
|---|---|
| 1 | Build the award schedule: 10,000 due 1 January 2027, 10,000 due 1 July 2027, 5,000 due 1 January 2028. |
| 2 | Mark the 1 January 2027 and 1 January 2028 payments received. |
| 3 | Cancel the 1 July 2027 payment. |
| 4 | Add restricted fund entries: Spent 4,000, Spent 2,500, Released 1,000. |

| Total | Expected | Worked out |
|---|---|---|
| Amount Scheduled after step 1 | 25,000 | 10,000 + 10,000 + 5,000 = 25,000, the amount awarded |
| Amount Received | 15,000 | 10,000 + 5,000 = 15,000 |
| Amount Scheduled after step 3 | 15,000 | 25,000 - 10,000 cancelled = 15,000 |
| Awarded but not scheduled | 10,000 | 25,000 - 15,000 = 10,000 |
| Restricted Received | 15,000 | each received payment writes its own entry: 10,000 + 5,000 |
| Restricted Spent | 6,500 | 4,000 + 2,500 = 6,500 |
| Restricted Released | 1,000 | one entry of 1,000 |
| Restricted Balance | 7,500 | 15,000 - 6,500 - 1,000 = 7,500 |
