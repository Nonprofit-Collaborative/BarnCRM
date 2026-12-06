# Fundraising Settings

## What It Does

**Fundraising Settings** is one page for the Fundraising module's setup tools. Each tool is a
section of the page, one tab each:

- **Receipts and Letters**: the receipt letter templates, the receipts issued, and year end
  statements (see [Receipts](receipts.md)).
- **Donor Levels and Scores**: your giving ladder and the donor scores (see
  [Donor Levels](donor-levels.md) and [Donor Scoring](donor-scoring.md)).
- **Stewardship Plans**: the plan templates and their steps (see
  [Stewardship Plans](stewardship-plans.md)).
- **Accounting Periods**: the periods your books are closed through (see
  [Posting and Closed Periods](posting-and-closed-periods.md)).
- **Connections**: the tools that connect gifts to other systems, each shown only where it
  applies:
  - **Opportunity Sync**, only in an org with Opportunities (see
    [Opportunity Sync](opportunity-mirror.md));
  - **Campaign Sync**, only in an org with Campaigns (see [Campaign Sync](campaign-sync.md));
  - **Gift Transaction Sync**, only in an org with the Nonprofit Cloud gift objects (see
    [Gift Transaction Sync](gift-transaction-mirror.md));
  - **Accounting Export**, in every org (see [Accounting Export](accounting-export.md)).

A section loads only when you first open it, so the page opens quickly.

The settings themselves (switches, defaults and choices) stay on the **Fundraising** page of
BarnCRM Settings. This page holds the tools that list and edit records.

## Who Sees What

Each section shows only to someone the tool lets in, and each tool checks again on the server:

| Section | Who sees it |
| --- | --- |
| Receipts and Letters | Anyone who can read receipts (the Fundraising permission sets). Editing templates and running statements need **Manage BarnCRM Settings**. |
| Donor Levels and Scores | **Manage BarnCRM Settings** and read access to donor levels. |
| Stewardship Plans | **Manage BarnCRM Settings** and read access to stewardship plan templates. |
| Accounting Periods | **Manage BarnCRM Settings**. |
| Opportunity Sync | The **Salesforce Records Sync** permission set, in an org with Opportunities. |
| Campaign Sync | The **Salesforce Records Sync** permission set, in an org with Campaigns. |
| Gift Transaction Sync | The **Salesforce Records Sync** permission set, in an org with the Nonprofit Cloud gift objects. |
| Accounting Export | The **Accounting Export** permission set. |

**Connections** shows when at least one of its tools does. Someone who may open no section sees a
short note saying so.

## How to Open It

Any of these opens the same page:

- **BarnCRM Settings**, **Fundraising**, **Open Fundraising Settings**.
- **Fundraising Settings** in the **BarnCRM Fundraising** app's menu, and in the **BarnCRM Admin
  Console**.
- A tile under **Fundraising Setup** on Fundraising Home. Each tile opens its own section.
- The App Launcher: search for `Fundraising Settings`.

A link can open a given section with the page state `c__panel` set to `receipts`, `donorLevels`,
`stewardship`, `accountingPeriods` or `connections`.

## How to Turn It On

Nothing to turn on. The page comes with the Fundraising module, and the **Fundraising Admin**,
**Fundraising Staff Access**, **Fundraising Read Only**, **Salesforce Records Sync** and
**Accounting Export** permission sets show its tab.

## A Five-Minute Walkthrough

1. As an administrator, open **BarnCRM Settings**, **Fundraising**, **Open Fundraising
   Settings**. The page opens on **Receipts and Letters**.
2. Open **Donor Levels and Scores**: your ladder shows.
3. Open **Accounting Periods**: the date the books are closed through shows.
4. Open **Connections**: **Accounting Export** shows, with the record syncs that apply in your
   org.
5. Go to Fundraising Home and click the **Stewardship Plans** tile under **Fundraising Setup**:
   Fundraising Settings opens on **Stewardship Plans**.

## Common Mistakes

- **Looking for a sync tool that is not there.** A sync shows only where its Salesforce object
  exists and only to someone with **Salesforce Records Sync**.
- **Looking here for a switch.** Switches and defaults are on the **Fundraising** page of BarnCRM
  Settings.
- **Looking here for thank-you rules or pledge reminder steps.** They are on the **Thank-Yous
  and Reminders** page.
