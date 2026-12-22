# Versions

Every BarnCRM package has one version number, and all packages start at 1.0. A package's number
changes only when that package changes. Beta versions come before the first released version of
a package. A Beta version is for sandboxes and test orgs; a Released version is ready for
production.

How versions are delivered and what an upgrade does: [Upgrades](admin-guide/upgrades.md). What
each version contains: [Version Notes](version-notes.md). How to install: [Installing
BarnCRM](admin-guide/installing.md).

Install Core first; every other package needs it and installs after it in any order. Salesforce
installs a Beta package only in a sandbox, a Developer Edition org or a scratch org, and a Beta
cannot be upgraded: a newer Beta means uninstalling the one you have, which deletes BarnCRM's
records in that org. Before installing, follow the steps in [Installing
BarnCRM](admin-guide/installing.md#installing-a-barncrm-package) (the Apex setting for
non-certified packages, and **Install for Admins Only**). The same links, with the steps, are on
[barncrm.com/beta](https://barncrm.com/beta/).

| Package | Version | Kind | Date | Install link |
|---|---|---|---|---|
| BarnCRM Core | 1.0.0.13 | Beta | 2026-12-22 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005gN8bAAE), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005gN8bAAE) |
| BarnCRM Nonprofit | 1.0.0.8 | Beta | 2026-12-22 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivPVAAY), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivPVAAY) |
| BarnCRM Forms and Portals | 1.0.0.7 | Beta | 2026-12-22 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivR7AAI), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivR7AAI) |
| BarnCRM Events | 1.0.0.7 | Beta | 2026-12-22 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivULAAY), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivULAAY) |
| BarnCRM Memberships | 1.0.0.7 | Beta | 2026-12-22 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivXZAAY), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivXZAAY) |
| BarnCRM Projects | 1.0.0.7 | Beta | 2026-12-22 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivZBAAY), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivZBAAY) |
| BarnCRM Integration Builder | 1.0.0.7 | Beta | 2026-12-22 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivanAAA), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ivanAAA) |
| BarnCRM Admin and Data Management | 1.0.0.7 | Beta | 2026-12-22 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ive1AAA), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005ive1AAA) |
