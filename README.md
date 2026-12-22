# BarnCRM

A free, open source suite of Salesforce managed packages that gives small and medium nonprofits an easy, complete, and trustworthy way to run fundraising, constituents, and programs.

## What this is

BarnCRM is a set of free apps that install into your organization's Salesforce account and turn it into a working nonprofit database. It is built for small and medium nonprofits: roughly $250K to $10M in annual revenue, 2 to 50 staff, one to ten Salesforce users, and no full-time Salesforce administrator. The person who sets it up is a development director, an operations manager, or an executive director who is comfortable with spreadsheets and modern web apps. If that is you (in our documentation we call you Maria), you are the person this product is designed for, and you should not need a consultant to use it.

BarnCRM is one suite of tools that comes in two editions. Both editions have the full core suite of tools: people, households, relationships, addresses, imports with undo, Record Finder and bulk update, duplicate review, Org Checkup, settings and the rest of Core. The **Standard Edition** is that core suite for any Salesforce org. The **Nonprofit Edition** is the Standard Edition plus the nonprofit tools: Fundraising and the other nonprofit modules.

BarnCRM handles the everyday work of a development office: households and the people in them, gifts and the funds they are given to, receipts and year-end statements, importing the spreadsheet you have been keeping, and settings you change on a page in the app rather than in Salesforce Setup. Beyond that core, it is modular, so you turn on only what you use: the nonprofit modules (fundraising, volunteers, programs, grants and more), events, memberships, projects, forms and portals, and connections to other systems come in separate packages. A module that is off does nothing and gives no one access; a package that is not installed leaves nothing behind. It runs on whatever Salesforce licenses you already have, including plain Platform licenses, Sales and Service Cloud, an org with NPSP already installed, and an org on Nonprofit Cloud. It requires no paid add-ons.

Three things matter more to us than shipping features fast. First, the numbers have to be right: giving totals, receipts, and fund balances are the product's reputation, so every rollup shows you when it was last calculated instead of quietly going stale. Second, upgrades must be safe: nothing you configure is overwritten when a new version arrives, and nothing we ship is something you have to clone to use. Third, it is genuinely open: the source is public, the software is free, and no data leaves your Salesforce org (there are no external callouts by default).

BarnCRM is in Beta, released as second-generation managed packages. If you run a nonprofit and this sounds like what you need, install it in a sandbox or a Developer Edition org from the install links on [Versions](docs/versions.md) (steps in [Installing BarnCRM](docs/admin-guide/installing.md)), then open an issue describing how your organization works and what has been painful. If you write code or administer Salesforce, see the contributor section below.

> **Not for production orgs:** BarnCRM is in Beta. We do not recommend installing Beta versions in a production Salesforce org. Use a sandbox, a free Developer Edition org or a scratch org.

## Status

- Beta, as second-generation managed packages. Installable Beta versions exist; none has been promoted for production use.
- Not on AppExchange.
- Governance: the project owner decides (benevolent dictator).

## Packages

BarnCRM is a Core package plus optional module packages that depend on Core. Each package's
README links its Admin Guide pages, feature catalog section and contributor pages.

| Package | Contains | Depends on |
|---|---|---|
| [Core](packages/core/README.md) | People, households, relationships, affiliations and addresses, the BarnCRM apps, BarnCRM Settings, Module Manager, imports, Record Finder and bulk tools, duplicate review, Org Checkup, the Error Log, Governance Hub, Rollup Builder, Payments and Sample Data | (none) |
| [Nonprofit](packages/nonprofit/README.md) | Fundraising, Volunteers, Programs, Logic Model Builder, Grants, and Grantmaking (Scholarships and Awards) | Core |
| [Form Builder and Portals](packages/forms/README.md) | Form Builder (forms staff build, public forms on a Salesforce Site) and Portal Builder (portals on the organization's own website, with the WordPress plugin) | Core |
| [Events](packages/events/README.md) | Events, tickets, registrations, agenda, speakers, sponsorship and check-in | Core |
| [Memberships](packages/memberships/README.md) | Members, membership levels and terms, renewals and reminders | Core |
| [Projects](packages/projects/README.md) | Projects, tasks, time and budgets, requests, and optional professional services tools | Core |
| [Integration Builder](packages/connector/README.md) | Connections to other apps and recipes that move data between them | Core |
| [Admin and Data Management](packages/admindata/README.md) | Org Optimizer, Archive and Backup, Advanced Duplicates, Advanced Reporting and the Migration Assistant | Core |

The [Overview](docs/overview.md) lists every module and what it does.

## Runs on

Supported org shapes. Each is tested from the [Testing Guide](docs/testing-guide/README.md) in scratch orgs and sandboxes:

- Platform only (Salesforce Platform or Lightning Platform Plus licenses, no Opportunity, Campaign, Case, or Lead objects). This is the floor: Core and Nonprofit (Fundraising, Volunteers, Programs, Grants and the rest) all work here.
- Sales and Service Cloud (Enterprise Edition via Power of Us).
- An org with NPSP installed (adopt existing NPSP household accounts, optionally mirror gifts to Opportunities).
- Nonprofit Cloud (Person Accounts likely enabled; household junction mode).

## Install

BarnCRM is in Beta as second-generation managed packages. Each package's Beta version and install link are on [Versions](docs/versions.md); the steps, including install order and the one Salesforce setting to turn on first, are in [Installing BarnCRM](docs/admin-guide/installing.md). [Version Notes](docs/version-notes.md) says what each version contains and [Upgrades](docs/admin-guide/upgrades.md) how upgrades work.

- **Beta packages are for test orgs only** (sandbox, scratch org or Developer Edition). A Beta cannot be upgraded to a later Beta: a newer Beta means uninstalling (which deletes BarnCRM's records) and installing again.
- **Supported:** Enterprise, Unlimited and Developer Edition orgs, including Nonprofit Cloud and Power of Us orgs, and staff on Salesforce Platform or Lightning Platform Plus licenses. **Professional Edition and Platform Starter are not supported** (a Starter user can use only 10 custom objects).
- **Source install:** contributors can also deploy the repository's source to a scratch org or sandbox; those steps, the read-only pre-check and the production validation commands are in [Installing BarnCRM](docs/admin-guide/installing.md#from-source-for-contributors).

## For contributors

```bash
git clone https://github.com/Nonprofit-Collaborative/BarnCRM.git
cd BarnCRM
npm install
scripts/org/create-scratch-org.sh platform-only
npm test
```

Other scratch org shapes: `sales-cloud`, `npsp`, `person-accounts`.

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request; it covers the code rules and the DCO sign-off every commit needs. To propose that BarnCRM work with another product, see [docs/contributor-guide/integrations.md](docs/contributor-guide/integrations.md).

## Documentation

The four documents below are kept current with the newest code on main; each opens with the date and commit it applies to.

- [docs/overview.md](docs/overview.md): Overview. What BarnCRM is, the two editions, and the modules.
- [docs/admin-guide/README.md](docs/admin-guide/README.md): Admin Guide. One page per feature, for the person who sets up and runs BarnCRM.
- [docs/user-guide/README.md](docs/user-guide/README.md): User Guide. Task-by-task steps for staff who use BarnCRM every day.
- [docs/testing-guide/README.md](docs/testing-guide/README.md): Testing Guide. Step-by-step test scripts for checking a build in a test org.

More documentation:

- [docs/barncrm-features.md](docs/barncrm-features.md): the feature catalog, every feature by module.
- [docs/contributor-guide/integrations.md](docs/contributor-guide/integrations.md): how to propose that BarnCRM work with another product.
- [docs/contributor-guide/fresh-machine-runbook.md](docs/contributor-guide/fresh-machine-runbook.md): run the org test gates and package builds from a new machine.

## Report a bug or give feedback

Found a bug, have a question about fit, or spotted a documentation problem? Open an issue at https://github.com/Nonprofit-Collaborative/BarnCRM/issues/new/choose (a free GitHub account is needed). See [SUPPORT.md](SUPPORT.md) for which template to use and what to include, and never post personal or donor data. Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## Governance and license

Governance is BDFL (the project owner decides). Contributions are accepted under the Developer Certificate of Origin: sign your commits with `git commit -s`. There is no contributor license agreement.

BarnCRM is licensed under the [Apache License, Version 2.0](LICENSE). Apache-2.0 is permissive and carries an explicit patent grant, which protects both the organizations that install BarnCRM and the people who contribute to it. Attribution notices are in [NOTICE](NOTICE).

BarnCRM is the project name. The name and any associated logo are the project's marks. Distinctiveness rests on the pair of words and a consistent visual identity, so please do not use the name or marks for a fork, a derivative product, or a service in a way that suggests it is the official project.

## Not goals

- Not a standalone product. BarnCRM runs on Salesforce.
- Not an online giving platform, payment processor, email marketing tool, or donor portal. We integrate with those; we do not replace them.
- Not a replacement for Nonprofit Cloud's Industries features. Orgs that want them keep them, and BarnCRM coexists.
- Not a consulting accelerator or partner migration tool. A nonprofit can migrate itself with our importer.
- Not a general CRM. No sales pipeline and no B2B features beyond organizational donors and funders.
