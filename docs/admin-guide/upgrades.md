# Upgrades

## What It Does

This page says how a new BarnCRM version reaches your org, what it will and will not do when it
arrives, and how to see which version you have. It applies to the managed packages. A source
install is upgraded a different way, described in
[Installing BarnCRM](installing.md#upgrading-a-source-install).

## How Versions Are Delivered

> **A Beta cannot be upgraded to a later Beta.** Salesforce does not allow it. To take a newer
> Beta, uninstall the package, which deletes BarnCRM's records, and install the newer Beta. Use
> Betas only in test orgs (a sandbox, a scratch org or a Developer Edition org) whose data you
> can lose. The rest of this page describes upgrades between released versions.

- **You install upgrades yourself.** Each version is installed from its install link, listed on
  the [Versions](../versions.md) page. Install it in a sandbox first, look around, then install
  it in production when you are ready. Choose **Install for Admins Only**, as for the first
  install ([Installing BarnCRM](installing.md#installing-a-barncrm-package)).
- **Push upgrades are rare and small.** A push upgrade installs itself in your org without
  anyone clicking. BarnCRM uses one only for a patch version that fixes a bug or a security
  issue. A push upgrade never adds a feature and never changes how a feature works.
- **A push upgrade is announced first.** The announcement says what the patch changes, and
  comes at least seven days before the push (a security fix may be pushed sooner, with the
  announcement made at the same time). Announcements are posted in the
  [Version Notes](../version-notes.md) and on the [Versions](../versions.md) page.

## What an Upgrade Never Does

- It never deletes your data: no record, file or field value.
- It never turns on a feature that is off. A module you paused stays paused, and a new feature
  starts off until you turn it on in **BarnCRM Settings**.
- It never changes your settings. Everything saved in **BarnCRM Settings** keeps its value.

An upgrade does replace the items BarnCRM ships, such as a record page, a permission set or a
flow template, with the new version of them. If you changed one of those, clone it first and
change the clone (see [Installing BarnCRM](installing.md#upgrading-a-source-install)).

## Checking the Installed Version

1. Open **BarnCRM Settings**, then **Modules** in the left navigation. The list shows every
   BarnCRM package and whether it is installed.
2. Click **Open Installed Packages**. Salesforce's Installed Packages page in Setup lists each
   BarnCRM package with its version number.
3. Compare it with the [Versions](../versions.md) page. A higher version there means an upgrade
   is available.

After an upgrade that ships notes, the **What's New** card on the BarnCRM home page lists what
the version contains ([What's New](whats-new.md)).

## A Five-Minute Walkthrough

1. Open **BarnCRM Settings**, **Modules**, then **Open Installed Packages**. Result: each
   BarnCRM package is listed with a version.
2. Open the [Versions](../versions.md) page and find the newest version of Core. Result: you
   know whether you are behind.
3. If you are behind, read the [Version Notes](../version-notes.md) for that version, then
   install it in a sandbox from its install link. Result: the sandbox has the new version and
   your settings are as you left them.
4. Open **Org Checkup** in the sandbox. Result: no new finding.

## Common Mistakes

- **Installing in production first.** Try it in a sandbox, where a surprise costs nothing.
- **Installing for All Users.** It gives every profile BarnCRM's custom permissions. Choose
  **Install for Admins Only**.
- **Editing a shipped item.** An upgrade replaces it. Clone it and edit the clone.
