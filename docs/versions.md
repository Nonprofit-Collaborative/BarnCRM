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
| BarnCRM Core | 1.0.0.11 | Beta | 2026-12-16 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005YWLxAAO), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005YWLxAAO) |
| BarnCRM Nonprofit | 1.0.0.6 | Beta | 2026-12-16 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005YWiXAAW), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw000005YWiXAAW) |
| BarnCRM Forms and Portals | 1.0.0.5 | Beta | 2026-12-12 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FDVAA2), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FDVAA2) |
| BarnCRM Events | 1.0.0.5 | Beta | 2026-12-12 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FGjAAM), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FGjAAM) |
| BarnCRM Memberships | 1.0.0.5 | Beta | 2026-12-12 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FILAA2), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FILAA2) |
| BarnCRM Projects | 1.0.0.5 | Beta | 2026-12-12 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FJxAAM), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FJxAAM) |
| BarnCRM Integration Builder | 1.0.0.5 | Beta | 2026-12-12 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FLZAA2), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FLZAA2) |
| BarnCRM Admin and Data Management | 1.0.0.5 | Beta | 2026-12-13 | [Developer org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FNBAA2), [Sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tiw0000058FNBAA2) |
