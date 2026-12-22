# Access: Give a Colleague Access by Name and Role

## What It Does

Access lets you give a colleague what they need to do their job by picking their name and
choosing a role, for example Team Member or Read Only. You never have to learn what a
permission set is, and you never have to open Salesforce Setup to change someone's role. The
page also shows you, at a glance, who currently holds each role, so you can answer "who can
change our settings?" in a few seconds.

To see why someone can (or cannot) open a kind of record or field, including access that
comes from outside BarnCRM, use [Access Explorer](access-explorer.md) in Org Optimizer: the
**Open Access Explorer** button on this page opens it. Access to fields and kinds of record is
changed in Setup.

Roles ship with BarnCRM and are kept up to date for you.

A module ships its own permission sets, and a Core role cannot include them. They reach
people in one of two ways:

- **Every module's sets follow the roles for you.** Each module gives its Admin set to every
  BarnCRM Admin (Fundraising Admin included), its Staff set to every Team Member, and its Read Only
  set to every Read Only holder: within a few minutes of the module being turned on or a role
  being given on this page, and again in every nightly run. Fundraising Staff gets every
  staff set Team Member gets except **Programs Staff**, which carries case notes: give a
  fundraiser who works a program the Team Member role as well.
- **A few sets are chosen per person, on this page.** Fundraising Staff Access and Fundraising Read Only for
  anyone outside Fundraising Staff (donor amounts and receipts are given deliberately),
  **Volunteers Coordinator** for whoever approves volunteer hours, and the gift sync sets are under
  "Extra Permissions" below, beside the person's role.

You never need Setup for either. If you would rather have a module set given automatically to
every new user, a Salesforce user access policy can do it: see
[Automatic access](automatic-access.md).

BarnCRM Core ships three roles. The Fundraising Staff role comes with the Fundraising module,
so it is listed only where Fundraising is installed, which makes four:

| Role | Who it is for | What it gives |
|---|---|---|
| BarnCRM Admin | The person who configures the app, usually you | Everything, including BarnCRM Settings, saving Lists You Can Add To, matching logic and setting up Create New Field in an import |
| Fundraising Staff (with Fundraising) | Development and fundraising staff | Day to day work with people, households, and giving, including the Fundraising Staff Access permission set |
| Team Member | Staff, members, or volunteers who do the day to day work | Day to day work with people, households, and organizations, plus each installed module's staff access (programs, volunteer shifts and hours, and so on) |
| Read Only | Board members, auditors, and anyone who should look but not change | Read access, no editing |

Someone who approves volunteer hours gets that through the **Volunteers Coordinator** extra
permission, given on top of their role.

The role names fit any organization, nonprofit or not. In Setup the permission sets inside the
roles read **BarnCRM Admin Access**, **BarnCRM Staff Access** and **BarnCRM Read Only Access**:
give the role, not those sets. (The names Setup uses for the roles themselves matter only for an
[automatic access](automatic-access.md) policy, which lists them.)

Of the roles, only BarnCRM Admin gives Delete on accounts and contacts (a person's Salesforce
profile may give it too). The other roles leave it out on purpose, and they do not need it for
merging households: anyone who can edit both households can merge
them with **Merge or Split**, with no Delete permission (see
[Household merge and split](household-merge-split.md)). The roles do give edit on a contact's
**Account Name** (the household), so staff can move people between households, and move members
when they merge households, even on the Minimum Access profile (where BarnCRM was installed as
packages, that edit comes from the [standard access](#standard-salesforce-access-each-role-needs)
your org gives). Merging two people uses Salesforce's
own **Compare and merge**, which Salesforce allows only to people who can delete them, so
staff ask an admin for that.

BarnCRM Admin also gives **View All** and **Modify All** on accounts and contacts, so the data
tools an admin runs (Record Finder and export, Bulk Editor, Bulk Delete, Duplicate Manager, Erase a
Person, merges) see and change every person and household, not only the ones your sharing
settings show them. That reaches every account and contact in the org, so give the role only to
people you trust with all of them. To hold it back from someone, add a muting permission set to
the role in Setup.

Gifts and commitments (pledges and recurring gifts) are private, and no Fundraising permission set,
Fundraising Admin included, gives View All on them. A person sees the gifts and commitments they own,
plus the ones your role hierarchy and sharing settings give them; a system administrator sees
them all through the profile's **View All Data**. If fundraisers should see each other's gifts
and commitments, give them roles above the owners or a sharing rule in Setup.

## Standard Salesforce Access Each Role Needs

Accounts, contacts, reports, Setup pages and duplicate records belong to Salesforce, not to
BarnCRM. Salesforce does not carry access to standard objects, standard fields or user
permissions inside a packaged permission set. So where BarnCRM was installed as packages, each
role and permission set brings only BarnCRM's own objects, fields and permissions, and the
standard access below comes from the person's profile or from a permission set your org creates.
An org where BarnCRM was deployed from its source has this access inside the roles already.

Give it before you give the role, with one permission set per role created in Setup (for
example "Team Member Standard Access") and assigned alongside the role, or through the profile
your staff share. Without it the person sees errors such as "Access to entity 'Contact' denied"
or empty lists: see [Troubleshooting](troubleshooting.md#a-person-with-a-barncrm-role-cannot-see-or-edit-people-households-or-organizations).

| Role or permission set | Standard access it needs |
|---|---|
| BarnCRM Admin role (BarnCRM Admin Access) | Accounts and Contacts: Read, Create, Edit, Delete, View All and Modify All. Read and Edit on the account fields Billing Address, Phone and Website, and on the contact fields Account Name, Birthdate, Do Not Call, Email, Email Opt Out, Fax Opt Out, Home Phone, Mailing Address, Mobile, Phone and Title. User permissions: View Roles and Role Hierarchy, View Setup and Configuration. |
| Team Member role (BarnCRM Staff Access) | Accounts and Contacts: Read, Create and Edit. Read and Edit on the contact field Account Name. |
| Fundraising Staff role (with Fundraising) | What Team Member needs, plus the user permissions Run Reports, View Reports in Public Folders and View Dashboards in Public Folders. |
| Read Only role (BarnCRM Read Only Access) | Accounts and Contacts: Read. |
| BarnCRM Access Manager | User permissions: Assign Permission Sets, View All Users. |
| BarnCRM Duplicate Manager | Duplicate Record Sets and Duplicate Record Items: Read, Create, Edit and Delete. |
| Fundraising Admin, Fundraising Staff Access, Fundraising Read Only | User permissions: Run Reports, View Reports in Public Folders, View Dashboards in Public Folders. |
| Volunteers Admin, Volunteers Coordinator, Volunteers Staff, Volunteers Read Only | User permissions: Run Reports, View Reports in Public Folders, View Dashboards in Public Folders. |
| Accounting Export (with Fundraising) | Accounts and Contacts: Read. |
| Inbound Gifts (with Fundraising) | Accounts and Contacts: Read. Read on the contact field Email. |
| Portal Builder Admin (with Portal Builder) | On top of what the BarnCRM Admin role needs: Read and Edit on the contact field Description, which the My Account portal template lets people change. |
| Portal Builder Integration (with Portal Builder) | User permissions: API Enabled, Apex REST Services. |

Every other BarnCRM permission set needs no standard access. Tasks, files, Opportunities,
Campaigns and Cases, which a few features read or write, always come from the person's profile,
however BarnCRM was installed. So does the Individual (Salesforce's privacy record): where your
org uses it, someone who erases people (BarnCRM Erase People) needs Read and Edit on Individual
and its Forget this Individual field, or the erasure stops with "You can't change 1
Individuals". The standard fields your own page layouts show beyond the ones
above need Read, and Edit where people change them, from the profile as well.

### BarnCRM Tells You What Is Missing

You do not have to compare the table yourself. When you give a role or an extra permission on the
Access page, or a role in Getting Started, BarnCRM checks that person against the table for
everything they now hold, and shows one of these:

- **Nothing is missing**, in one line.
- **Standard Access Still Needed**, with what they lack in plain words, for example "Contacts:
  Create, Edit", and the Setup steps that give it:
  1. In Setup, open **Permission Sets** and select **New**. Name it for the role, for example
     `Team Member Standard Access`, leave **License** empty and save. If your org already has one
     for this role, open that instead.
  2. For objects and fields: select **Object Settings**, choose the object, select **Edit**, tick
     the access and the fields listed, and save.
  3. For user permissions: type each name in **Find Settings**, open it, select **Edit**, tick it
     and save.
  4. Select **Manage Assignments**, then **Add Assignment**, choose the person and select
     **Assign**. The next person with this role needs only this step.
  5. Back in BarnCRM, select **Check Again**.

The check counts access from the person's profile, permission sets and permission set groups. It
only reads: BarnCRM never creates or assigns a permission set of your org's own. Installed modules
add their own permission sets within a minute of a role, so select **Check Again** then to include
what those need. To check someone who already has a role, give them the same role again: nothing
changes, and the check runs. It does not cover the tasks, files and other access described above
that always comes from the profile.

## Who Can Create Organizations

Every BarnCRM role gives BarnCRM's own **Organization** record type. Under the role
cards, a **Who Can Create Organizations** box on the Access page says who can create
organizations with the record type chosen in
**Record type for organizations** ([BarnCRM Settings](barncrm-settings.md#record-type-for-organizations)):

- **Organization** (BarnCRM's own) or **No record type**: everyone with the Admin or Team Member role
  and Create on Accounts (see the table above). Nothing else to do.
- **A record type of your org's own**: BarnCRM's roles do not give it. People need it from their
  profile's Record Type Settings or from a permission set of your own. The page names the record
  type and has an **Open in Setup** link to the permission sets page.

The **Household** record type is not in any role (see [Households](households.md#how-to-turn-it-on)).

## Who Can Read a Donor's Receipts and Tax Statements (with Fundraising)

This section applies only when the Fundraising module is installed. Nobody sees a receipt PDF unless they hold one of the Fundraising module's permission sets. This is
worth stating plainly, because a file in Salesforce is reached through the record it is attached
to, not through the record it is about.

| Person | What they hold | Can they open a receipt PDF |
|---|---|---|
| Maria, who configures BarnCRM | BarnCRM Admin, plus Fundraising Admin | Yes |
| David, who enters the gifts | Fundraising Staff, which includes Fundraising Staff Access | Yes |
| Tom, on the board | Read Only, plus Fundraising Read Only | Yes, read only |
| Priya, who coordinates volunteers | Team Member, and no Fundraising set | No |
| Sam, in programs | Team Member, and no Fundraising set | No |

Priya and Sam can open the donor's household and the donor's contact record, because that is
their job. What they cannot open is the receipt or the year-end statement, because a receipt PDF
is attached to the **Receipt** record and, for a single gift receipt, to the **Gift**, and both
of those need a Fundraising permission set. It is deliberately not attached to the household or the
contact: attaching it there would have handed every donor's tax history, and your organization's
tax identification number, to everyone who can read a contact.

So to find a donor's receipt, open the donor, then the **Receipts** related list, then the receipt,
then the file on it. If somebody says they cannot see receipts on a donor's record, that is this,
and the fix is a Fundraising permission set, which you give them under "Extra Permissions" below.

Nobody can edit or delete a receipt PDF, whatever they hold. See
[Receipts and year-end statements](receipts.md).

## How to Turn It On

There is nothing to turn on. Access is part of BarnCRM Core and appears in BarnCRM
Settings as soon as the package is installed.

The person who installs BarnCRM is given the BarnCRM Admin role automatically, at
install and again at every upgrade, so there is always at least one person who can use this
page. If that person was you, you can start straight away.

Three things control who can use the page:

1. You need the Manage BarnCRM Settings permission, which comes with the BarnCRM Admin
   role. Anyone without it sees no role holders, only a notice explaining why: who holds
   which role is for the people who manage access.
2. To give or remove a role or an extra permission you also need Salesforce's **Assign
   Permission Sets** (or **Manage Users**) permission. A system administrator has it already. A BarnCRM Admin who is not a system
   administrator gets it from the optional **BarnCRM Access Manager** permission set: in
   Setup, open **Users**, choose the person, and under **Permission Set Assignments** add
   **BarnCRM Access Manager**. Assign Permission Sets is a Salesforce-wide permission: whoever
   holds it can also assign any permission set in Setup, not only the BarnCRM roles, so give
   it only to people you trust with that. It is in no role because only a full Salesforce license can
   hold it; a user with a **Salesforce Platform** license cannot be given it, so in that case
   a colleague with a Salesforce license gives the roles. Everything else in BarnCRM Settings
   works on a Platform license. The same permission lets the
   [Module Manager](module-manager.md) give you a module's admin set when you turn it on.
   Without it, the page shows who holds each role and extra permission, the **Give Access**
   button is disabled, the extra permission picker and the **Remove** buttons are hidden, and a
   notice says why: "You can see who has each role and extra permission but not change
   them.", followed by where the permission comes from.
3. The person you are giving a role to must already be a Salesforce user with a license.
   Creating users is one of the few things Salesforce does not let an app do for you, so
   that step happens in Setup. See "What still needs Setup" below.

Giving the extra permissions (see "Extra Permissions" below) needs the same two
permissions as giving a role.

## A Five-Minute Walkthrough

Maria has just hired David to run a program. His Salesforce user already exists.
Here is how she gives him access, checks it, and takes it away again.

1. Open the BarnCRM app and click the **BarnCRM Settings** tab.
2. In the left navigation, choose **Access**. You see a card for each role (four with Fundraising,
   three without), each with a short description and the people who currently hold that role. On a fresh install only your
   own name appears, on the **BarnCRM Admin** card.
3. In the **Find a person** box, type `David`. Matching active users appear as you type,
   each with their name and email address so you can tell two Davids apart.
4. Choose **David Okafor**.
5. Choose the role **Team Member** and click **Give Access**. A confirmation asks you
   to confirm the person and the role. Click **Give Access** again.
6. A message says "David Okafor now has the Team Member role." David's name appears
   on the Team Member card, and the number in brackets beside the role name goes up
   by one. Under the buttons, BarnCRM says whether David also has the
   [standard access](#barncrm-tells-you-what-is-missing) the role needs, and how to give what is
   missing.
7. Once nothing is missing, David can sign in and see households and contacts. He does not see
   BarnCRM Settings, because that belongs to the BarnCRM Admin role. If your org has Fundraising, he
   does not see gifts yet either: for that he also needs **Fundraising Staff Access**, which you give him
   on this page under "Extra Permissions" below (or give him the Fundraising Staff role,
   which includes it).
8. To take the role away, find David's name on the Team Member card and click
   **Remove**. Confirm, and a message says "David Okafor no longer has the Team Member
   role." His name disappears from the card.

A person can hold more than one role. Giving David the Read Only role as well
does not remove Team Member, and removing one role leaves the other in place. Giving someone a
role they already have changes nothing and reports no error.

## Extra Permissions

A few BarnCRM features are in no role on purpose, because most people should not have them,
and a module's own permission sets cannot be in a Core role. You give them to a person on this
page too, alongside their role, under **Extra Permissions**. You never need Setup for them.

Core's seven are always listed:

| Extra permission | What it lets the person do |
|---|---|
| BarnCRM Record Finder and Export | Build, run, save and export Record Finder queries and use Org Optimizer's Data Quality checks, seeing only the records the person can already see. BarnCRM Admin already includes it. |
| BarnCRM Bulk Editor | Set, clear or copy fields on many records at once from a Record Finder query, with undo. Includes Record Finder and Export, so nothing else is needed. |
| BarnCRM Bulk Delete | Delete many records at once from a Record Finder query, with undo from the Recycle Bin. Includes Record Finder and Export, so nothing else is needed. Marked with a warning. |
| BarnCRM Erase People | Erase a person on their request (the right to be forgotten), which cannot be undone. Marked with a warning. |
| BarnCRM Duplicate Manager | Review suggested duplicate people and households, including reading the **Review** list on the Duplicate Manager tab (scanning, dismissing and merging there stay with BarnCRM Admin). Works only for people with a Sales Cloud or Service Cloud license. |
| BarnCRM Metadata Admin | Save changes on the Lists You Can Add To panel of BarnCRM Settings and in matching logic, which change the org's configuration. BarnCRM Admin already includes this, so it is only for someone who is not a BarnCRM Admin. |
| Sample Data | Open the **Sample Data** tab and see what sample data is loaded. Loading and removing it also need **Manage BarnCRM Settings**. BarnCRM Admin already includes it, so it is only for someone who is not a BarnCRM Admin. |

A module's sets are listed after them, only where that module is installed:

| Extra permission | Module | What it lets the person do |
|---|---|---|
| Volunteers Coordinator | Volunteers | Approve, reject and correct everyone's volunteer hours, and manage skills, requirements and onboarding steps, on top of what the person's role gives. |
| Fundraising Admin | Fundraising | Configure giving and fix mistakes: funds, appeals, gifts, refunds and write-offs, including deleting a record entered by accident. Every BarnCRM Admin gets it automatically. |
| Fundraising Staff Access | Fundraising | Enter gifts, record refunds, and set up funds and appeals, without deleting anything. Run reports and view dashboards. The Fundraising Staff role already includes it. |
| Fundraising Read Only | Fundraising | See gifts, funds, appeals and receipts without changing them. Run reports and view dashboards. |
| Salesforce Records Sync | Fundraising | Open Campaign Sync, Opportunity Sync and Gift Transaction Sync (the Connections section of Fundraising Settings) and edit the IDs they keep. Creating Campaigns, Opportunities or Gift Transactions also needs that object's access in Setup (and, for Campaigns, the Marketing User box on the person's user). |
| Accounting Export | Fundraising | Download gifts as a CSV file for your accounting system and mark them posted. Reads the gift fields the file shows, so it needs no other Fundraising set beside it. Which gifts appear still follows your org's sharing. |
| Inbound Gifts | Fundraising | For an integration, flow or AI assistant user only: record gifts another system sends, through the Inbound Gift API or the Record Inbound Gift action. It needs nothing else from BarnCRM. |
| Archive Admin | Admin and Data Management | See records archived to the big object ([Archive Rules](archive-rules.md#who-can-see-archived-records)) on the Archive and Backup tab, for someone who is not a BarnCRM Admin; the Data Manager tab comes with it, for its Archived Records tile. Each archived record shows every field the person who archived it could read. With BarnCRM Bulk Delete too, run archive rules and restore records. Nothing else of BarnCRM Admin. |

The other module and tool sets (Volunteers Admin, Staff and Read Only, Rollup Builder, Payments,
Org Optimizer Admin and Org Optimizer, and every other module's) are not listed, because they follow the roles
automatically (see the top of this page; Org Optimizer Admin goes to BarnCRM Admin holders, Org
Optimizer to Team Member, Read Only, Record Finder and Export, Bulk Editor and Bulk Delete holders):
removing one here would only be undone by the nightly Role Access Check. The same holds for Fundraising Admin given to
a BarnCRM Admin.

These are the only permissions this section gives. It never lists or assigns any other
permission set in your org, including one you created yourself with the same name as one of
these.

To give one:

1. In the **Find a person** box, find and choose the person, as for a role.
2. In **Extra permission**, choose the permission. Its sentence from the table above appears
   under the picker. For Bulk Delete and Erase People a warning appears as well: "This
   permission lets the person remove data. Give it only to someone you trust to do that."
3. Click **Give Permission**, and confirm. The confirmation repeats the warning. A message says,
   for example, "Priya Nair now has the BarnCRM Erase People permission."

Each extra permission has its own card below the roles, listing who has it, with a **Remove**
button beside each name. Removing it leaves the person's roles in place.

A card lists only people given the permission directly. Someone who has it through a role (every
BarnCRM Admin has Record Finder and Export) is not listed, and removing it here could not take it away.

If Salesforce refuses one person, usually because their license does not allow what the
permission grants (Duplicate Manager on a Salesforce Platform license, for example), the page says
so by name: "Priya Nair could not be given BarnCRM Duplicate Manager. Their Salesforce license
may not allow what it grants. Salesforce said: ..." followed by Salesforce's own reason. The same
message is written to the Error Log. Removing works the same way: a person Salesforce will not
let you remove it from is named with the reason ("BarnCRM Bulk Editor could not be removed from
Priya Nair. Salesforce said: ..."), and the others are still removed. Nothing is written to the
Error Log when it works.

## Tool Tabs

The tool tabs come with the role or extra permission that opens the tool:

| Tab | Shown to holders of |
|---|---|
| Data Manager | BarnCRM Admin, Record Finder and Export, Bulk Editor, Bulk Delete |
| Super Importer | BarnCRM Admin |
| Record Finder | BarnCRM Admin, Record Finder and Export, Bulk Editor, Bulk Delete |
| Bulk Editor | BarnCRM Admin, Bulk Editor, Bulk Delete |
| Duplicate Manager | BarnCRM Admin, Duplicate Manager, Metadata Admin |

Every BarnCRM role shows the BarnCRM app and the Households tab, and BarnCRM Admin also shows
BarnCRM Admin Console. A tool's tab shows even while the tool is turned off in BarnCRM Settings:
its page then says the tool is off, names the switch that turns it on and the BarnCRM Settings
section it is in, and gives anyone who holds Manage BarnCRM Settings an **Open BarnCRM Settings**
button that goes straight to that section.

The one tab BarnCRM gives itself is the account tab the **Tab people use for organizations** setting chooses (see
[BarnCRM Settings](barncrm-settings.md#tab-people-use-for-organizations)). Its two sets are never listed on this
page, grant nothing but the tab, and need nobody to hold Assign Permission Sets.

## What Still Needs Setup

BarnCRM can give a person a role, but it cannot create the person or hand out a
Salesforce license. Only Salesforce Setup can do that, because licenses are billed and
managed by Salesforce rather than by an installed app.

So the order is always: create the user in Setup first, then give them a role here.

The **Create a User in Setup** link on the Access page opens the Users page in Setup in a
new tab. The address it opens is:

`/lightning/setup/ManageUsers/home`

Create the user with a Salesforce Platform or Salesforce license, save, then come back to
Access and search for their name.

If you add people often, you can skip the second step: a Salesforce user access policy can
give every new user with your staff profile a BarnCRM role the moment the user is created.
The **Set Up Automatic Access** link at the bottom of the Access page opens
[Automatic access](automatic-access.md), which has the exact policy to create in Setup.

## Common Mistakes

**You cannot find the person in the search box.** The search only shows active users. If
you just created the user, check that you saved it and that the Active checkbox is ticked.
If someone has left and you deactivated them, their name will not appear here, which is
correct: a deactivated user cannot sign in at all, so there is no role to remove.

**You gave someone a role and they still cannot see anything.** A role controls what a
person can do inside BarnCRM. It does not sign them in. Check that the person has a
Salesforce license in Setup, and that they are opening the BarnCRM app rather than
another app. If they see the app but no records, the records may be private and simply
owned by someone else, which is a sharing setting rather than a role.

**A person with a role sees "Access to entity 'Contact' denied", or empty lists of people.**
Where BarnCRM was installed as packages, the role does not carry access to accounts, contacts
or other standard Salesforce objects: your org gives it. See
[Troubleshooting](troubleshooting.md#a-person-with-a-barncrm-role-cannot-see-or-edit-people-households-or-organizations)
and the [standard access each role needs](#standard-salesforce-access-each-role-needs).

**You see "This role is still being prepared. Wait a moment, reload the page, and try
again."** Salesforce rebuilds a role in the background whenever it changes, for example
just after the package is installed or upgraded, and it cannot hand the role out while that
rebuild is running. It usually finishes in under a minute. If you still see the message
after ten minutes, open the Error Log tab and include what it says in a
bug report on GitHub (see [SUPPORT.md](../../SUPPORT.md); remove names, emails and amounts
first).

**The Error Log says the BarnCRM Admin role was still being prepared at install.** The
entry reads "Warning: the BarnCRM Admin role was still being prepared after {0} attempts,
so it was not given to the person who installed BarnCRM. They already have the BarnCRM
Admin permission set, so BarnCRM Settings works. To finish, open BarnCRM Settings, then
Access, and give them the BarnCRM Admin role.", with the number of attempts in place of
{0}. Do what it says: on this page, give the installer the BarnCRM Admin role.

**You edited one of the shipped roles in Setup and now an upgrade has undone your change.**
The shipped roles (three with BarnCRM Core, and Fundraising Staff with the Fundraising module)
are replaced on every upgrade, so any change you make to them is lost. That is deliberate: it is what keeps the roles correct for you. If
your organization needs something extra, create your own permission set in Setup for just
that extra piece and assign it alongside the role. Your own permission sets are never
touched by an upgrade.

**You granted only the Manage BarnCRM Settings permission and saving a setting fails.**
The permission is what opens the settings console, but it is not the whole of what a save
needs: every setting that changes is written to a Setting Change record, so that the org can
answer who changed what and when, and that record is written as you rather than by the
package. Give the person the BarnCRM Admin role, which carries both. If your organization
builds its own permission set instead of using the role, it needs Create on Setting Change
and edit access on its five fields alongside the permission.

**You removed the BarnCRM Admin role from yourself.** The page will not let you remove
the last person holding BarnCRM Admin, and it warns you before you remove that role from
your own account. If you lose it anyway, anyone else with the BarnCRM Admin role, or a
Salesforce System Administrator working in Setup, can give it back to you.
