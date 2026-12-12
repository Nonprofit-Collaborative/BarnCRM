# Ask Pipeline

## What It Does

An ask is a request you plan to make, or have made, to one donor: "ask the Garcia family for 5,000 for the new roof by March." The Ask Pipeline keeps every open ask in one place, shows which step each one is at, and records how it ended. Fundraisers see it as a board of cards, one column per step.

It does this without the Salesforce Opportunity object. Fundraising runs on a Salesforce Platform license, so BarnCRM keeps its own **Ask** record (numbered ASK-000001, ASK-000002 and so on).

Things to hold on to:

- **Stage and Outcome are different.** A stage is a step on the way (Identified, Qualified, Cultivating, Ask Planned, Asked). An outcome is how the ask ended: **Open**, **Won**, **Declined** or **Withdrawn**. Every ask starts **Open**. Won, Declined and Withdrawn are not stages.
- **Closing a Won ask can record the gift for you.** The Close Ask window can save the gift or the pledge, link it to the ask and set the outcome in one step, or all of it fails and nothing is saved.
- **Changes are kept.** Changes to **Stage**, **Outcome**, **Ask Amount** and **Target Date** are listed in the **Ask History** related list on the ask.
- **Dates fill in themselves.** **Stage Changed Date** and **Closed Date** are set automatically.

## How to Turn It On

It is part of Fundraising, so there is no separate switch. Give people one of these permission sets (BarnCRM Settings, **Access**):

- **Fundraising Staff Access**: creates and edits asks. Cannot delete.
- **Fundraising Admin**: also deletes asks.
- **Fundraising Read Only**: sees the board and the asks, and cannot change them.

Then set your stages, or leave the defaults.

1. Open **BarnCRM Settings** and choose the **Fundraising** section.
2. Find **Ask Pipeline stages, in order**. Type the stage names in order, separated by semicolons.
3. Save.

The default is `Identified;Qualified;Cultivating;Ask Planned;Asked`. Leaving it empty uses the default. This is one setting for the whole organization.

Leave **Won**, **Declined** and **Withdrawn** out of the list. They are outcomes.

How the list behaves:

- A new ask with no stage starts at the first stage.
- A stage that is not in the list is refused when an ask is created or moved.
- Renaming or removing a stage does not change asks already in it. They appear in a **Not in Your Stage List** column on the board until someone moves them, and other edits to them still save.
- The board shows stages in your list order. Reports group **Stage** alphabetically.

### Who Sees Which Asks

By default every fundraiser sees every ask (Public Read/Write), because a small team shares one pipeline. To keep each fundraiser's asks private, set **Ask** to **Private** in Setup, **Sharing Settings**. This is the one Setup step for this feature.

## What Fundraisers See

In the **BarnCRM Fundraising** app, the **Ask Pipeline** tab shows:

- Totals at the top: **Open Asks** (count), **Open Ask Total**, **Won This Fiscal Year** (count and ask amount) and **Declined This Fiscal Year** (count). The fiscal year is your org's fiscal year from Setup, counted by **Closed Date**. The totals are always exact.
- The **Board** (one column per stage with its count and total) and the **List**. The board draws up to 1,000 open ask cards and says so when there are more. A last **Recently Closed** column shows up to 50 asks closed in the last 30 days, each with its outcome, and its card menu has **Reopen Ask**.
- Cards move by dragging (mouse, or touch with a press and hold), by keyboard (focus the card, Space to pick it up, arrow keys, Enter to drop, Escape to cancel), or by the card menu's **Move to**. Every move is read out to screen readers. Recently Closed and Not in Your Stage List cards cannot be dragged, and nothing can be dropped on those columns.
- **Everyone's Asks** and **My Asks** filters, and a **New Ask** button. While there are no asks the page shows its empty state with one **New Ask** button; the button at the top of the page returns once there is an ask.

The **Asks** tab has the list views **Open Asks**, **My Open Asks** and **All Asks**. An **Asks** related list, with a **New** button, is on person, household and organization pages in the BarnCRM Fundraising app. The user guide page [The Ask Pipeline](../user-guide/ask-pipeline.md) covers the daily steps.

## A Five-Minute Walkthrough

1. Open **BarnCRM Settings**, **Fundraising**. Leave **Ask Pipeline stages, in order** empty to use the defaults.
2. Open the **BarnCRM Fundraising** app and the **Ask Pipeline** tab. The board shows five empty columns.
3. Choose **New Ask**. Pick a **Donor Contact**, type an **Ask Amount** of 1,000 and a **Target Date**, and save. The card is in **Identified**.
4. Drag the card to **Cultivating**. The column counts and totals change.
5. In the card's menu choose **Close Ask**. Under **How Did It End?** choose **Won**, then **Record the Gift Now**, and save.
6. The card moves to **Recently Closed** with a **Won** badge. **Won This Fiscal Year** shows 1, and the gift is on the donor's record.

## Common Mistakes

- **Putting Won or Declined in the stage list.** They are outcomes. Use the Close Ask window to end an ask.
- **Expecting a renamed stage to rename asks.** Asks already in the old name show in **Not in Your Stage List** until someone moves them.
- **Choosing two donors, or none.** An ask needs exactly one: **Donor Contact** for a person, or **Donor Account** for an organization or household. This is checked when the ask is created or its donor is changed.
- **Linking another donor's gift.** The **Link a Gift or Commitment Already Entered** choice refuses a gift or commitment that belongs to a different donor.
- **Expecting the ask's Next Ask Date to remind anyone while other asks are open.** The reminder comes from the donor's own Next Ask Date, which the earliest open ask's **Target Date** sets. The ask's Next Ask Date reaches the donor only when the ask closing was the donor's last open ask (see [Ask cadence](ask-cadence.md#asks-set-the-next-ask-date)).
- **Expecting private asks without the Setup step.** Until **Ask** is set to **Private** in Sharing Settings, everyone sees every ask.
## Other Things Worth Knowing

- **Deleting a donor** keeps the ask, with no donor, and it can still be closed.
- **Erase a Person** clears **Next Step** on their asks and turns open ones into **Withdrawn**. The asks are kept, like gifts.
- **To reopen an ask,** choose **Reopen Ask** on its card in **Recently Closed** or at the top of the ask's page (any age) and confirm, or edit it and set **Outcome** back to **Open**. **Closed Date** clears. A linked gift or pledge stays linked; remove the link by editing the ask if it no longer applies.

## What This Does Not Do Yet

- **An ask's Next Ask Date changed after the ask closed** is not carried to the donor. Only the date set as the ask closes is. The donor's Next Ask Date drives the reminder and the **Who Is Due for an Ask** list ([Ask cadence](ask-cadence.md)).
