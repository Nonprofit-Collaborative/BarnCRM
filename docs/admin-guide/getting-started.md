# Getting Started

## What It Does

Getting Started is the guided path from "I just installed BarnCRM" to "we are working with real
records", in under thirty minutes, without opening Salesforce Setup and without reading anything
else. It asks its questions one step at a time, in the order that makes each answer easy, and it
remembers where you got to. Close the browser in the middle of step four and come back tomorrow:
Getting Started opens on step four.

BarnCRM Core on its own has five steps: **Turn On BarnCRM**, **Households**, **Access**,
**Organization** and **Bring In Data**. When the **Fundraising** module is installed as well, it
adds a step for the default fund and appeal, the receipt details on the Organization step, and a
first gift on Bring In Data, which makes six steps. This page numbers the steps as they appear
with Fundraising installed and marks what comes from Fundraising. Without Fundraising, the steps
after step two move up by one.

Nothing it asks is permanent. Every answer is a setting you can change later on the BarnCRM
Settings page, and you can walk through Getting Started again whenever your organization
changes.

## How to Turn It On

There is nothing to turn on. Getting Started is on the BarnCRM home page until you finish it.

1. Click the app launcher (the grid of dots at the top left of Salesforce).
2. Type `BarnCRM` and choose **BarnCRM Console**.
3. The home page opens on Getting Started, at the first step you have not finished.

The **Getting Started** card lists every step at once, with how many are done ("3 of 6 steps
done") under the title. Each step has a progress ring (a check mark when it is done, a warning
mark when you skipped it) and a **Done**, **Skipped** or **To Do** badge. The open step expands in
place under its name; click any other step's name to open that one instead. An open step has
**Skip for Now**, then **Next** (**Finish** on the last step), and a **Where This Lives in
Settings** link to the settings section its answers live in. Step one has no **Skip for
Now**, and no **Next** until **Turn On BarnCRM** is done, because nothing runs until it is
done: its own **Turn On BarnCRM** button finishes it.

When every step is done, Getting Started collapses to a small **Getting Started Complete** tile
that shows how many steps you finished. **Reopen Getting Started** is the tile's only button, so
the steps are always one click away, and it opens straight back on the first step rather than on
the completion screen. The reopened list has a **Start Over** link under the steps. It asks first:
"Clear every step's Done and Skipped mark? Your settings stay as they are." Confirm, and the list
starts again from the first step with every saved setting still in place.

A step that fills in a setting says "This step is marked done as soon as you save an answer."
under its questions; a step you finish yourself is marked done when you click **Next**.

On a phone or other narrow screen, where the home page's columns stack, the **Getting Started**
card shows at the top of the page while setup is unfinished, so it is the first thing an
administrator sees. Once setup is finished, the **Getting Started Complete** tile shows in its
usual place at the bottom. The home page holds the card twice for this (a **Placement** of
**Top** and of **Side**); if you rearrange the page in App Builder, keep both, or remove both.

You need the **Manage BarnCRM Settings** permission to change anything in Getting Started.
Everyone else sees the same steps, reads the same explanations, and cannot save. If you can read
but not save, Getting Started says so at the top and names the permission you are missing. Ask
whoever installed BarnCRM to add you to the **BarnCRM Admin** role on the Access page.

Three things sit outside Getting Started, because Salesforce does not let an app do them:

- **Allowing BarnCRM to save its settings** in a package install. Step one checks it and, when
  Salesforce refuses, links you to the one Setup page that allows it.
- **Creating a Salesforce user** who has never signed in. The Access step links you to the Setup
  page that does it, then you come back and give the new person a role.
- **Installing another BarnCRM module.** The [Module Manager](module-manager.md) opens
  Salesforce's installer for a module in a new tab. You click through Salesforce's install
  screens yourself: BarnCRM never installs anything for you.

## A Five-Minute Walkthrough, and Then the Six Steps

Maria has just installed BarnCRM Core and the Fundraising module in her organization's Salesforce
org. That org has Person Accounts turned on, which matters in step two and nowhere else. She has
half an hour before her next meeting.

### Before You Start

Have these to hand. Every one of them is optional, and every one of them is faster to have ready
than to go and find:

- Your organization's legal name as it appears on your official filings.
- Your mailing address as you want it printed.
- With Fundraising: your tax identification number (in the United States, your EIN).
- With Fundraising: your logo, as a PNG or JPG file.
- With Fundraising: a scan of the signature that goes on receipt letters, if you use one.

### Step 1: Turn On BarnCRM

**On a new install, BarnCRM's automation does nothing until this step is finished.** Every Core
switch starts off, so its automation is held: no household is created for a new contact, no
address is copied, no reciprocal relationship is made, no primary affiliation is set and no
preferred email is filled in. Finish this step before you add or import people. See
[BarnCRM Settings, Getting Started and Automation](barncrm-settings.md#getting-started-and-automation)
for what is caught up afterwards.

When the step opens, BarnCRM first tries one test save of its settings, which takes a few
seconds ("Checking that Salesforce accepts BarnCRM's settings saves."). In a package install,
Salesforce refuses that save until one Setup switch is on. If it does, the step shows **Turn On
One Setting in Setup**: "Salesforce did not accept a test save of BarnCRM's settings, so no
setting can be saved yet. In Setup, open Apex Settings, turn on Deploy Metadata from
Non-Certified Package Versions via Apex, and save. Then come back here and click Check Again."
Click **Open in Setup** (a new tab), turn the switch on, save, come back and click **Check
Again**. **Turn On BarnCRM** stays greyed out until the check passes. A save that is still running
when the check stops waiting does not hold you up.

Then the step asks two things:

1. **Show Nonprofit Modules**: ticked, the modules made for nonprofits (Fundraising, Volunteers,
   Programs and the rest) are listed on Home and in the Module Manager even before they are
   installed. Unticked, only the modules every organization can use are listed, plus any module
   that is already installed. Nothing is installed or removed either way, and you can change it
   later in the [Module Manager](module-manager.md). This one choice decides which modules
   BarnCRM offers (the two editions are described in the [Overview](../overview.md#two-editions)).
2. **What should BarnCRM turn on?**: Core's three tools and five feature groups, each by name
   with a help icon, all ticked. Untick what you do not want yet. Under the list: "You can turn
   each one on or off later in BarnCRM Settings." **Household Upkeep** cannot be ticked while NPSP
   households are in use, and its line says why.

Click **Turn On BarnCRM**. What you left ticked is turned on fully: its settings and its
automations. Starting also gives the account tab to everyone holding a BarnCRM role, within a few
minutes, schedules the nightly run if it is not already scheduled, puts **Log a Call**, **New
Task** and **New Event** on the BarnCRM page layouts installed now, and takes BarnCRM's
permissions off every profile but System Administrator (see
[Installing BarnCRM](installing.md)). What you unticked stays off, and you can turn it on later in
its own section (see [BarnCRM Settings, Turn On Switches](barncrm-settings.md#turn-on-switches)).
Starting with every feature unticked still finishes the step.

**What Maria sees:** the check passes in a moment, **Show Nonprofit Modules** ticked, and eight
features ticked. She clicks **Turn On BarnCRM**, and Getting Started moves to step two.

**What she decides:** whether to see the nonprofit modules, and whether any feature waits.

### Step 2: Households

The step starts with one sentence saying what BarnCRM found in your org:

- **"Your org uses Person Accounts, so BarnCRM tracks household membership with one record per
  person and everything you have keeps working."** This is Maria's case. A person stored as an
  account needs a membership record, so BarnCRM chose the flexible way of belonging when it was
  installed, unless an administrator had already chosen a way of belonging, which is never
  overwritten.
- **"NPSP is installed in this org, so BarnCRM builds its own households and leaves NPSP's
  alone."**
- **"This looks like a fresh org with no other household model and no Person Accounts, so BarnCRM
  runs on its own."**

Nothing to confirm: BarnCRM proposes the way of belonging only while nobody has chosen one, and
you can change it later in **How people belong to a household** on the People and Households page
of BarnCRM Settings (see [Households](households.md)). In an org with Salesforce Nonprofit Cloud,
see [Nonprofit Cloud households](nonprofit-cloud-households.md).

If the org also runs DLRS or Rollup Helper, the step shows one line per tool under that sentence,
for example "This org also runs DLRS (Declarative Lookup Rollup Summaries). It is a separate rollup
tool; BarnCRM does not manage its rollups." It changes nothing in either tool. See
[DLRS and Rollup Helper in the Same Org](rollups.md#dlrs-and-rollup-helper-in-the-same-org).

Under it, the household naming settings open inside the step, with the live preview. Choose the
pattern for the household name, the formal greeting, and the informal greeting, and watch five
sample households, which ship with the product, change as you type. Click **Save**, and the step
completes itself.

**What Maria sees:** the sentence about Person Accounts, then `The Smith Family`, `Mr. and Mrs.
John Smith`, `John and Jane`. She tries `Smith Household` in the name box, sees it in the
preview, decides she prefers the default, and saves.

**What she decides:** whether her households are a Family or a Household. That is genuinely the
whole decision.

### Step 3: Pick Your Default Fund and Appeal (Fundraising)

This step comes with the **Fundraising** module, which is a separate package. Without Fundraising
the step is not there at all, and Getting Started goes straight from Households to Access.

You get two pickers: the fund a gift belongs to when nobody says otherwise (usually your general
operating fund) and the appeal it is credited to (usually a general or unsolicited appeal).
Choose them and click **Save**. The pickers only offer real funds and appeals, and anything else
is refused, so a default can never point at the wrong kind of record. If you install Fundraising
after finishing setup, this step appears as **To Do** the next time you open the home page.

A new org already has an **Uncategorized** fund, created at install and set as the default, so
the fund picker opens with **Uncategorized** chosen and the step counts as done once you reach it.
Gifts nobody designates wait there until someone picks their fund. Change it only if every
undesignated gift really belongs to one fund. If the org already had funds or a default when
Fundraising was installed, nothing is chosen for you.

**What Maria sees:** her Uncategorized fund, already chosen, and her Unsolicited appeal in the
pickers. She picks the appeal and clicks **Save**.

**What she decides:** where a gift goes when nobody says.

### Step 4: Access

Pick one person, pick a role, and click **Give Access**. The step confirms with "Access given. Add
another person, or continue.", and the person box clears so you can do the next one. Give access
to as many colleagues as you like, one at a time. The roles are:

| Role | Who it is for |
|---|---|
| BarnCRM Admin | Maria: everything, including settings |
| Fundraising Staff (comes with Fundraising) | David: gifts, donors, receipts |
| Team Member | Priya: day to day work with people and households, plus each installed module's staff access, such as programs, shifts and hours |
| Read Only | Tom and Jen: see everything, change nothing |

A role brings BarnCRM's own access. Access to accounts, contacts and reports comes from your org's
profiles and permission sets, so the step then checks the person you chose: either nothing is
missing, or it lists what they still lack and the Setup steps that give it, with a **Check Again**
button for when you are done. See
[BarnCRM tells you what is missing](access.md#barncrm-tells-you-what-is-missing).

The person has to exist as a Salesforce user first. If someone is missing from the list, click
**Create a User in Setup**, create them there, come back, and refresh the step.

If you add people often, the step's **Set Up Automatic Access** link opens
[Automatic access](automatic-access.md): a Salesforce user access policy, created once in Setup,
that gives each new user with your staff profile a role without this step.

**What Maria sees:** her four colleagues in the picker. She gives David the Fundraising Staff role
and Tom the Read Only role, then clicks **Next**.

**What she decides:** who gets to change settings. Give that to as few people as the work allows:
settings change how the whole org behaves.

### Step 5: Organization

This is the form the "before you start" list was for. Core asks for two things:

- **Legal name**, exactly as on your official filings, not your nickname.
- **Organization Address**, as you want it printed, in one block laid out like a Salesforce
  address: **Street**, **Street 2**, then **City**, **State** and **Zip Code** on one row, then
  **Country**. You can leave the whole address blank. Once you fill in any part, **Street**,
  **City**, **State** and **Zip Code** are required and are marked as required; **Street 2** and
  **Country** are optional. If a required part is missing when you click **Save**, the step tells
  you which and saves nothing.

With the Fundraising module installed, the same form also asks for what your receipts print:

- **Tax identification number** (EIN in the United States).
- **Logo**: under **Logo**, click **Upload Files** and choose the file. The logo appears under the
  button once it has uploaded, so you can see what your receipts will carry.
- **Signature image**: the same, for the scanned signature on receipt letters.
- **Signer name and title**, for example `Ana Ruiz` and `Executive Director`.

Click **Save**. The step completes when the legal name is filled in, because that is the one a
letter (or, with Fundraising, a receipt) cannot be printed without.

Two things to know about the uploaded files. They are stored as Salesforce files owned by whoever
uploads them, and they are attached to that person's user record, because Salesforce requires an
uploaded file to be attached to a record and there is no better record to attach a logo to. Two
consequences: keep the person who uploads the logo as an active user, and if the logo needs to
change, upload the new one rather than editing the old file.

**What Maria sees:** five boxes, two upload buttons, and the logo and signature themselves once
they are uploaded. The tax identification number box says what one looks like (`12-3456789`) and
tells her to leave it blank outside the United States.

**What she decides:** which name is the legal one. If you have a "doing business as" name, the
legal name goes here and your everyday name goes on the letter text later.

### Step 6: Bring In Data

Two buttons, and you may use either, both, or neither:

- **Load the Sample Data** opens the **Sample Data** tab, where one action puts about two hundred
  realistic households, people, and organizations in your org so you can practise on something
  that is not your real data. You can remove it again from the same tab
  ([Sample Data](sample-data.md)).
- **Open Super Importer** opens Super Importer, where you upload your file, map your columns, run
  a preview, and see what would happen before anything is created.

If Super Importer is not in your org yet, the step says so rather than sending you to a page that
does not exist. Then add one person and check that their household was made.

With the Fundraising module installed, the step also has **Enter Your First Gift**, which opens
the Fundraising module's own gift entry screen: enter one gift, save it, and you have proved the
whole chain works, from donor to household to gift. Come back to the home page afterwards.

Click **Finish**. Getting Started shows the completion screen: a **You Are Ready** heading with a
check illustration, every step with its status, and how long setup took, measured from the first
change you made.

**What Maria sees:** both buttons. She loads the sample data, because her real export is still
being cleaned up, enters one gift, and clicks **Finish**: **You Are Ready**, her six steps, and
"Time taken: 21 minutes". **Reopen Getting Started** walks the steps again with her answers
intact, and **Start Over** in the reopened list (after its confirmation) forgets the progress it
recorded. Neither of them empties a setting: a step whose answer is already saved stays finished,
because it is.

## Common Mistakes

- **Adding or importing people before Turn On BarnCRM.** Nothing runs until step one is finished:
  only households are caught up afterwards. Finish step one first.
- **Treating Skip for Now as done.** Skipping moves you on without marking the step finished, on
  purpose. A skipped step shows a **Skipped** badge, not **Done**, and the next time you open the
  home page Getting Started opens on it again. Step one, **Turn On BarnCRM**, has no **Skip for
  Now**, because nothing runs until it is done.
- **Changing the way of belonging after an import.** Changing **How people belong to a household**
  later is allowed and is a real change: it changes how household membership is tracked from that
  point on. Read the note on the People and Households page first, and do it before you import,
  not after.
- **Uploading the logo from a colleague's login, then deactivating them.** The file belongs to the
  person who uploaded it. Upload the logo and the signature from an account that will stay active,
  ideally the administrator's.
- **Putting the everyday name in the legal name box.** Letters (and, with Fundraising, receipts)
  have to carry the name your official filings carry. If they differ, the legal name goes in the
  Organization step.
- **Expecting Getting Started to install a module.** No app can install another package for you.
  The [Module Manager](module-manager.md) opens Salesforce's installer in a new tab, where you
  click through the install yourself. A module's steps (Fundraising's, for example) appear once
  the install has finished and you reload the home page.
- **Re-running setup to fix one thing.** You do not have to. Every answer is on the BarnCRM
  Settings page, grouped by section, with a search box. Reopen Getting Started when something big
  changes, such as a new fiscal year or a merger, not to correct a typo.
