# BarnCRM Settings

## What It Does

BarnCRM Settings is the one page where
everything about how BarnCRM behaves is changed: how households are named, which
automations run, who has access, and how this org fits alongside anything you already had.
Settings are grouped into sections on the left, and on each section's page into boxes, each
with its own heading (see "Sections and their boxes" below). The section list is grouped under
short headings (Organization, People, Data, Fundraising, Programs, Activities, System), and
each section has its own icon. **Payments** is under Organization, **Events** and **Projects**
are under Activities, and a heading with nothing installed under it does not show. Under each setting's name, one short line in grey says what it does; a
screen reader reads it with the setting. The longer plain-language description is behind the
info icon under the setting, and **Learn More** beside the icon opens this guide's page for it
in a new tab. There is a search box for when you remember the word but not the section.

Every setting applies to the whole organization, never to one person.

You never need Salesforce Setup for a normal day. When something genuinely can only be
done in Setup, Getting Started on the BarnCRM home page sends you there with instructions,
and the section of this page that depends on it says so at the top (see "When a section
needs a change in Setup" below).

A module's settings are a section of this page, for example **Rollups** (see
[Rollups](rollups.md#how-the-nightly-run-works)) and **Volunteers**. Two modules also have a
settings page for setup tools: **Programs Settings** and **Fundraising Settings**, the latter
also a tab in the BarnCRM Fundraising app.

The footer of the page has a **Report a Problem or Give Feedback** link. It opens
BarnCRM's problem and feedback page on GitHub in a new tab.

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

## Getting Started and Automation

BarnCRM is set up from **Getting Started**, on the BarnCRM home page. Its first step, **Start
BarnCRM**, checks that Salesforce accepts BarnCRM's settings saves, asks whether to show the
nonprofit modules, and turns on the features you leave ticked. See
[Getting Started](getting-started.md) for every step.

**On a new install, BarnCRM's automation does nothing until Turn On BarnCRM is finished.**
Every Core switch starts off, so its automation is held. Turning on households catches up
everyone added while it was off (see [Households](households.md#people-added-while-households-was-off)); Addresses, Relationships,
Affiliations and Preferred Email do not catch up, so finish Turn On BarnCRM before you add or
import people. What Turn On BarnCRM does besides turning features on is listed in
[Getting Started](getting-started.md). What you unticked stays off, and you can turn it on later
in its own section (see "Turn On Switches" below).

## Turn On Switches

Core's tools and feature groups come with BarnCRM Core. Each has its own **Turn
on** checkbox, an ordinary setting in the section it belongs to. On a new install every switch
is off until you tick it, in Turn On BarnCRM or here, except **Turn on Rollup Builder** and
**Turn on Payments**, which are on from the start; you can untick any of them at any time.

**Turn on Payments** shows only once a module that takes payments is installed: Fundraising,
Events, Memberships or Projects. Until then the Payments section is hidden here and in Getting
Started, and Payments counts as off.

While a switch is off, its other rows in this page are hidden (a box left empty disappears), its
automations do not run, and a tool's pages say the tool is off, name its switch and section, and
give anyone who holds Manage BarnCRM Settings an **Open BarnCRM Settings** button that goes to it. Ticking it shows its settings and starts its automations.
Unticking it stops them again: the Automation page switches its automations off, as ticking
switched them on. Nothing is deleted: records, saved values and permission sets stay as they
are, and ticking it again brings everything back.

| Switch | Section | What it covers | Hidden or stopped while off |
|---|---|---|---|
| **Turn on Data Manager** | Data Manager | Data Manager, Super Importer, Record Finder and Bulk Editor | Those four pages say the tool is off, and the Data Manager section's other rows are hidden |
| **Turn on Duplicate Manager** | Duplicate Manager | Duplicate suggestions, review and matching logic | The Duplicate Manager page says it is off, and the section's other rows are hidden |
| **Turn on Governance Hub** | Governance Hub | Boards, policies, compliance, agreements and the data protection log | Its automations, its settings rows, and its place in the module list and access syncs. Ticking it runs its setup: its templates, and its permission sets for you and BarnCRM's roles |
| **Turn on Rollup Builder** | Rollups | The rollup engine, the Rollup Builder page and the totals it keeps | Its automations (instant totals, the Rollup Queue and the nightly recalculation), the Rollups section's other rows and its permission sets for BarnCRM's roles. Its pages say it is off. Ticking it catches up on the totals it skipped |
| **Turn on Payments** | Payments | Checkout, the payment receiver, processing and Payments Setup | Checkouts are refused, the receiver answers 503 ("try later") so Stripe and PayPal send again later, modules hide their pay online options, its permission sets are not given to BarnCRM's roles, and the Payments section's other rows are hidden |
| **Turn on households** | People and Households | Creating, naming and tidying households | Its three automations and the household naming and tidy-up rows |
| **Turn on multiple addresses** | Addresses | Address capture, the primary address, and the addresses of deleted records | Its five automations, the Addresses section and the Addresses card on every record page that shows it |
| **Turn on relationships** | People and Households | Keeping both sides of a relationship in step | Its automation, the Relationships box on People and Households, the Relationships card on a person's Connections tab, the Relationships tile on the Sample Data card, the Relationship types list in Lists You Can Add To, and import mappings that load relationships (in Data Manager and the Import wizard; kept, and listed again when it is turned back on) |
| **Turn on seasonal addresses** | Addresses (Seasonal Addresses box; shown only while multiple addresses is on) | A seasonal address taking over on the day its season starts and giving way to the previous address when it ends, checked nightly | Its nightly job (saving it on schedules the job, saving it off stops it); seasonal addresses stay as they are |
| **Turn on field history** | Field History | Keeping every change to the fields you choose on BarnCRM records, beyond Salesforce's 20 tracked fields, with who and when | The history is not recorded, and the Field History card and restores have nothing new to show; choose the fields on the Lists You Can Add To page under History Fields |
| **Turn on affiliations** | People and Households | The primary affiliation | Its automation and the Affiliations card on every record page that shows it |
| **Turn on preferred email and phone** | People and Households | Copying the preferred email into the standard email and the preferred phone into the standard phone | Its three automations |

**Turn on households** cannot be saved on while NPSP households are in use: the save says why
(see [Households](households.md)).

Rules that enforce data (relationship, affiliation and rollup definition checks) belong to no
switch and always run. While a switch is on, the Automation section still lets you pause any
single automation for fine-grained control.

### Settings That Show Only When They Apply

Some settings matter only while another one is on or set a certain way, so they show only
then: the reminder days and template under **Send renewal reminders** show while it is ticked,
the error digest's admin summary shows while the digest is weekly, and every row a **Turn on**
switch covers shows while that switch is on. The page follows what you do before you save:
tick the setting and its rows appear at once, untick it and they go. A screen reader also hears how
many rows appeared or were hidden.

- A chain hides together: on **Projects**, unticking time tracking also hides the
  professional services settings, billing, online payments and the invoice return page that
  depend on it.
- The setting a row depends on may be on another page or come from Core: the Events setting
  for taking payment online shows while **Turn on Payments** is ticked on **Payments**.
- If a row depends on a module that is not installed, it shows.
- Hiding never changes or clears a value. A change you made before a row was hidden is still
  saved with the others, and the row shows its value again when it reappears. If that change
  is a number outside its range, Save stops and names the setting and what hides it, so you can
  show it again to correct it or discard the change.
- Search lists the rows on screen first. When every match is hidden, it lists them anyway,
  each with what it waits on (for example "Shows when Send renewal reminders is on"), instead of
  saying nothing matches. **Save All Defaults** keeps only the defaults of the
  rows on screen. A section whose every row is hidden leaves the section list.

**Which tabs people see.** Each tab comes with the role or extra permission that opens it (see
[Access](access.md)). A tool's tab shows while the tool is off; its page then says so.

### Tab People Use for Organizations

**Tab people use for organizations**, on **General**, chooses which tab people with a BarnCRM role see for
organizations: **Organizations tab** (the default), **Salesforce Accounts tab instead** or **Both
tabs**. The setting's description says what each shows.

BarnCRM gives the chosen tab to everyone with a BarnCRM Admin, Staff or Read Only role within
a few minutes of saving, through two permission sets, **BarnCRM Auto: Organizations Tab** and
**BarnCRM Auto: Accounts Tab**. It does the same when a role is given or taken on the Access
page, and each night for roles given in Setup or by user access policies. Do not assign these
two sets by hand: BarnCRM takes them from anyone the setting does not choose. The setting only
adds tabs: a person whose profile already shows the Accounts tab keeps it whatever you choose,
so to hide it, change the profile's tab setting in Setup.

## Modules

Modules come in packages that are not installed with Core: some packages hold one module,
BarnCRM Nonprofit holds six, BarnCRM Forms and Portals two and BarnCRM Admin and Data
Management four. The **Modules** section is the
[Module Manager](module-manager.md): it lists each module, installs one through Salesforce's
installer, and links an installed module to its own app. A module's settings are its section
on this page; Programs Settings and Fundraising Settings are module pages for setup tools.

## A Five-Minute Walkthrough

Start with the sample data loaded. Steps 1 to 6 are Maria. Step 7 is David.

1. Open the app launcher, type `BarnCRM`, and choose **BarnCRM Admin Console**. It opens on the **BarnCRM Settings** tab.
2. The console opens with the section list on the
   left and the first section showing on the right. The page name shows once, in the page
   header. The sections are listed in groups: **Organization** (General, Organization,
   Governance Hub), **People** (People and Households, Addresses, and with the module installed
   Forms, Portals, Memberships), **Data** (Data Manager, Duplicate Manager, Field History, Rollups,
   and with the module installed Org Optimizer, Advanced Reporting), **Fundraising** (Fundraising,
   Receipts, Grants, Grantmaking, and Payments once a module that takes payments is installed),
   **Programs** (Programs, Logic Models, Volunteers, and with the module installed
   Events, Projects) and
   **System** (Modules, Access, Automation, Integrations, Org Checkup, Error Log). A section a
   module adds that is not in these groups is listed under **More**, before System, so Error
   Log is always last. On a phone or other narrow screen the list is replaced by a
   **Section** box at the top of the page: choose a section there, and the page moves to that
   section's first heading. Each section's settings sit in bordered boxes with a heading, such as **People** and
   **Households** on People and Households. You only see
   the ones that have something in them, and a module that is not installed adds no sections: Fundraising and
   Receipts come with the Fundraising module, Grants with the Grants module, and Fundraising also adds the receipt details to the
   Organization section, so BarnCRM Core on its own shows fewer.
3. Click in the **Search settings** box and type `greeting`. Results appear as you type,
   straight from the page, without waiting on the server.
   Every setting whose name, help line, description, box or section mentions greeting is listed, which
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
   on this page (a record type, for example, reads by its label), and a setting that holds one record, such as the default fund, shows the
   record's name. If that record has been deleted or you cannot open it, the row reads "A
   record you cannot view". Nothing is ever changed silently: one row is written per setting you
   actually changed, and saving a page without changing anything writes nothing. Ticking or
   skipping a step in Getting Started is not a settings change, so it is not listed.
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

Saving sends one small metadata deployment with every setting you changed (one deployment
even when the changes span several sections or modules). The page says
**Saving...** while Salesforce applies it, usually a few seconds, then **Your settings are
saved.** If Salesforce refuses it, the page shows Salesforce's reason, puts back what is really
saved, and records the reason in the [Error Log](error-log.md). If it is still running after
two minutes, the page says so; refresh it in a minute to see your values. **Recent Changes**
lists a change once its deployment has finished. A package install needs one Setup switch
before saves work (see [Installing](installing.md#step-3-set-it-up)).

What BarnCRM records about its own runs (the last error digest, the last Org Checkup, setup
progress) and the automation pause are not settings: they describe this org only and are
never deployed.

Every panel inside a section (Module Manager, Error Digest, Adopt NPSP
Households, household naming, the organization address, Sample Data, Lists You Can Add To,
Automation, Access and the others) says **Saves on its own** beside its heading: what you do in
it is saved by the panel itself, never by the bar, and does not count in the bar. A panel that
has a **Save** button (household naming, the organization address) has it at the top of the
panel, next to that cue. The **Integrations** section holds only links (Open Migration Assistant,
Open Integration Builder) with nothing to save, so it has no save bar.

## Sections and Their Boxes

Each section's page groups its settings into boxes. A box shows only when it has a setting
to show, so nothing is ever hidden by the grouping. A section not listed here, such as
Modules, Duplicate Manager, Automation, Access, Integrations or Org Checkup, shows one box headed
with the section's name.

| Section | Boxes, in order |
|---|---|
| General | Preferences; Nightly Jobs; Tools; Limits and Retention |
| Organization | Organization Details; Organization Address; Receipt Logo and Signature; Public Site |
| People and Households | People; Households; Household Names and Greetings; Relationships |
| Addresses | Address Upkeep; Address Card; Seasonal Addresses |
| Fundraising | Gift Entry and Online Giving (with **Open Fundraising Settings**); Commitments and Scheduled Payments; Donor Levels and Scores; Thank-Yous and Stewardship; Sync with Salesforce Records |
| Receipts | Receipt Details; Receipt Printing |
| Rollups | Rollup Timing; Rollup Builder |
| Volunteers | Hours, Shifts and Volunteer Emails |
| Error Log | Error Log (the **Open Error Log** button); Error Digest |
| Data Manager | Importing; Gift Matching on Import |

### Limits and Retention

Batch sizes, run limits and how long BarnCRM keeps its history are in one box, **Limits and
Retention**, always the last box on its section and closed until you open it. Choose its
heading to open or close it. Search finds every setting in it and opens the box for you. A
module box of the same kind is last and closed too: **Thresholds and Retention** on Org
Optimizer, **Request Due Dates** on Projects, and **Limits** on Forms and on Portals.

The Limits and Retention box on **General** holds Core's: Records per batch in imports,
Batch size for bulk edit and delete, the trial import's rows, the most rows Record Finder
exports, the Bulk Editor and Bulk Delete run limits, how long an import can be undone, when
import rows are deleted, and how many days to keep import and bulk job history, merge
history, Error Log entries, field history and setting change history. A module with values of
the same kind has its own box on its section, last and closed like the General one:

| Section | Box | Settings in it |
|---|---|---|
| Payments | Limits and Retention | Days to keep processor messages |
| Forms | Limits | Save-for-later emails per hour |
| Portals | Limits | Minutes a sign-in code works; Code requests per person per hour; Code emails per portal per hour; Wrong tries per code; Wrong codes before lockout; Minutes a lockout lasts; Idle minutes before signing in again |
| Org Optimizer | Thresholds and Retention | Backup runs to keep in Files; Years unchanged before flagging a person; Days without login to flag a user; Days without a run to flag a report; Days to keep field usage counts; API version below which code is old |
| Projects | Request Due Dates | Urgent, High, Medium and Low requests due in (weekdays) |

The other settings on each of those sections sit in the section's first box.

### Org Checkup and Error Log

Each of these tools has one home: its own tab. The **Org Checkup** section holds an **Open Org
Checkup** button that opens the **Org Checkup** tab, with the last run and a way to run it
again; every BarnCRM role has that tab. The **Error Log** section starts with an **Open Error
Log** button that opens the **Error Log** tab, shown to anyone who can read the Error Log; the
rest of the section is the Error Digest. How long entries are kept is under **General**,
**Limits and Retention**.

### People and Households

People and Households holds the settings for households and relationships. Duplicates
are not here: they have their own **Duplicate Manager** section, right after this one.

| Box | Settings |
|---|---|
| People | How people belong to a household; Create households automatically |
| Households | Delete households left empty; Keep households of deleted people |
| Household Names and Greetings | The **Preview and Recompute** naming panel (the three patterns); Include people who have died in names |
| Relationships | Record each relationship for both people |

A link to households or relationships settings, such as a job notification or an Org Checkup
fix, opens People and Households scrolled to the **Households** or **Relationships** box. The Households step of Getting Started opens the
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
creates new organizations with it. Where your org has no Account record type of its own
(Household and person account record types do not count), organizations use **Organization** (below). **No record type** is offered only when your org has none of its own
and BarnCRM's own **Organization** record type is inactive; then every account without a record type is an
organization. Anywhere else an account saved without a record type takes the user's default
record type, and Salesforce refuses no record type for a user who can use another one, so **No
record type** would not work and saving it is refused.

On install BarnCRM picks a record type and saves it, so the row is never blank: one your
accounts already use comes first, then by name **Organization**, **Business Account**,
**Business**, **Corporation** or **Default**, otherwise the first by name. With none of your own it picks
BarnCRM's own **Organization**, and **No record type** only when that is inactive. A household or
person account record type is never offered or picked.

**BarnCRM's Organization record type, for an org with no record type of its own**. BarnCRM
ships its own Account record type for organizations, named **Organization** (developer name
`BarnCRM_Organization`), and uses it when your org has no organization record type of its own.
When your org has one (developer name Organization, Business_Account, Business, Corporation or
Default, or one your accounts already use), BarnCRM uses that one instead, and you can deactivate
BarnCRM's Organization record type in Setup (Object Manager, Account, Record Types) so people
see one **Organization** choice. Every BarnCRM role gives it,
and no profile has it as a default. While your org has no Account record type of its own,
organizations use it and this row offers it, so everyone with a BarnCRM role can create
organizations from the start, with their own page layout, list views and reports. Where your
org has one of its own, BarnCRM never picks it, and this row offers it only while it is the
chosen one. Someone who creates organizations without a BarnCRM role needs it from their
profile or a permission set of your own. Once chosen it stays chosen, even if you later add a
record type of your own, until you change this row.

Change it if the guess is wrong. Saving a person account record type or one named Household
is refused. Accounts already saved keep their record type; only which accounts count as
organizations changes. Once the save finishes, BarnCRM updates the **Is Organization** field
on every account it affects in the background, a few minutes in a large org, and on each
account as it is saved. If you later deactivate or delete the chosen record type, or, while
**No record type** is chosen, add an Account record type or activate BarnCRM's **Organization** record type,
BarnCRM picks again the same way on its next upgrade, so check this row after one.

BarnCRM's role permission sets give BarnCRM's own **Organization** record type, so everyone with a
BarnCRM role can create organizations with it. When you choose a record type of your own, the
people who create organizations need it from their profile or a permission set of your own; the
Access page says who can create organizations and links to Setup. Without it, import
rejects the rows that would create an organization, sample data refuses to load, and Org
Checkup warns **You Cannot Use the Record Type for Organizations**, each naming the record type.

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
  record types by the name you see in Setup, with **No record type** only where it can work.
  When two record types share a name, each choice also shows its developer name, so you can
  tell them apart.
- **An email template**, such as the Memberships **Renewal reminder template name** or the
  Events reminder and follow-up templates, is a dropdown of your org's active email templates by
  name. The setting keeps the template you chose; if that template is made inactive, the dropdown
  still shows it until you choose another. In an org with more templates than the dropdown can
  list, the setting is a text box for the template's unique name.
- **A choice from a fixed list**, such as **How new rollups update**, is a dropdown.
- **A choice from another field's values**, such as **Status given to copied Gift Transactions**, is
  a dropdown of the active values of that field in your org (here, Status on Gift Transaction),
  so you pick instead of typing. If your org no longer lists the value you saved as active, the
  dropdown still shows it and it keeps working until you choose another. In an org without the
  field (no Nonprofit Cloud), the setting is a plain text box that shows its default.

Every setting shows its default until you change it. A dropdown, a number or a text setting
that has not been saved yet shows the value BarnCRM is already using (for example **How new rollups update** shows **Instantly, and checked every night (recommended)** on a new org, and **Household name pattern** shows
the shipped pattern), not an empty box. Opening the page saves nothing. Settings that point at a record (such as a default fund), a list of record
types, or a date have no default to show and stay empty until you choose.

A setting showing a default nobody has saved carries a **Default** badge under it. When a
section has any such setting, the badge marks the value BarnCRM already uses. To keep one,
click **Keep This Setting** beside its badge: it saves exactly the
value shown, as if you had chosen it yourself, with the same permission, checks and **Recent
Changes** row, and anything choosing it by hand sets off. Changes you have not saved
yet stay on the page. To keep every default the section shows at once, use the button
at the bottom of the screen: with nothing changed it reads **Save All Defaults** and saves each
default that **Keep This Setting** would offer, in one save. Once you change something it reads
**Save**, and saves your changes and those same defaults together; **Discard** drops only
your changes. With no unsaved default to keep and nothing changed, the bar does not show. A
setting already saved shows no badge, and people without Manage
BarnCRM Settings see the badge but no buttons. **How people belong to a household** has no button when
BarnCRM would choose differently for your org (with Person Accounts or Nonprofit Cloud it
moves a household choice nobody made to the flexible way): the badge stays, and you choose the
way you want from the list and save. Because BarnCRM may still decide that choice for you
later (for example when Person Accounts are turned on), **Save** and **Save All Defaults** never
keep it in passing; only **Keep This Setting** or a choice you make yourself saves it.

A text setting that is blank says what the blank means, in grey in its empty box, with the
**Default** badge and no button, since there is nothing to keep:

- **Digest recipients** (Error Log) reads **Everyone with the Manage BarnCRM Settings
  permission**, which is who gets the digest while it is blank.
- The organization details on **Organization** (the legal name, the address parts, and with
  Fundraising the tax identification number and receipt details) read **Not set**: a blank detail
  is left off letters and receipts, and Fundraising will not produce a receipt without a legal
  name.
- A module's text setting with no sensible default says what BarnCRM does while it is blank, in
  a sentence starting "Blank means": Fundraising's **Send thank-yous from this address**,
  **Receipt signer name**, **Receipt signer title**, **Receipt place of issue** and
  **Organization EIN**. Two of them matter: with
  the EIN blank receipts print no tax identification number, and with the place of issue blank
  a receipt has no "Issued at" line, which a Canadian receipt needs: an organization in Canada
  (Company Information) cannot issue receipts until it is filled in.
  Projects' **Page clients see after paying online** never shows an empty box: it shows your My Domain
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
| General | **Fiscal year start month**. After changing it, click **Recalculate All** on the Rollups page | Company Settings, Fiscal Year |
| Organization | **Organization name**, at the top of the section, directly above **Organization legal name** | Company Settings, Company Information |
| Organization | **Public Site**, in its own box: each active Salesforce Site with its address, or **No active Site.** Public forms, payments and webhooks all use it (see [Public Site](public-site.md)) | Sites |

BarnCRM follows the standard fiscal year: each year starts on the first day of the start month.
If your org uses a custom fiscal year, Org Checkup says so, because reports then follow your
custom periods while BarnCRM totals stay in whole years (see
[Org Checkup](health-check.md#what-org-checkup-looks-at)).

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
Metadata save fails and says to turn it on; see [Lists You Can Add To](custom-metadata.md#how-to-turn-it-on).
Nothing on the note changes your org: you make the change in Setup yourself.

Salesforce has no stable link to a single object, permission set or Lightning page, so for
those the button opens the list and the first step says which one to click.

| Section | What to change in Setup | Open in Setup opens | Checked by BarnCRM |
|---|---|---|---|
| General | To save Lists You Can Add To entries: hold **Manage BarnCRM Metadata**, which BarnCRM Admin and **BarnCRM Metadata Admin** carry. Assign one of those sets | Permission Sets | Yes, with Check Again: the permission directly (not the Apex Settings switch) |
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
  search box before you go hunting. It searches the setting name, its help line and description, and the
  box and section names, so `greeting`, `household`, or `pause` all find something. A setting
  hidden until another is on is still found, with what it waits on.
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
| A row in Recent Changes | Setting Change: setting name, old value, new value, changed by, changed at |
| A setting's value, and the list of settings the console shows | Setting Value and Setting Definition custom metadata (see "Where Your Settings Are Kept"). Salesforce reports cannot read custom metadata, so read these in the console |
