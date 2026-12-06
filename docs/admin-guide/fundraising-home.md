# Fundraising Home

## What It Does

**Fundraising Home** is the first tab of the **BarnCRM Fundraising** app. It answers "what needs
me today" in one look, so a fundraiser starts on one page rather than a menu of tabs:

- Five figures, each a link to the list behind it:
  - **Gifts** with **To acknowledge**: received gifts waiting for a thank you. Opens the
    **Thank-Yous and Reminders** page.
  - **Scheduled Payments** with **Overdue**: scheduled payments past due. Opens the Scheduled
    Payments list view **Overdue**.
  - **My Asks Due This Month**: your own open asks whose Target Date falls this month. Opens the
    Asks list view of the same name.
  - **Gift Batches** with **Open**: batches still being keyed. Opens the list view **Open
    Batches**.
  - **Stewardship Plans** with **Running**: plans still under way. Opens the list view
    **Running Plans**.
- **Enter a Gift**, which opens Quick Gift Entry.
- **Fundraising Setup**: a tile for each section of [Fundraising Settings](fundraising-settings.md)
  you may open (**Donor Levels and Scores**, **Stewardship Plans**, **Receipts and Letters**).
  Each tile opens Fundraising Settings at its own section.
- **More**: a tile for each list not in the app's menu: **Asks**, **Scheduled Payments**,
  **Funds**, **Appeals**, **Tributes**, **Donor Segments**, **Recurring Donor Health** and
  **Dashboards**. Each opens its list or page, and each is in the App Launcher.
- **Record Your First Gift**: until the org has a gift, a first-run panel replaces the empty
  figures with two actions, **Enter a Gift** and **Import a File** (the Import tab, for a file of
  past gifts). It goes away by itself once the first gift is saved. The **Enter a Gift** button
  in the page header shows only after that, so the page never offers it twice.
- Two report charts: **Giving by Month** and **Open Asks by Stage**. A short note under the page
  says the charts fill in as gifts and asks are saved, because a Salesforce report chart with
  nothing to draw can only say "No chart data".

The page uses the same header as the other BarnCRM tool pages: a title, a one-line purpose and the
page's actions on the right.

Each figure's name is the object's own label and its status word is the picklist value's label,
so a renamed object or status shows its new name here with nothing else to change. The asks
figure is named by its list view. A badge turns to its color only when its count is above zero.
A figure counts at most 2,000 records and shows "2,000+" past that.

Each figure, tile and button shows only to someone who can read the records behind it:
**Enter a Gift** needs create access to gifts, the **Donor Levels and Scores** and **Stewardship
Plans** tiles need the **Manage BarnCRM Settings** permission, and the **Receipts and Letters**
tile needs read access to receipts. A **More** tile needs read access to
its object (gifts, for Donor Segments and Recurring Donor Health). The first-run panel shows only
to someone who can create gifts, and **Import a File** only to someone who can create import
batches.

## How to Turn It On

Nothing to turn on. The page and its tab come with the Fundraising module, and the **Fundraising Admin**,
**Fundraising Staff Access** and **Fundraising Read Only** permission sets show the tab.

## The App's Menu

The app opens on **Fundraising Home**, and its menu has fourteen tabs: **Fundraising
Home**, **Quick Gift Entry**, **Contacts**, **Households**, **Organizations**, **Gifts**,
**Commitments**, **Ask Pipeline**, **Gift Batches**, **Receipts**, **Stewardship Plans**,
**Thank-Yous and Reminders**, **Reports** and **Fundraising Settings**. The setup sections are
also tiles under **Fundraising Setup** and the other lists are tiles under **More**; all of them are in the App Launcher. Anyone can add one to
their own menu with the pencil icon at the end of the navigation bar.

## The Charts

The charts are standard Salesforce report charts placed on the page, drawn by Salesforce in its
own colors, theme and dark mode. They read packaged reports in the **BarnCRM Fundraising** report
folder:

- **Giving by Month**: received gifts in each of the last twelve months (the same report the
  Fundraising dashboard uses).
- **Open Asks by Stage**: open asks by stage, with the amount asked. It uses the **Asks** report
  type, which ships with the module.

A chart shows to anyone who may run reports and read the records. It refreshes about once a day,
or at once with its refresh button. Every report reads BarnCRM's own objects only.

The **BarnCRM Admin** report folder holds **Errors Logged by Day**: the Error Log entries of
severity Error or Critical in the last 30 days. The BarnCRM home page's **Needs Attention** card
links to it while there are new errors.

## Changing the Page

The page is an ordinary Lightning page. In the App Builder an administrator can move the
charts, remove one, or add another report chart (Edit Page, then drag **Report Chart** onto a
region and pick a report). The figures and setup tiles are one component, **Fundraising Home**.

## A Five-Minute Walkthrough

1. Open **BarnCRM Fundraising**. It opens on **Fundraising Home**.
2. Read the five figures. Click **Scheduled Payments** with **Overdue**: the Overdue list view opens.
3. Go back and click **Enter a Gift**: Quick Gift Entry opens.
4. As an administrator, click **Donor Levels and Scores** under **Fundraising Setup**: Fundraising
   Settings opens on that section.
5. Under **More**, click **Funds**: the Funds list opens.
6. Scroll to the charts and click one to open its report.

## Common Mistakes

- **Expecting each setup tool in the menu.** They are sections of **Fundraising Settings**, which
  is in the menu, and tiles under **Fundraising Setup**.
- **Looking for Funds or Appeals in the menu.** They are tiles under **More**, and in the App
  Launcher.
- **A chart says it has no data.** The person may lack the Run Reports permission or read access
  to the records; the Fundraising permission sets give the second, a profile or role gives the first.

## What This Does Not Do Yet

- The figures do not refresh on their own; reload the page.
