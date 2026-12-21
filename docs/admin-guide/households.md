# Households

**Package:** Core

## What It Does

A household is the group of people you treat as one: one mailing, one letter, one shared
history. BarnCRM creates a household for every new person you add,
in either way of belonging to a household and whichever record your org stores people on,
keeps track of who belongs to it, and keeps the member count right when people join, move,
or leave.

You never have to create a household by hand, and you never have to remember to fix a
count after a change.

**Households BarnCRM creates are saved past your org's Account duplicate rules.** A household
is named from its members, so two Garcia families give two households that look alike without
being duplicates, and a blocking Account duplicate rule would otherwise refuse the household
and, with it, the save of the person you were adding. A rule set to report still reports them,
and BarnCRM's duplicate review lists them like any other account, so you can merge real
duplicates there. A household account saved directly, from the Accounts tab or a data loader,
is checked by your rules as usual.

## How to Turn It On

Households belong to the **Households** feature. Turn it on in Turn On BarnCRM, the first step of Getting Started, or later
by ticking **Turn on households** on **People and Households** in BarnCRM Settings and saving.
Untick it to stop household upkeep again. Everything you can change is on the BarnCRM
Settings page, so nobody needs to open Salesforce Setup.

In an org with NPSP, Households cannot be turned on while NPSP households are in use (NPSP
still creates household accounts, or some are not yet adopted). The save says why;
[Adopting Your NPSP Households](npsp-households.md#then-turn-on-households) gives the
steps.

**The Household record type and the Households tab.** BarnCRM installs one Account record
type, **Household**. Setup lists it on every install, because a package cannot leave out a
record type it ships, but BarnCRM never gives it to anyone, so nobody is ever offered it when
creating an account and your users' record type choices stay as they were. Households are
made only by BarnCRM: automatically for new people, with **New Household** on BarnCRM Home,
and by merge and split. Staff open and edit a household like any account. Do not add the
Household record type to profiles or permission sets yourself: anyone who has it, and whose
profile has no default Account record type, gets Household for every account they create.

The **Households** tab comes with every BarnCRM role (Admin, Staff or Read Only). Staff create
households with **New Household** on BarnCRM Home, not the standard **New** button.

Organizations are the accounts of the record type chosen in **Record type for organizations**
on **General**: one of your own, or BarnCRM's own **Organization** where your org has none (see
[BarnCRM Settings](barncrm-settings.md#record-type-for-organizations)), so your own business
record type keeps working.

1. Open the **BarnCRM Admin Console** app and click the **BarnCRM Settings** tab.
2. Click **People and Households** in the left navigation.
3. Check the four settings and change any that do not match how you work. The first two are
   in the **People** box, the other two in the **Households** box. Each setting's info icon
   explains it.

| Setting | Ships as |
|---|---|
| How people belong to a household (the simple way, one household per person, or the flexible way, more than one household with the history of who belonged when) | The simple way. Until somebody chooses, the console shows **One household per person (simple)** as selected, and saving other settings leaves it that way |
| Create households automatically | On |
| Delete households left empty | Off |
| Keep households of deleted people | Off, so the nightly tidy-up runs ("I deleted the last person" under Common Mistakes) |

4. Click **Save**. The change applies to the next record anyone saves.

Choose the flexible way if you need one person in two households: a child of divorced
parents, or a student with a family address and a campus address. The rest of the product
behaves the same either way, so it is safe to start simple. Change your mind early, though:
each way keeps its own record of who belongs where, and the other way cannot see it, so
once people are in households BarnCRM refuses the switch and tells you how many people
it would affect. BarnCRM does not move people from one way to the other.

### People Added While Households Was Off

Each time **Turn on households** is ticked (in Turn On BarnCRM or on **People and Households**),
BarnCRM gives a household to every person added while it was off, in the background, usually
within a few minutes, exactly as it would have when they were saved. In the flexible way that
includes people stored as accounts. A person who already belongs to a household is left in it,
and nobody is caught up while **Create households automatically** is off.

## A Five-Minute Walkthrough

Maria does this from the sample data.

1. Open the **BarnCRM Console** app and click the **Contacts** tab.
2. Click **New** and enter the first name `Maria` and the last name `Garcia`. Leave the
   household blank. Click **Save**.
3. Look at the household field on the new person. It is filled in, and the household is
   called **The Garcia Family**. Maria did not create it.
4. Click through to the household. The **Members** panel lists Maria, and the member count
   reads 1.
5. On the Members panel, click **Add Member** and enter the first name `Wei` and the last
   name `Lee`. Click **Save**.
6. Refresh the household. The name now reads **Garcia and Lee Household** and the member
   count reads 2.
7. Open Wei's record, check **Deceased**, and save. Return to the household: the greetings
   no longer mention Wei.
8. Back on the Members panel, use **Move to Another Household** on Maria and move her to
   any other household. Return to the first household: it is still there, with nobody in
   it and a member count of 0, because **Delete households left empty** ships off. It keeps the
   name and greetings it had last, so a report still shows which family it was. Switch that
   setting on in BarnCRM Settings if you would rather it were removed, and the next household
   left empty is.

That is the whole lifecycle: created for you, named for you, counted for you, and tidied
up for you if you ask.

To start from the household instead of the person, click **New Household** on BarnCRM
Home. BarnCRM creates the household straight away, with a placeholder name that the naming
automation replaces once you add a member, and opens it. There is no record type to choose
and no name to invent.

The walkthrough reads the same in the flexible way of belonging, with one difference at
step 3: the household is not shown in the household field on the person, because in that
mode membership is a record of its own. Open the household from the **Households** tab, or
from the Household panel on the person, and everything from step 4 on is identical. (On a
person account the panel is there once you add it to the page: see "The Household panel on
a person" in [Household members](household-members.md).)

## If Your Org Stores People as Accounts

Some orgs store each person as an account (Salesforce calls this Person Accounts) rather
than as a contact. Households work there too, with one difference:
choose the flexible way of belonging to a household. It is the only mode that can hold a
person who is stored as an account, and BarnCRM selects it for you when it is installed
and notices your org is shaped that way. It does that only when nobody has chosen a way of
belonging yet: if you chose the simple way on purpose, because your org has Person Accounts
switched on but stores everyone as a contact, an install leaves your choice
alone, and Org Checkup warns you if people stored as accounts appear later. The Households
step of [Getting Started](getting-started.md) says in one sentence what BarnCRM found: Person
Accounts, NPSP, or a fresh org.

In the flexible way, a new person stored as an account gets a household of their own when
they are saved, as a contact does, and is its primary member. In the simple way a person
stored as an account is given no household, on save or when Households is turned on.

In the flexible way a contact's account can be an employer, so it is not the household by
itself. When you save a new contact whose account is a household, though, BarnCRM joins them
to that household with a membership record, so they are counted and named there and are not
given a second household. A contact saved against an organization is not joined to it.

**Create households automatically** answers the question for everybody, contacts and
accounts alike. If your org groups people another way and does not want a household
appearing for each person, turn it off. Org Checkup tells you the state you are in, so it is
a choice rather than a surprise.

Everything else reads the same: the same member counts, the same names and greetings, and
the same Members panel. A household is still its own record, never a person.

## Common Mistakes

**"Where is the full list of households?"**
The Households and Organizations tabs open the standard Account list page with the packaged
**Households** and **Organizations** list views and the list view menu, which also holds
**My Households** and **My Organizations**. Build more lists in Salesforce as usual.

**"We would rather use the standard Accounts tab."**
Set **Tab people use for organizations** on **General** in BarnCRM Settings: see
[Tab People Use for Organizations](barncrm-settings.md#tab-people-use-for-organizations). The Households tab stays with every
BarnCRM role.

**"There is no Households tab."**
The tab comes with a BarnCRM role. Someone without one does not get it: give them a role on
the Access page.

**"Nobody can choose Household when creating an account."**
That is by design. Create households with **New Household** on BarnCRM Home, or add a person
and let BarnCRM make their household. An account can't be changed to Household either.

**"Every new account someone creates turns into a household."**
Someone gave that person the Household record type in a profile or permission set, and their
profile has no default Account record type. Remove the Household record type from them.

**"I added a person and no household appeared."**
Either **Create households automatically** is off, or the person already belongs to a
household: you filled the household in yourself when you created them, or a membership
record already joins them to one. Turn the setting back on in BarnCRM Settings, then open
the person and pick or create a household. Org Checkup reports the setting being off as a
red finding, with a button that turns it on.

**"I cannot change how people belong to a household."**
The two ways of belonging keep separate records of who is in which household, and each is
invisible to the other. Switching with people already in households would make their
households read as empty, or leave the people belonging nowhere, so BarnCRM refuses
and tells you how many people it would affect. If the setting was changed some other way and
Org Checkup reports household members it cannot see, switch back to the way of belonging the
records were made in.

**"A household with nobody in it was not deleted."**
**Delete households left empty** removes a household when the last person moves out or is erased, with two
exceptions, both on purpose:

- A household that still has gifts or other records credited to it (with Fundraising, its
  gifts and pledges; with Volunteers, its volunteer hours) is kept, so that history always has
  a household. This is the ordinary outcome when someone with a giving or volunteering history
  moves out on their own, so it is not written to the Error Log. Leave it in place to keep its
  history together, or merge it into another household to combine the history with theirs.
- A household that any other record still points at is left alone, because deleting it would
  delete those records too: tasks, events, opportunities, files, notes, relationships, any other
  record, whichever product made it, and in the flexible way of belonging a person whose account
  is still that household. It checks the same records the nightly tidy-up checks, except the
  past memberships of the people who moved out, which go with the household. BarnCRM writes an
  Info entry in the Error Log naming it. In an org that also runs Salesforce Nonprofit Cloud
  this happens most often because the household is a second record attached to the same
  account and its members are held where BarnCRM cannot count them. Open the household, check
  what else is using it, and delete it by hand if you are sure. When a very large change leaves
  too little room to check, the households it emptied are kept and one Info entry says how many.

If the setting is off, keeping empty households is a reasonable choice. Delete one by hand, and
turn the setting on if you want it done for you next time.

**"I deleted the last person and the household is still there."**
Deleting people never deletes their household straight away: deleting the household too would
empty those people out of the Recycle Bin, and you could not restore them. If you meant to
remove both, delete the household by hand.

Unless **Keep households of deleted people** is on, a nightly tidy-up comes back for the
household once nobody who belonged to it is left in the Recycle Bin (the Recycle Bin empties
itself after 15 days, or sooner if someone empties it). It then moves the household to the
Recycle Bin, where you can still restore it. The household's own addresses go to the Recycle
Bin with it, and the import that created it keeps its record. It leaves the household alone
when anything else is still linked to it: gifts, pledges, relationships, tasks, files, the
past membership of someone who moved out (or was erased), or any other record, whichever
product made it. Those households stay on the "households with nobody in them" lists in
Org Checkup and Org Optimizer's Data Quality for you to review. Households a merge or a move
emptied are never part of it. Schedule it with Org Checkup's **Nightly Jobs Are Not
Scheduled** fix.

**"The member count looks wrong."**
The count includes current members only. In the flexible membership mode, a person whose
membership has an end date of today or earlier has left the household and is not counted.
The Members panel lists current members only and shows no dates, so somebody who has left
is simply absent from it.

**"The primary contact went blank when I moved someone out."**
That is deliberate. The primary contact has to be somebody who is still in the household,
so when that person leaves, BarnCRM clears the field. It does not choose a replacement for
you: click **Make Primary** on the right person in the household's **Members** panel. In the
flexible way of belonging the field always follows the member marked primary, so that panel
is the only place to change it.

**"I moved someone and their history stayed behind."**
That is deliberate. Moving a person moves the person, not the history of the household
they left (with Fundraising, that includes the household's gifts). Use merge on the household
record page when you want to combine two households and their history.

## Field Reference

For report builders only. Maria never needs this to use the feature.

| Where | Field label | Purpose |
|---|---|---|
| Household | Member Count | Current members of this household |
| Household | Primary Contact | The person named when only one person can be. Cleared when that person leaves the household. In the flexible way of belonging it follows the member marked primary, and a person account appears as its person contact |
| Household | Anniversary | A household date you steward, most often a wedding anniversary |
| Household | Emptied By Deletion | The day the last person in this household was deleted. Cleared when someone joins again. Only households with this date are considered by the nightly tidy-up. Clear it to keep one household |
| Person | Household Role | Head, Spouse or Partner, Child, or Other |
| Household Member | Start Date and End Date | When the person joined and left (flexible mode only) |
