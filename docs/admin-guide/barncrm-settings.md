# BarnCRM Settings

## What It Does

BarnCRM Settings is the one page where
everything about how BarnCRM behaves is changed: how households are named, which
automations run, who has access, and how this org fits alongside anything you already had.
Settings are grouped into sections on the left, and on each section's page into boxes, each
with its own heading (see "Sections and their boxes" below). The section list is grouped under
short headings (Organization, People, Data, Fundraising, Programs, System), and each section
has its own icon. Every setting has a plain-language description: click the info icon under
the setting to read it, and **Learn More** beside the icon opens this guide's page for it in a
new tab. There is a search box for when you remember the word but not the section.

Every setting applies to the whole organization, never to one person.

You never need Salesforce Setup for a normal day. When something genuinely can only be
done in Setup, the setup checklist on the Hub home page sends you there with instructions,
and the section of this page that depends on it says so at the top (see "When a section
needs a change in Setup" below).

No module has a settings tab of its own: a module's settings are a section of this page, for
example **Rollups** and **Volunteers**. The **Rollups** section holds **Default rollup
mode**, **When instant totals are calculated**, **Time of the nightly run**, **Night of the
full recalculation** and **Hours between large record runs**. Saving a new
**Time of the nightly run** moves the scheduled nightly rollup run at once (see
[Rollups](rollups.md#how-the-nightly-run-works)).

The footer of the page has a **Report a Problem or Give Feedback** link. It opens the
BarnCRM support page on GitHub in a new tab.

## How to Turn It On

There is nothing to turn on, but there is one permission to give out.

1. Open the **BarnCRM Admin Console** app and click the **BarnCRM Settings** tab.
2. If you can change values, you already have the **Manage BarnCRM Settings**
   permission. If you see a notice at the top of the page saying you can read but not
   change settings, you do not.
3. To give someone the permission, add them to the **BarnCRM Admin** role on the Access
   page. That role carries Manage BarnCRM Settings. Staff and read-only roles do not, on
   purpose: settings change how the whole org behaves.

Everyone can open the page and read it. That is deliberate: David should be able to see
how greetings are configured before he asks Maria to change them.

## First-Run Setup

Until BarnCRM's first-run setup is finished, the BarnCRM home page and this page both show
the same setup window in front of everything else. An administrator cannot close it without
finishing; anyone else can close it (see below).

**On a new install, BarnCRM's automation does nothing until first-run setup is finished.**
Every Core switch starts off, so its automation is held: no household is created for a new
contact, no address is copied, no reciprocal relationship is made, no primary affiliation is
set and no preferred email is filled in. Households are caught up automatically: each time
**Turn on households** is ticked (in first-run setup or on **People and Households**), BarnCRM gives a
household to every person added while it was off, in the background, usually within a few
minutes, exactly as it would have when they were saved. That includes people stored as
accounts (Person Accounts) when your org uses the flexible way of belonging to a household:
each gets a household of their own and is its primary member. In the simple way a person
stored as an account is given no household, on save or in the catch-up. A person who already
belongs to a household is left in it, and nobody is caught up while **Create households
automatically** is off. The other four features are not caught up: records added or imported before
Addresses, Relationships, Affiliations or Preferred Email is on are not processed when it is
turned on, so finish first-run setup before you add or import people.

- **Someone with the BarnCRM Admin role** (Manage BarnCRM Settings) sees two questions:
  1. **Which edition**: two cards, **Standard Edition** and **Nonprofit Edition**, each with an
     icon and one line (see [Editions](editions.md)). Click a card, or use the arrow keys.
     This is the only place the edition is asked; the Setup Assistant's first step shows the
     same answer and is marked **Done** as soon as you finish.
  2. **What to turn on**: **Turn on all the default core features** (every feature on, the
     usual choice), with the features listed under it by name, one plain line each, or **Let
     me choose features**, which lists the same features, all ticked, each with a help icon.
     Untick what you do not want yet. Under the choice the window says: "You can turn each one
     on or off later in BarnCRM Settings."

  The window is a standard Salesforce dialog: focus stays inside it, and neither Escape nor
  its close button closes it (the close button is shown greyed out). Click **Finish Setup**.
  What you left ticked is turned on fully: its settings and its automations. Finishing also
  gives the account tab (see "Account Tabs" below) to everyone holding a BarnCRM role, within
  a few minutes, and schedules the nightly run if it is not already scheduled. Its
  last step, **Add the standard activity actions to BarnCRM layouts**, puts **Log a Call**,
  **New Task** and **New Event** on the BarnCRM page layouts installed now, within a minute or
  two (a package cannot ship them; see [Org Checkup](health-check.md) for layouts added
  later). With a package install it needs **Deploy Metadata from Non-Certified Package Versions
  via Apex** on in Setup; if Salesforce refuses, the Error Log says so and setup still
  finishes. What you unticked stays off, and you can turn it on later in its own section (see
  "Turn On Switches" below).
  You land on **General** in BarnCRM Settings, and the setup window never shows again on
  either page. No module is installed by first-run setup: install modules later from the
  **Modules** section.
- **Anyone else** sees "An administrator needs to finish setting up BarnCRM." and a **Close**
  button. **Close**, the close button or Escape closes the window, and it shows again the next
  time they open either page, until an administrator finishes.

The window shows only while no edition is saved. If someone saves the edition in Salesforce
Setup first, the window does not show, and every switch stays off until you tick it in its
section. Finishing with every feature unticked still finishes setup: the window does not come
back.

If BarnCRM was deployed from its source rather than installed as a package, the deploy script
runs the same install steps once Core is in, so a fresh org gets first-run setup exactly as
above. An org that has already saved BarnCRM Settings or holds a household is treated as an
upgrade: nothing you chose changes. To run the steps by hand, run
`CorePostInstall.runAsSourceDeploy();` as anonymous Apex (it is safe to run again).

## Turn On Switches

Core's three tools and five feature groups come with BarnCRM Core. Each has its own **Turn
on** checkbox, an ordinary setting in the section it belongs to. On a new install every switch
is off until you tick it, in first-run setup or here, and you can untick it again at any time.

While a switch is off, its other rows in this page are hidden (a box left empty disappears), its
automations do not run, and a tool's pages say the tool is off and that an administrator can
turn it on in BarnCRM Settings. Ticking it shows its settings and starts its automations.
Unticking it stops them again: the Automation page switches its automations off, as ticking
switched them on. Nothing is deleted: records, saved values and permission sets stay as they
are, and ticking it again brings everything back.

| Switch | Section | What it covers | Hidden or stopped while off |
|---|---|---|---|
| **Turn on Data Manager** | Import | Data Manager, Super Importer, Record Finder and Bulk Editor | Those four pages say the tool is off, and the Import section's other rows are hidden |
| **Turn on Duplicate Manager** | Duplicate Manager | Duplicate suggestions, review and matching logic | The Duplicate Manager page says it is off, and the section's other rows are hidden |
| **Turn on Governance Hub** | Governance Hub | Boards, policies, compliance, agreements and the data protection log | Its automations, its settings rows, and its place in the module list and access syncs. Ticking it runs its setup: its templates, and its permission sets for you and BarnCRM's roles |
| **Turn on households** | People and Households | Creating, naming and tidying households | Its three automations and the household naming and tidy-up rows |
| **Turn on addresses** | Addresses | Address capture, the primary address, and the addresses of deleted records | Its five automations, the Addresses section and the Addresses card on every record page that shows it |
| **Turn on relationships** | People and Households | Keeping both sides of a relationship in step | Its automation, the Relationships box on People and Households, the Relationships card on a person's Connections tab, the Relationships tile on the Sample Data card, the Relationship types list in Custom Metadata, and import mappings that load relationships (in Data Manager and the Import wizard; kept, and listed again when it is turned back on) |
| **Turn on affiliations** | People and Households | The primary affiliation | Its automation and the Affiliations card on every record page that shows it |
| **Turn on preferred email** | People and Households | Copying the preferred email into the standard email and the preferred phone into the standard phone | Its three automations |

**Turn on households** cannot be saved on while NPSP households are in use: the save says why
(see [Households](households.md)).

Rules that enforce data (relationship, affiliation and rollup definition checks) belong to no
switch and always run. While a switch is on, the Automation section still lets you pause any
single automation for fine-grained control.

**Which tabs people see.** Each tab comes with the role or extra permission that opens it, so
no job gives or takes tabs. Every BarnCRM role (Admin, Staff and Read Only) shows the BarnCRM
app and the Households tab, and BarnCRM Admin also shows BarnCRM Admin Console. BarnCRM Admin
shows Data Manager, Super Importer, Record Finder, Bulk Editor and Duplicate Manager; Record Finder and
Export shows Data Manager and Record Finder; Bulk Editor and Bulk Delete show Data Manager,
Record Finder and Bulk Editor; Duplicate Manager and Metadata Admin show Duplicate Manager. A
tool's tab shows while the tool is off; its page then says so.

### Account Tabs

**Account tabs**, on **General**, chooses which tab people with a BarnCRM role see for
organizations. The **Households** tab comes with every BarnCRM role whatever you choose.

| Choice | Tabs shown |
|---|---|
| **Organizations Tab** (the default) | **Organizations** |
| **Accounts Tab (Standard)** | Salesforce's own **Accounts** tab, instead of Organizations. Its list view menu already holds **Households**, **My Households**, **Organizations** and **My Organizations** |
| **Both: Organizations and Accounts Tabs** | Both |

**BarnCRM Auto: Organizations Tab** and **BarnCRM Auto: Accounts Tab** each show one tab, and
BarnCRM gives the chosen ones to everyone with a BarnCRM Admin, Staff or Read Only role within
a few minutes of saving (and takes the others away). It does the same when a role is given or
taken on the Access page, and each night (the nightly run's **Role Access Check**, for roles
given in Setup or by user access policies). Do not assign these two sets by hand: the sync
takes them from anyone the setting does not choose. The setting only adds tabs: a person
whose profile already shows the Accounts tab keeps it whatever you choose, so to hide it, change
the profile's tab setting in Setup. The BarnCRM Console app lists the Accounts tab,
so it shows in their navigation bar for anyone who can see it.

## Modules

Modules are separate packages, not installed with Core. The **Modules** section lists the
modules your edition offers (see [Editions](editions.md)), plus any module already installed:

- A module that is not installed shows **Not installed** with **Install**, which opens
  Salesforce's installer, and **What this module does**.
- An installed module shows **Installed** and a link to its own app, where it has one.
  No module app has a Settings tab: the Rollup Builder's settings are in the **Rollups**
  section and Volunteers' in the **Volunteers** section of BarnCRM Settings; Fundraising's BarnCRM Fundraising app has no Settings tab. (Some module
  sections still show in BarnCRM Settings for now; they move to the module's app in a later
  release.)

The modules include BarnCRM Rollup Builder (both editions), and BarnCRM
Fundraising, BarnCRM Volunteers, BarnCRM Programs, BarnCRM Logic Model Builder, BarnCRM Grants and
BarnCRM Grantmaking (Scholarships and Awards) (Nonprofit Edition, all six installed together as the
BarnCRM Nonprofit package). The
Standard Edition lists no Nonprofit Edition module that is not installed. BarnCRM Rollup
Builder ships as its own package, installed from this section like the others. See the
[Module Manager](module-manager.md) for what else you can do with an installed module.

## A Five-Minute Walkthrough

Start with the sample data loaded. Steps 1 to 6 are Maria. Step 7 is David.

1. Open the app launcher, type `BarnCRM`, and choose **BarnCRM Admin Console** (or **BarnCRM Admin
   Console**). It opens on the **BarnCRM Settings** tab.
2. The console opens with the section list on the
   left and the first section showing on the right. The page name shows once, in the page
   header. The sections are listed in groups: **Organization** (General, Organization),
   **People** (People and Households, Addresses, Form Builder, Portals), **Data** (Import,
   Duplicate Manager, Rollups, Org Optimizer, Advanced Reporting), **Fundraising** (Fundraising, Receipts, Grants),
   **Programs** (Programs, Logic Model Builder, Volunteers, Events) and
   **System** (Modules, Access, Automation, Integrations, Health, Error Log). A section a
   module adds that is not in these groups is listed under **More**, before System, so Error
   Log is always last. On a phone or other narrow screen the list is replaced by a
   **Section** box at the top of the page: choose a section there, and the page moves to that
   section's first heading. Each section's settings sit in bordered boxes with a heading, such as **People** and
   **Households** on People and Households. You only see
   the ones that have something in them, and a module that is not installed adds no sections: Fundraising and
   Receipts come with the Fundraising module, Grants with the Grants module, and Fundraising also adds the receipt details to the
   Organization section, so BarnCRM Core on its own shows fewer. General starts with
   **Edition**, shown read-only: it is chosen once in first-run setup, and the
   **Change Edition** link under it is the way to change it later (see
   [Editions](editions.md)).
3. Click in the **Search settings** box and type `greeting`. Results appear as you type. If
   the search cannot run, the box says so and asks you to try again, instead of saying nothing
   matches.
   Every setting whose name, description, or section mentions greeting is listed, which
   includes the household formal and informal greeting settings.
4. Click the result **Formal greeting pattern**. The console jumps to the People and
   Households section and to the **Preview and Recompute** panel, in the **Household Names
   and Greetings** box. The three household naming
   patterns (household name, formal greeting, informal greeting) are edited only in that
   panel, not as separate rows, so the panel is where the search result takes you. The
   panel's own text explains the patterns; the household naming page of this admin guide
   gives the longer explanation.
5. Change the value in the panel. For example, put `{Salutation} {FirstName} {LastName}` in
   the formal greeting pattern, watch the preview update, then click the panel's **Save**.
   A confirmation appears saying the patterns are saved. The new value is in effect
   immediately: the next contact you add gets the new greeting, with no waiting and no
   cache to clear. The settings console's own save bar is for the other settings in
   the section, such as whether people who have died stay in the household name (see
   "Saving Your Changes" below).
6. Open the **General** section and scroll to **Recent Changes** at the bottom of the page.
   It shows on **General** only, whichever section the change was made in. Your change is the first row,
   showing the setting by the name you see on this page, the old value, the new value, your
   name, and the time. A setting with a list of choices shows each value as the choice reads
   on this page (the edition, for example, reads "Nonprofit Edition", and a record type reads by
   its label), and a setting that holds one record, such as the default fund, shows the
   record's name. If that record has been deleted or you cannot open it, the row reads "A
   record you cannot view". Nothing is ever changed silently: one row is written per setting you
   actually changed, and saving a page without changing anything writes nothing. Ticking or
   skipping a step in the setup checklist is not a settings change, so it is not listed.
7. Now sign in as David, who has the Team Member role and not Manage BarnCRM
   Settings. He opens the same tab and sees the same sections and the same values, with a
   notice across the top: "You can read these settings but not change them. Ask your
   administrator for the Manage BarnCRM Settings permission." Every control is greyed
   out and no save bar appears. He can still open every description from its info icon and
   follow every Learn More link.

## Saving Your Changes

Changes are not saved as you make them. As soon as you change a setting, a bar docks to the
bottom of the screen saying how many changes in this section are not saved yet ("2 unsaved
changes in this section"; "and 1 in other sections" is added when you changed something in
another section first), with **Discard** and **Save**. **Save** saves every changed setting,
including changes made in another section before you moved on; **Discard** puts them all
back. The bar goes away once nothing is
unsaved. While anything is unsaved, closing or reloading the browser tab asks you first;
moving to another tab inside Salesforce does not ask, so save before you leave the page.

### Where Your Settings Are Kept

Every setting is custom metadata, so you can retrieve your settings, deploy them to a sandbox
or another org, or send them in a change set like any other metadata. Each setting ships with
its default on a **Setting Definition** record; a setting you change gets a **Setting Value**
record of the same name holding your value. A setting with no Setting Value uses its default,
and so does one whose Setting Value is blank or was edited in Setup into something that is
not a valid value.

Saving sends one small metadata deployment with every setting you changed. The page says
**Saving...** while Salesforce applies it, usually a few seconds, then **Your settings are
saved.** If Salesforce refuses it, the page shows Salesforce's reason, puts back what is really
saved, and records the reason in the [Error Log](error-log.md). If it is still running after
two minutes, the page says so; refresh it in a minute to see your values. **Recent Changes**
lists a change once its deployment has finished. A package install needs one Setup switch
before saves work (see [Installing](installing.md#step-3-set-it-up)). One save that changes
settings in several sections or modules is still one deployment, and a module's own settings
page saves and reports the same way.

What BarnCRM records about its own runs (the last error digest, the last Org Checkup, the
last seasonal swap, setup progress) is not a setting: it describes this org only, is never
deployed, and is kept on BarnCRM's own job records. Who dismissed **What's New** is kept the
same way, per person. The automation pause is kept on **BarnCRM Automation Control** (see
[Automation Control](automation-control.md)).

Every panel inside a section (Edition, Features, Module Manager, Error Digest, Adopt NPSP
Households, household naming, the organization address, Sample Data, Custom Metadata,
Automation, Access and the others) says **Saves on its own** beside its heading, except the
read-only Integrations panel: what you do in it is saved by the panel itself, never
by the bar, and does not count in the bar. A panel that has a **Save** button (household
naming, the organization address) has it at the top of the panel, next to that cue. The **Integrations** section has nothing to
save, so it has no save bar.

## Sections and Their Boxes

Each section's page groups its settings into boxes. A box shows only when it has a setting
to show, so nothing is ever hidden by the grouping. A section not listed here, such as
Modules, Duplicate Manager, Automation, Access, Integrations or Health, shows one box headed
with the section's name.

| Section | Boxes, in order |
|---|---|
| General | Edition and Features; Preferences; Nightly Jobs; Tools; Limits and Retention |
| Organization | Organization Details; Organization Address; Receipt Logo and Signature; Public Site |
| People and Households | People; Households; Household Names and Greetings; Relationships |
| Addresses | Address Updates; Address Card; Seasonal Addresses |
| Fundraising | Gift Defaults; Commitments and Installments; Donor Levels and Scores; Thank-Yous and Stewardship; Accounting Periods; Gift Syncs and Exports |
| Receipts | Receipt Details; Receipt Printing; Receipt Letters and Year End Statements |
| Rollups | Rollup Processing; Rollup Builder |
| Volunteers | Hours and Shifts |
| Error Log | Error Log (the **Open Error Log** button); Error Digest |
| Import | Importing; Gift Matching on Import |

### Limits and Retention

Batch sizes, run limits and how long BarnCRM keeps its history are in one box, **Limits and
Retention**, always the last box on its section and closed until you open it. Choose its
heading to open or close it. Search finds every setting in it and opens the box for you.

The Limits and Retention box on **General** holds Core's: Records per batch in imports,
Records per batch in background jobs, the trial import's rows, the most rows Record Finder
exports, the Bulk Editor and Bulk Delete run limits, how long an import can be undone, when
import rows are deleted, and how many days to keep import and bulk job history, merge
history, Error Log entries, field history and setting change history. A module with values of
the same kind (Org Optimizer, Portals, Forms, Payments, Projects) has its own Limits and
Retention box on its section.

### Health and Error Log

Each of these tools has one home: its own tab. The **Health** section holds an **Open Org
Checkup** button that opens the **Org Checkup** tab, with the last run and a way to run it
again; every BarnCRM role has that tab. The **Error Log** section starts with an **Open Error
Log** button that opens the **Error Log** tab, shown to anyone who can read the Error Log; the
rest of the section is the Error Digest. How long entries are kept is under **General**,
**Limits and Retention**.

### Setting Names

A setting's name is a form label, so it is written in sentence case ("Create households
automatically", "Records per batch in background jobs"); the titles of sections, boxes and
panels are in Title Case. Two settings decide how many records a background job handles at a
time: **Records per batch in imports** and **Records per batch in background jobs**, both in
**General**, **Limits and Retention**. Leave both at 200, and
lower one only when a job of that kind fails with a limit error, which happens in orgs with
a lot of their own automation.

### People and Households

People and Households holds the settings for households and relationships. Duplicates
are not here: they have their own **Duplicate Manager** section, right after this one.

| Box | Settings |
|---|---|
| People | How people belong to a household; Create a household automatically; Turn on engagement score, Engagement score weights and Engagement score targets ([Engagement Score](engagement-score.md)) |
| Households | Delete a household once it is empty; Keep the households of deleted people |
| Household Names and Greetings | The **Preview and Recompute** naming panel (the three patterns); Include people who have died in names |
| Relationships | Keep both sides of relationships in step |

A link to households or relationships settings, such as a job notification or an Org Checkup
fix, opens People and Households scrolled to the **Households** or **Relationships** box. The Setup Assistant's naming step opens the
**Household Names and Greetings** box, and Org Checkup's fix for people hidden from their
households opens the **People** box.

## Your Organization's Address

The **Organization** section shows your mailing address as one **Organization Address**
block, laid out like a Salesforce address: **Street**, **Street 2**, then **City**, **State**
and **Zip Code** on one row, then **Country**. Like the household naming patterns, the block
has its own **Save Address** button, and its changes appear in **Recent Changes** on the
**General** page.

- You can leave the whole address blank.
- Once you fill in any part, **Street**, **City**, **State** and **Zip Code** are required and
  are marked as required. **Street 2** and **Country** stay optional.
- If you save with a required part missing, BarnCRM keeps what was saved before and tells you
  what is missing: "The organization address is incomplete. Add City, Zip Code, or clear every
  part of the address."

Receipts print the address as one line per part, with City, State and Zip Code together on one
line. In a letter's body, the `{{OrganizationAddress}}` token (receipts) and
`{OrganizationAddress}` token (volunteer letters) put the whole address on one line, with the
parts separated by commas.

### Record Type for Organizations

**General** always shows **Record type for organizations**, whether or not Households is
on, because import, addresses and Fundraising use organizations either way. Accounts of the record
type chosen here are your organizations: they appear on the **Organizations** tab, get the
organization parts of the record page, are matched as organizations by import, and an import
creates new organizations with it. **No record type** is offered only when your org has no
Account record type to choose (Household and person account record types do not count); then
every account without one is an organization. Where your org has one, an account saved
without a record type takes the user's default record type, so **No record type** would not
work and saving it is refused.

On install BarnCRM picks a record type you already have and saves it, so the row is never
blank:

1. A record type your accounts already use comes first.
2. Among those (or among all, when none is used), **Organization**, then **Business
   Account**, then **Business**, then **Default**, by the name in Setup; otherwise the first
   by name.
3. A household or person account record type is never offered or picked, and neither is
   BarnCRM's own **BarnCRM Organization** (below).
4. With none left, **No record type**.

**BarnCRM Organization, for an org with no record type of its own**. BarnCRM ships one
Account record type for organizations, **BarnCRM Organization**. It is active but given to
nobody, so no one is offered it and nobody's default changes, and BarnCRM never chooses it for
you. This row offers it, beside **No record type**, only while your org has no Account record
type of its own. Choose it when you want organizations to have a record type (for their own
page layout, list views and reports) and have none: save it here, then give it to everyone who
creates organizations in Setup (their profile's Record Type Settings, or a permission set of
your own). Once chosen it stays chosen, even if you later add a record type of your own, until
you change this row. Orgs that already have a record type of their own never see it offered.

Change it if the guess is wrong. Saving a person account record type or one named Household
is refused. Accounts already saved keep their record type; only which accounts count as
organizations changes. Once the save finishes, BarnCRM updates the **Is Organization** field
on every account it affects in the background, a few minutes in a large org, and on each
account as it is saved. If you later deactivate or delete the chosen record type, or add an
Account record type while **No record type** is chosen, BarnCRM picks again the same way on
its next upgrade, so check this row after one.

BarnCRM's permission sets give no Account record type, so the people who create organizations
need the chosen one from their profile or a permission set of your own. Without it, import
rejects the rows that would create an organization, sample data refuses to load, and Health
Check warns **You Cannot Use the Record Type for Organizations**, each naming the record type.

## You Never Type an Identifier

No setting asks you for a record ID, an API name or a developer name. Where a setting points
at something, you choose it:

- **A record**, such as the default fund or the default appeal with Fundraising, is chosen with a
  search box. Start typing the record's name and pick it from the list. The box shows the
  name; clearing it leaves the setting empty.
- **Record types**, such as which kinds of Opportunity become gifts with the Fundraising Opportunity Sync, are
  a list of checkboxes, one per active record type in your org, by the name you see in Setup.
  Ticking none means every record type.
- **One record type**, such as **Record type for organizations**, is a dropdown of your active
  record types by the name you see in Setup, or **No record type** when there are none.
- **A choice from a fixed list**, such as **Coexistence mode**, is a dropdown.
- **A choice from another field's values**, such as **Gift Transaction Sync paid status**, is
  a dropdown of the active values of that field in your org (here, Status on Gift Transaction),
  so you pick instead of typing. If your org no longer lists the value you saved as active, the
  dropdown still shows it and it keeps working until you choose another. In an org without the
  field (no Nonprofit Cloud), the setting is a plain text box that shows its default.

Every setting shows its default until you change it. A dropdown, a number or a text setting
that has not been saved yet shows the value BarnCRM is already using (for example **Default
rollup mode** shows **Both (recommended)** on a new org, and **Household name pattern** shows
the shipped pattern), not an empty box. Opening the page saves nothing. **Coexistence mode**
shows the mode BarnCRM detects as right for your org, and stays unconfirmed until you choose
one and save. Settings that point at a record (such as a default fund), a list of record
types, or a date have no default to show and stay empty until you choose.

A setting showing a default nobody has saved carries a **Default** badge under it. When a
section has any such setting, a banner at the top of the section says **These Are Defaults**
and that you can keep them all or change any. **Keep All Defaults** in that banner saves every
default the section shows at once, in one save, each exactly as shown and each with its own
**Recent Changes** row. It skips any setting you have already changed on the page and any
setting with no button (see below). To keep just one, click **Keep This Setting** beside its
badge: it saves exactly the
value shown, as if you had chosen it yourself, with the same permission, checks and **Recent
Changes** row, and anything choosing it by hand sets off (keeping **Coexistence mode**, for
example, confirms that mode and completes its Setup Assistant step). Changes you have not saved
yet stay on the page. A setting already saved shows no badge, and people without Manage
BarnCRM Settings see the badge and the banner but no buttons. **How people belong to a household** has no button when
BarnCRM would choose differently for your org (with Person Accounts or Nonprofit Cloud it
moves a household choice nobody made to the flexible way): the badge stays, and you choose the
way you want from the list and save.

A text setting that is blank says what the blank means, in grey in its empty box, with the
**Default** badge and no button, since there is nothing to keep:

- **Digest recipients** (Error Log) reads **Everyone with the Manage BarnCRM Settings
  permission**, which is who gets the digest while it is blank.
- The organization details on **Organization** (the legal name, the address parts, and with
  Fundraising the tax identification number and receipt details) read **Not set**: a blank detail
  is left off letters and receipts, and Fundraising will not produce a receipt without a legal
  name.
- A module's text setting with no sensible default says what BarnCRM does while it is blank, in
  a sentence starting "Blank means": Fundraising's **Thank-you from address**,
  **Receipt signer name**, **Receipt signer title**, **Receipt place of issue** and
  **Organization EIN**, and Volunteers' **Self-service profile form**. Two of them matter: with
  the EIN blank receipts print no tax identification number, and with the place of issue blank
  a receipt has no "Issued at" line, which a Canadian receipt needs: an organization in Canada
  (Company Information) cannot issue receipts until it is filled in.
  Projects' **Invoice payment return page** never shows an empty box: it shows your My Domain
  address, which is what is used while it is blank.

When Salesforce Setup's Company Information has a value BarnCRM can use, the blank setting
offers it: under **Organization legal name**, "Company Information in Salesforce Setup has
(the company name)." with **Use This Value**; above a blank **Organization Address**, the
company address with **Use This Address** (offered only when it has a street, city, state and
postal code; a second street line goes to **Street 2**). Either fills in the boxes without
saving: check them, then save. Nothing uses the Company Information value until you do.

Each setting's info icon is a button: a screen reader names it with the setting and reads the
description when it is opened, and each setting is a labelled group, so the Learn More link
beside it is read with the setting's name.

## Values That Come From Setup

A few things BarnCRM needs are already held by Salesforce Setup. BarnCRM shows them on this
page, read only, and keeps no copy that could drift from Setup. Under each one, **Open in
Setup** opens the Setup page that changes it in a new tab; after you change it there, reload
this page to see the new value.

| Section | Shown | Open in Setup opens |
|---|---|---|
| General | **Fiscal year start month**: the month your fiscal year starts. Totals for this year, last year and two years ago, and every report by fiscal year, follow it. After changing it, click **Recalculate All** on the Rollups page | Company Settings, Fiscal Year |
| Organization | **Organization name**, at the top of the section, directly above **Organization legal name** | Company Settings, Company Information |
| Organization | **Public Site**, in its own box: each active Salesforce Site with its address, or **No active Site.** Public forms, payments and webhooks all use it (see [Public Site](public-site.md)) | Sites |

BarnCRM follows the standard fiscal year: each year starts on the first day of the start month.
If your org uses a custom fiscal year, Org Checkup says so, because reports then follow your
custom periods while BarnCRM totals stay in whole years (see
[Org Checkup](health-check.md#what-health-check-looks-at)).

## When a Section Needs a Change in Setup

BarnCRM avoids Salesforce Setup wherever it can. A few features still depend on something only
Setup can change, usually because Salesforce keeps that switch for itself. When a section has
one, a short note at the top of the section says, before any setting:

- **what** to change in Setup, in one line under the heading **Needs a Change in Setup**,
- an **Open in Setup** button that opens that Setup page in a new tab, so this page stays open,
- **Show Steps**, which opens **why** BarnCRM needs it, in one sentence, and the **steps**, 2
  to 4 numbered clicks once you are on the Setup page. The steps start closed so the
  settings stay near the top.

Where BarnCRM can read the answer, a note that is already done is not shown at all. One that is
not done says **Not done yet** with a warning icon, and a **Check Again** button reads it again
once you have made the change: when the change is there, the note goes. Otherwise the note is
an instruction only, and it stays there after you make the change, because BarnCRM cannot tell.

The General note only checks whether you hold **Manage BarnCRM Metadata** (BarnCRM Admin or
BarnCRM Metadata Admin); a person who holds it sees no note. It does not check the Apex
Settings switch **Deploy Metadata from Non-Certified Package Versions via Apex**, because
Apex cannot read it. If BarnCRM is an installed package and that switch is off, a Custom
Metadata save fails and says to turn it on; see [Custom metadata](custom-metadata.md#how-to-turn-it-on).
Nothing on the note changes your org: you make the change in Setup yourself.

Salesforce has no stable link to a single object, permission set or Lightning page, so for
those the button opens the list and the first step says which one to click.

| Section | What to change in Setup | Open in Setup opens | Checked by BarnCRM |
|---|---|---|---|
| General | To save Custom Metadata entries: hold **Manage BarnCRM Metadata**, which BarnCRM Admin and **BarnCRM Metadata Admin** carry. Assign one of those sets | Permission Sets | Yes, with Check Again: the permission directly (not the Apex Settings switch) |
| Duplicate Manager | To review duplicates: keep the standard duplicate rules active. The **BarnCRM Duplicate Manager** permission is given on the Access page, under Extra Permissions, to people with a Sales Cloud or Service Cloud license | Duplicate Rules | No: the Duplicates panel shows each rule as On or Off |
| Rollups | Create the field a new rollup writes to before you build it | Object Manager (click the object, then Fields & Relationships, New) | No |
| Error Log | Allow the org to send email, or no digest is sent (Access level: All email) | Deliverability | Yes, with Check Again |
| Access | Assign a module permission set this page does not list under Extra Permissions. Fundraising permission sets, such as Fundraising Staff or Salesforce Records Sync, and Core's own extra permissions (Record Finder and Export, Bulk Editor, Bulk Delete, Erase People, Duplicate Manager, Metadata Admin) are given on the page itself; see [Erase a person](erase-a-person.md) for who should have Erase People. Creating the user is the **Create a User in Setup** link on the page itself | Permission Sets (click the set, then Manage Assignments) | No |

If the check cannot be read (for example, your Salesforce did not answer), the note shows the
instruction without Not done yet.

A module's own settings page, reached from its section here, carries its notes in the same
form at the top of that page:

| Page | What to change in Setup | Open in Setup opens | Checked by BarnCRM |
|---|---|---|---|
| Fundraising, Thank-Yous | Add and verify the shared From address | Organization-Wide Addresses | No |
| Fundraising, Thank-Yous | Allow the org to send email (Access level: All email) | Deliverability | Yes, with Check Again |
| Fundraising, Thank-Yous | Write or change the thank you wording in an email template, folder BarnCRM Thank-Yous | Classic Email Templates | No |
| Receipts | Assign **Gift Record Page** as the org default for Gift, and **Fundraising Contact Record Page** and **Fundraising Account Record Page** to the BarnCRM app | Lightning App Builder (click Edit next to the page, then Activation) | No |
| Fundraising, Campaign Sync | Campaign create and edit for the people who create appeals | Permission Sets (click the set, then Object Settings, Campaigns) | No |
| Fundraising, Campaign Sync | **Marketing User** ticked on the user of each person who creates appeals | Users | No |
| Fundraising, Opportunity Sync | Opportunity create and edit for fundraising staff, if each gift should get its Opportunity at once | Permission Sets (click the set, then Object Settings, Opportunities) | No |

Fundraising Staff Access, Fundraising Admin and Fundraising Read Only, and Fundraising's Salesforce Records Sync and Accounting Export, are given on the **Access** page, under Extra Permissions, so they need
no note. Accounting Export has no Setup note.

## Common Mistakes

- **Trying to change settings without the permission and thinking the page is broken.**
  If the controls are greyed out, read the notice at the top of the page. It names the
  exact permission to ask for: Manage BarnCRM Settings.
- **Editing values and leaving the page without saving.** The console does not save as you
  type. Changed settings are held until you click **Save** in the bar docked at the bottom of
  the screen, which counts them, and leaving the page discards them. If you are not sure whether a change went in, check **Recent Changes** on **General**.
- **Worrying that two people saving at once undo each other.** They do not. A save writes
  only the settings you changed, compared with what is stored at that moment, so a setting
  someone else saved after you opened the page is kept. If you both changed the same
  setting, the later save wins, and **Recent Changes** (on **General**) shows both, each with the value it
  replaced.
- **Wondering whether a nightly job or another page changed your settings.** A job saves only
  its own run details (when it ran and what it did), and a page such as Accounting Periods
  saves only its own setting. A setting that ships switched on (with Fundraising, for example,
  printing the logo on receipts) stays on until someone switches it off, even when a job was
  the first thing ever to save your settings.
- **Looking for a setting in Setup because it is not in the section you expected.** Use the
  search box before you go hunting. It searches the setting name, the description, and the
  section name, so `greeting`, `household`, or `pause` all find something.
- **Typing a value in the wrong format.** A date and time setting expects a date and time,
  and a number setting expects a number. If a value cannot be read, nothing on the page is
  saved and a message says which value to fix. Correct it and save again.
- **Typing a number outside its range.** Every number setting has a lowest and a highest
  value. Type a number outside them and the box says so, and Save saves nothing until you
  correct it. The server refuses such a value too, with a message naming the setting and
  its range, so the page never shows a value as saved that BarnCRM would not use.
- **Not finding a record in a picker.** The search box finds records you can see, by name.
  If the fund or appeal you want is missing, check that it exists and that you have access
  to it, then search again.
- **Expecting a settings change to fix records that already exist.** Changing a naming
  pattern changes what happens next. To apply it to households you already have, use the
  recompute action on the household naming settings.

## Fields Behind This Page, for Report Builders

Maria does not need these. They are here for someone building a report on settings
changes.

| What you see | Where it is stored |
|---|---|
| A setting's value | The settings record of the module that owns it, one field per setting. Core's is BarnCRM Settings; a module such as Fundraising brings its own. |
| A row in Recent Changes | Setting Change: setting name, old value, new value, changed by, changed at |
| The list of settings the console shows | Setting Definition, a package-shipped list that upgrades bring you |
| Which tools and feature groups are on | BarnCRM Settings, one checkbox each: Data Manager Enabled, Duplicate Manager Enabled, Governance Hub Enabled, Households Enabled, Addresses Enabled, Relationships Enabled, Affiliations Enabled and Preferred Email Enabled (off until saved on) |
| Which modules are off | BarnCRM Settings, Modules Turned Off |
