# Module Manager

## What It Does

The Module Manager is one list of the BarnCRM modules your org is offered, with what each one
is doing and the one thing you can do next with it: install it, turn it on, turn it off, or
see what removing it would delete. It lives in BarnCRM Settings, so you never have to look for
a module's state in Salesforce Setup. In the app, open **BarnCRM Settings** and choose **Modules**
in the left navigation: "Module Manager" is this guide's name for that section, and no page or
tab in the app carries that title.

Each installed module shows its logo beside its name (the logo its package ships, named on its
catalog record), or its main tab's icon when it has none.

Every module is in Beta right now. A **Beta** badge shows beside each module's name,
here; Core has none. The badge comes
from the **Beta** checkbox on the module's record in the module catalog (BarnCRM Module custom
metadata): clear it on a record and that module's badge goes away.

Modules come in packages: some packages hold one module, BarnCRM Nonprofit holds six,
BarnCRM Forms and Portals two and BarnCRM Admin and Data Management three. A module that is off
does nothing and gives no one access; a package that is not installed leaves nothing behind in
your org. BarnCRM never installs or removes a package for you: Salesforce does not let one
app do that, and you should see and approve what goes into your org.

When Rollup Builder is on or Fundraising is installed and the org also runs DLRS or Rollup Helper, the
list starts with **Other Rollup Tools**: one line per tool, saying it is a separate rollup tool
whose rollups BarnCRM does not manage. See
[DLRS and Rollup Helper in the Same Org](rollups.md#dlrs-and-rollup-helper-in-the-same-org).

## How to Turn It On

There is nothing to turn on.

1. Open the app launcher, type `BarnCRM`, and choose **BarnCRM Admin Console**.
2. Click **BarnCRM Settings**, then **Modules** in the left navigation.

Everyone who can open BarnCRM Settings sees the list. You need the **Manage BarnCRM
Settings** permission to install, turn on, turn off, or check what an uninstall would delete.

BarnCRM comes as two installs built from the same parts. The **Standard Edition** is BarnCRM
Core, for any organization. The **Nonprofit Edition** is Core with the nonprofit modules. Which
modules this list offers is decided by one choice, **Show Nonprofit Modules**, asked in the first
step of [Getting Started](getting-started.md) and changed here at any time.

The list starts with Core and the 9 modules every organization can use: BarnCRM Events,
BarnCRM Form Builder, BarnCRM Portal Builder, BarnCRM Integration Builder, BarnCRM
Memberships, BarnCRM Projects, BarnCRM Advanced Reporting, BarnCRM
Migration Assistant and BarnCRM Org Optimizer. BarnCRM Form Builder and BarnCRM Portal Builder
are the two areas of one package, **BarnCRM Forms and Portals**.

Rollup Builder, Payments and Governance Hub come with Core, so they are not listed here: each
is turned on and off with its switch in BarnCRM Settings (see
[Turn On Switches](barncrm-settings.md#turn-on-switches)).

The nonprofit modules (Fundraising, Volunteers, Programs, Logic Model Builder, Grants and
Grantmaking (Scholarships and Awards); the module catalog decides, not a fixed list) are grouped
in their own section at the bottom of the list, titled **Nonprofit Modules**. Those six are the
areas of one package, **BarnCRM Nonprofit**: installing it installs all six, and each area is
still turned on and off on its own row. The section has the **Show Nonprofit Modules**
checkbox, ticked by default. Clear it and the nonprofit modules are hidden from this list; the section and its checkbox stay
so you can tick it again. The choice is saved for the whole org, needs the **Manage BarnCRM
Settings** permission to change (others see the checkbox greyed out), and hides rows only: it
installs, removes and turns off nothing. If any hidden nonprofit module is installed, a line
under the checkbox says "Installed nonprofit modules hidden: " and how many, so an installed
module never disappears without a sign. Cleared, it also leaves out Org Checkup's **Gift
Transaction Sync Comes With BarnCRM Nonprofit** finding.

An installed module whose package adds pages lists them on its row: **Add to the module's app if
they are not there, or to BarnCRM Console for a module with no app:** and **Add to BarnCRM Admin
Console: ...,** each followed by the pages' names; the admin line ends with "then drag Error Log
back to the bottom of the list", because Error Log is always the last item of an app that has
it. Under the list, a line says how: in App Manager, edit an app, add the pages to its
Navigation Items and save. A package cannot add pages to an
app it does not own, so this is the one step a module install leaves to you. Beside the list,
**Open App Manager** opens Setup, App Manager, in a new tab.

No module is installed with Core or by Getting Started: a module is installed only when you
install it from this section. An installed module's row links to its own app, where it has
one. Rollup Builder has no app of its own: its **Rollup Builder** tab is in **BarnCRM
Admin Console**, Events
and Projects have their own apps (**BarnCRM Events**, **BarnCRM Projects**);
Memberships shares **BarnCRM Members and Partners** with Core's Governance Hub; Grantmaking (Scholarships and Awards) joins **BarnCRM Grants**. Form Builder, Portal Builder and BarnCRM Integration Builder have no app: their
pages are in **BarnCRM Console** and **BarnCRM Admin Console** (see
[The BarnCRM Apps](barncrm-app.md)). Module settings are sections of BarnCRM Settings (Volunteers' settings are the **Volunteers**
section). Two modules also have a settings page for setup tools: **Programs Settings** and
**Fundraising Settings**, which is also a tab in the BarnCRM Fundraising app. Core's own
features are turned on and off with their own **Turn on** settings instead (see
[BarnCRM Settings, Turn On Switches](barncrm-settings.md#turn-on-switches)).

## A Five-Minute Walkthrough

Maria's org has Core and Fundraising installed. She wants to see the list, pause Fundraising while she
cleans up her data, and check what removing a module would cost.

1. Open **BarnCRM Settings**, **Modules**. Each row has the module's name, a status, a
   **What this module does** link, and its actions:
   - **Installed**: installed and working, with a link to the module's own app. Core is
     always installed and on.
   - **Installed and off**: installed, and its automation is not running.
   - **Not installed**: not in your org. An object of your own that shares a module object's
     name, such as your own `Event__c` or `Volunteer_Hours__c`, does not make a module count as
     installed: BarnCRM finds a module by the settings rows its package ships, or, for a module
     with no settings, by an object only that module has.
2. On a **Not installed** row, click **Install**. Salesforce's install screen opens in a new
   tab. Choose **Install for Admins Only** (for all users would give every profile the module's
   BarnCRM permissions; see [Installing BarnCRM](installing.md#installing-a-barncrm-package)), click
   **Install**, and wait for Salesforce's email. Come back and click **Check again**: the row
   says **Installed**. If a row says "No install link is published for this module yet.", there is
   no version to install yet; click **See the Versions Page** beside it to see what is
   published, and read about the module with **What this module does**. A package's areas share
   one install link: a version Id set on any one area row of a package (the catalog's **Install
   Version Id**) links every area of that package. If it says "Install these
   first: ... This module needs them.", install the modules it names first.
3. On the **Fundraising** row, click **Turn Off**. A window asks first: "Turn off BarnCRM Fundraising?
   Its automation stops (for example totals stop updating), its public pages and webhooks stop
   answering, and its records stay. Its tabs stay visible; to hide them from someone, change
   their role on the Access page." Click **Turn Off** to go ahead, or **Cancel** to leave it on.
   The row says **Installed and off**. Fundraising's automation stops: new gifts are not added
   to totals and no thank-you is queued, until you turn it back on. Its public pages and
   webhooks stop answering too: Fundraising's donation pages show nothing and start no
   checkout. The same holds for every module: event and volunteer pages show nothing, BarnCRM
   Form Builder serves no public form and stores no answers, BarnCRM Portal Builder's portal
   answers that it is unavailable, the BarnCRM Integration Builder webhook answers as an unknown
   address (404). Automation that
   protects your records, such as the lock on a posted gift, keeps running. Your records stay
   exactly as they are.
4. Click **Turn On**. The row says **Installed** again, Fundraising's automation runs again with every switch on
   the Automation page as you left it, and you are given the module's administrator access
   (for Fundraising, the Fundraising Admin permission set) if you did not have it. Giving it takes
   Salesforce's Assign Permission Sets permission, which a system administrator has and a
   BarnCRM Admin gets from **BarnCRM Access Manager** (see [Access](access.md)); without it
   the module still turns on and an administrator assigns the set in Setup.
5. On the **Fundraising** row, click **What an Uninstall Deletes**. A short report lists each kind
   of record the module owns and how many of each your org has, for example `Gift: 1,204`.
   A package uninstalls whole, so the report also lists the records of every other area in the
   same package: for Fundraising, those of Volunteers, Programs, Logic Model Builder, Grants and
   Grantmaking, which come in BarnCRM Nonprofit with it.
   A count with a `+`, for example `2,300+`, means at least that many: Salesforce lets one
   page read only 50,000 records in total, so the report shares that between the kinds of
   record and stops counting a large one early. Read it, then click **Open Installed
   Packages** to uninstall in Salesforce Setup, where Salesforce asks you to confirm.

Turning a module off does not hide its tabs: Salesforce does not let an app change tab
visibility. To hide a module from a colleague, take away its role on the
[Access](access.md) page.

## When a Module's Setup Never Ran

Install BarnCRM and its modules as packages. Each package runs its own setup steps when it is
installed and at every upgrade: it creates its automation switches, import templates and
shipped totals, gives the installer its administrator access, and so on. Copying the source
into an org by hand skips those steps, and the module then works only in part. When an upgrade
adds new setup steps to a module and they did not run (for example, the upgrade's own steps
failed), the row is flagged again in the same way until they do.

A row whose setup steps never ran says "Its setup steps never ran, which happens when source
is copied in by hand. Finish Setup runs the steps a package install runs." With the **Manage
BarnCRM Settings** permission you also see a **Finish Setup** button on that row. Click it: the
module's install steps run for the whole org, with you standing in for the installer, and the
notice goes away. For Core, the install gives the BarnCRM Admin role to the installer; Finish
Setup gives it to you only when you also hold Salesforce's **Assign Permission Sets** (or
**Manage Users**) permission, as giving a role on the Access page does, and otherwise runs the
other steps without it. The steps only add what is missing, so pressing it twice does no harm. It is
recorded under **Recent Changes** in BarnCRM Settings. Org Checkup reports the same thing (see
[Org Checkup](health-check.md#how-a-fix-button-works)).

Setup is what gives anyone the **Manage BarnCRM Settings** permission, so an org where it never
ran can have nobody who holds it. While no active user in the org holds that permission, a user
with Salesforce's **Customize Application** permission also sees **Finish Setup** (and nothing
else changes for them). Once someone holds the permission, only they can press it.

Finish Setup is a recovery step for an org built from copied source, not a way to install
BarnCRM: install the packages.

## Common Mistakes

- **Expecting Show Nonprofit Modules to remove or pause anything.** It only hides rows. A
  hidden module that is installed keeps working, and it is counted in the line under the
  checkbox.
- **Expecting Turn off to remove the module.** It pauses the module's automation and keeps
  every record. Use Salesforce's uninstall, after reading the report, to remove it.
- **Expecting Turn off to hide the tabs.** It does not. Change the person's role on the
  Access page.
- **Uninstalling without reading the report.** An uninstall deletes every record the package
  owns, in every area it holds, and the fields it added to people, households and
  organizations. Export what you need first.
- **Looking for a version number.** Salesforce does not tell an app which version of another
  package is installed. Click **Open Installed Packages** to see versions in Setup.
- **Turning off Rollup Builder and expecting Fundraising's totals to keep up.** Unticking
  **Turn on Rollup Builder** in BarnCRM Settings stops every rollup at once, Fundraising's gift
  totals included: no save, Flow, queue run, nightly run or Recalculate updates a total while it
  is off, a recalculation already running stops, and nothing is processed while it is off. The
  values already on your records stay. Ticking it again puts every total right: it starts the
  totals that waited and a recalculation of every active rollup in the background. The check on
  a rollup's save (**Rollup Definition: check before saving**) pauses with it; a rollup saved
  while it is off that cannot be calculated is skipped by that recalculation and logged in the
  Error Log. See [Rollups](rollups.md).
