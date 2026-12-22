# Troubleshooting

## What It Does

This page lists problems people run into after installing or setting up BarnCRM, each as what
you see, why it happens and how to fix it. Find the entry that matches what you see. Each entry
stands on its own, under its own heading.

## How to Use It

1. Match what you see to an entry's **What you see**. The error text is quoted as Salesforce or
   BarnCRM shows it.
2. Read **Why it happens** to confirm the entry fits your org.
3. Follow **How to fix it**. Every fix is something an admin can do in a few minutes.

If nothing here matches, open the Error Log tab and include what it says
in a bug report on GitHub (see [SUPPORT.md](../../SUPPORT.md); remove names, emails and amounts
first).

## Entries

### A Person With a BarnCRM Role Cannot See or Edit People, Households or Organizations

**What you see.** Someone you gave a BarnCRM role (Team Member, Read Only, BarnCRM Admin or
Fundraising Staff) cannot work with people or households. For example:

- An error that says "Access to entity 'Contact' denied" or "Access to entity 'Account' denied".
- Empty lists of people, households or organizations, although the records exist.
- A Record Finder query that returns nothing for a query that returns records for you.
- Access Manager refusing to give a role or an extra permission, or the Access page showing the
  cards with no buttons, for someone who holds BarnCRM Access Manager.
- Reports or dashboards missing for someone who holds a Fundraising or Volunteers permission set.

**Why it happens.** Accounts, contacts, reports and Setup pages belong to Salesforce, not to
BarnCRM. Salesforce does not carry standard object access, standard field access or user
permissions (such as View Setup and Configuration, Assign Permission Sets or Run Reports) inside
a packaged permission set. So a BarnCRM role brings BarnCRM's own objects, fields and permissions,
and the access to Salesforce's own records has to come from your org. A person on a profile that
gives little, such as Minimum Access - Salesforce, has none of it. An org where BarnCRM was
deployed from its source is not affected: there the roles carry this access themselves.

**How to fix it.** Give the person the standard access their role needs through your org's own
profile or permission set:

1. On the **Access** page, give the person the role they already have. Nothing changes, and
   BarnCRM lists the standard access they lack with the Setup steps that give it
   ([BarnCRM tells you what is missing](access.md#barncrm-tells-you-what-is-missing)). The full
   list is under [the standard access each role needs](access.md#standard-salesforce-access-each-role-needs).
2. In Setup, Permission Sets, create one permission set per role (for example "Team Member
   Standard Access") with exactly that access, or add it to the profile your staff share.
3. Assign the permission set to the person, alongside the role. An
   [automatic access](automatic-access.md) policy can assign it to new users together with the
   role.

Your own permission sets are never changed by a BarnCRM upgrade, so this is done once.

### Log a Call, New Task or New Event Is Missing From a BarnCRM Record Page

**What you see.** A household, gift, grant, program or other BarnCRM record page has no **Log a
Call**, **New Task** or **New Event** button in its action bar, while other buttons such as
**Edit** are there. Org Checkup may also report **BarnCRM Layouts Are Missing Activity
Actions**.

**Why it happens.** Salesforce cannot install a packaged page layout that lists these standard
actions, so BarnCRM's layouts arrive without them and BarnCRM adds them in your org after the
install. That happens when Turn On BarnCRM finishes, for the modules installed then. A module
installed later, or a layout where someone removed the actions, does not get them on its own,
and a BarnCRM upgrade never puts back an action you removed. Adding them also needs **Deploy
Metadata from Non-Certified Package Versions via Apex** turned on in Setup, Apex Settings, until
BarnCRM has passed Salesforce's security review.

**How to fix it.**

1. In Setup, Apex Settings, check that **Deploy Metadata from Non-Certified Package Versions via
   Apex** is on.
2. Open [Org Checkup](health-check.md), find **BarnCRM Layouts Are Missing Activity Actions**,
   and choose **Add Activity Actions**. It adds only the actions each named layout lacks.
3. Wait two minutes and reload the record page. If the buttons are still missing, open the
   **Error Log** tab and look for an **Activity actions** entry.

If you removed an action on purpose, leave the finding as it is; it is information only. To add
the actions by hand instead, use Setup, Object Manager, the object, Page Layouts, under
**Mobile and Lightning Actions**.

### Every User Can Change BarnCRM Settings or Erase People

**What you see.** People who hold no BarnCRM Admin role can open BarnCRM Settings, erase people,
bulk delete records or use other admin tools. Org Checkup reports **BarnCRM Permissions on
Profiles**, naming profiles such as Standard User.

**Why it happens.** BarnCRM was installed with **Install for All Users**. That choice gives every
profile in your org all of BarnCRM's custom permissions, so everyone becomes a BarnCRM admin.
BarnCRM is designed to give access through its roles (permission sets) instead. An install cannot
take the permissions off profiles, so **Finish Setup** does it once, as the administrator who
finishes it, for every profile except System Administrator. System Administrator also loses the
few permissions BarnCRM gives nobody by default, such as Override Receipt Lock: give those person
by person. A module installed for all users
after that, or a BarnCRM permission added to a profile by hand, leaves the permissions on the
profile, and Org Checkup reports them.

**How to fix it.**

1. Open [Org Checkup](health-check.md), find **BarnCRM Permissions on Profiles**, and choose
   **Remove From Profiles**. It removes only the BarnCRM permissions on the profiles it names, and
   leaves System Administrator alone.
2. Wait a minute and run Org Checkup again; the finding is gone.
3. Make sure the people who need BarnCRM hold the right role (see [Access](access.md)).

To remove them by hand instead: in Setup, open
**Profiles**, the profile, **Custom Permissions**, **Edit**, and remove the BarnCRM ones (the
ones named Manage BarnCRM Settings, Erase People, Bulk Delete Records and so on), then save.

When you install a BarnCRM package, choose **Install for Admins Only** (see
[Installing BarnCRM](installing.md)).
