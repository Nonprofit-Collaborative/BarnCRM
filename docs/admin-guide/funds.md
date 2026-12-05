# Funds

## What It Does

A fund is the designation or restriction on money you receive: your general fund, a
building fund, a scholarship fund, a restricted grant. Every gift is designated to one or
more funds, so Tom can answer "how much of our cash is restricted" and Jen can hand the
bookkeeper a total per fund without a spreadsheet.

One fund is marked as the default. Any gift entered without a designation goes there, so
fund reporting stays complete even when David is entering checks quickly at an event. A new
org's default is **Uncategorized**, so a gift nobody designated is never counted toward a real
fund by guesswork: you can see exactly which gifts still need a fund, and move them when you
know.

## How to Turn It On

Funds arrive with the Fundraising module. There is nothing to install separately.

A new org arrives with one fund, **Uncategorized**: active, unrestricted, with no accounting
code, and already the default, so the first gift has somewhere to go. It is created only when
the org has no fund at all and no default fund set. An org that already has a fund, or has
chosen a default, is left exactly as it is, and an upgrade never brings the fund back if you
rename, deactivate or delete it. Add your own funds at any time, and make one of them the
default instead if every undesignated gift really does belong there.

The allocation to the default fund is part of saving the gift, so BarnCRM writes it even when
the person entering the gift cannot see the gift afterwards (for example, a gift entered for
another owner).

1. On **Fundraising Home**, under **More**, open **Funds** (or find Funds in the App Launcher).
2. Create the other funds your organization actually uses. Most organizations start with two
   or three. You can add more at any time.
3. To change which fund catches undesignated gifts, open **BarnCRM Settings**, choose
   **Fundraising**, and change **Default fund**. Click **Save** and wait for **Saved**. That
   setting decides where gifts land.
4. **Is Default** on each fund shows that setting: saving **Default fund** moves the flag to the
   chosen fund at once, and ticking it on a different fund is refused with a message pointing to
   **Default fund**. While **Default fund** is blank, the fund ticked **Is Default** catches
   undesignated gifts instead, and ticking it on a second fund clears it on the first.

No Salesforce Setup step is needed.

## A Five-Minute Walkthrough

You are David, and you are setting up funds before your first gift entry session.

1. On **Fundraising Home**, under **More**, open **Funds** (or find Funds in the App Launcher). **Uncategorized** is already there, ticked **Active** and **Is
   Default**, and not **Restricted**. (If your org already had funds, it is not added: tick
   **Is Default** on the fund that should catch undesignated gifts.)
2. Open **Uncategorized**. You see the fund's page with **Total Raised**, **Total Raised This
   Year**, **Gift Count** and **Last Gift Date** all empty. BarnCRM calculates these, so they
   are shown as read only.
3. Click **New** and create a fund named `General`, ticked **Active** and not **Restricted**,
   because unrestricted money is money the board can spend on anything. Leave **Is Default**
   unticked and save.
4. Click **New** again and create a second fund named `Scholarship`, this time ticking
   **Restricted** and entering a description such as "Donor restricted: tuition support
   only". Leave **Is Default** unticked and save.
5. Reopen **Uncategorized**. **Is Default** is still ticked, which confirms only one default
   exists.
6. Enter a gift for any donor without choosing a fund (see the Gifts page). Open the gift
   and look at its allocations: one allocation for the whole amount, pointing at
   **Uncategorized**.
7. Return to **Uncategorized**. Once the giving totals have been calculated, **Total
   Raised** shows the gift and **Totals Last Updated** shows when the number was worked
   out. Its **Gift Count** is the number of gifts still waiting for a fund; open a gift and
   click **Edit Funds** to designate it.
8. If your organization does want undesignated gifts counted as general money, open
   **BarnCRM Settings**, choose **Fundraising**, set **Default fund** to `General` and click
   **Save**. New undesignated gifts now go there; gifts already in **Uncategorized** stay
   until you move them.

## List Views

**Funds** has **All Funds**, **Active Funds** and **Inactive Funds**. Only the starting
**Uncategorized** fund ships; every other fund, and its accounting code, is your decision.

## Common Mistakes

- **No fund is marked as the default.** A gift entered without a designation then fails to
  save with "No default fund is set. Open BarnCRM Settings, choose Fundraising, and pick the
  fund that undesignated gifts should go to." Fix it by ticking **Is Default** on one fund.
- **Deleting a fund that has gifts.** BarnCRM blocks it, because deleting a fund would
  make historical allocations meaningless. Untick **Active** instead: the fund stops being
  offered on new gifts and keeps its history.
- **Two funds that mean the same thing.** "General" and "General Fund" split your reporting
  in half. Pick one, move any allocations, then deactivate the other.
- **Expecting an import to move Total Raised the instant it finishes.** A gift saved by a
  person updates its funds' totals a few seconds after the save (see "After the save, or
  during it" in [Rollups](rollups.md)), and the totals from an import or other bulk change
  catch up within minutes. **Totals Last Updated** on the fund
  tells you when the number was worked out, so you always know whether you are looking at a
  fresh number.
