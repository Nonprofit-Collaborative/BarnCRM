# BarnCRM Overview

Applies to: BarnCRM main at 815c00ddc. BarnCRM is in Beta.

## What BarnCRM Is

BarnCRM is a free, open source suite of apps that installs into your organization's Salesforce account and turns it into a working database for people, households, gifts and more. It is built for small and medium organizations with one to ten Salesforce users and no full-time Salesforce administrator. The person who sets it up is an operations manager, development director or executive director who is comfortable with spreadsheets.

Three promises shape it:

- **The numbers are right.** Totals show when they were last calculated, so they never go quietly stale.
- **Upgrades are safe.** Nothing you configure is overwritten by a new version, and nothing has to be cloned to be used.
- **It is open.** The source is public, the software is free, and no data leaves your Salesforce org.

Every setting an administrator needs lives on a page inside the app ([BarnCRM Settings](admin-guide/barncrm-settings.md)), not only in Salesforce Setup. The few changes only Setup can make are listed where they matter, each with numbered steps and a button that opens the right Setup page.

BarnCRM is in Beta, built as second-generation managed packages; each package's version and install link is on [Versions](versions.md). It runs in Enterprise, Unlimited and Developer Edition orgs, Nonprofit Cloud included, with Platform licenses supported; Professional Edition and Platform Starter are not supported. See [Installing BarnCRM](admin-guide/installing.md).

> **Not for production orgs:** BarnCRM is in Beta. We do not recommend installing Beta versions in a production Salesforce org. Use a sandbox, a free Developer Edition org or a scratch org.

## Two Editions

Both editions include the full core suite of tools: people, households, relationships, addresses, importing with undo (an admin can create a new field for a column), Record Finder, Bulk Editor and bulk delete, duplicate review, settings, Org Checkup, sample data and Getting Started. Both also offer the optional Admin and Data Management package (with Org Optimizer).

| Edition | For | What you get |
|---|---|---|
| **Standard Edition** | Any organization on Salesforce, including businesses and clubs | BarnCRM Core, plus any module marked for both editions below. |
| **Nonprofit Edition** | Nonprofits (any organization may choose it) | Core plus the nonprofit modules: Fundraising first, then the others as you turn them on. |

One choice, **Show Nonprofit Modules**, decides whether the nonprofit modules are offered on Home and in the Module Manager. It is asked in the first step of Getting Started and changed in the Module Manager at any time; it installs and removes nothing. See [Getting Started](admin-guide/getting-started.md). A module you never install leaves nothing behind in your org.

Every module is in Beta: a **Beta** badge shows beside each module's name in the Module Manager. Core is not marked. Every module app opens on its home, named for the module (Events Home, Grants Home, Programs Home and so on), with the module's quick actions, a row of figures that open their lists, the lists its daily work needs, and a setup panel before the first record.

## Packages

Every package installs after Core; BarnCRM Nonprofit also needs BarnCRM Rollup Builder installed first. So the order is Core, then Rollup Builder, then Nonprofit; the other packages can follow Core in any order. The feature-by-feature list is the [feature catalog](barncrm-features.md); each module's page in the [Admin Guide](admin-guide/README.md) says how to set it up.

| Package | Editions | What it holds |
|---|---|---|
| **BarnCRM Core** | Both | Households and people, relationships, affiliations, addresses, record pages, three of the nine BarnCRM console apps (BarnCRM Console, BarnCRM Admin Console and BarnCRM Members and Partners; each module package brings its own app), BarnCRM Settings, Getting Started, the Module Manager, access roles, Super Importer, the Field Mapper, Data Manager, Record Finder, Bulk Editor, bulk delete, Duplicate Manager, Field History, the Error Log, Org Checkup, the Automation Control tab, the Sample Data tab, erasing a person, one Salesforce Site setup for every public feature, and one nightly run that takes every package's nightly jobs in turn. Core also holds **Governance Hub** (a document and policy library, policy acknowledgments, a compliance calendar, agreements, board governance and an optional data protection set; general guidance, not legal advice), off until turned on. |
| **BarnCRM Rollup Builder** | Both | The rollup engine and the Rollup Builder page where you manage totals. Install it after Core and before BarnCRM Nonprofit. |
| **BarnCRM Nonprofit** | Nonprofit | Six modules, each turned on and off on its own: **Fundraising** (gifts, funds, commitments, receipts, appeals, stewardship, donor reports and the gift syncs with Opportunities, Campaigns and Nonprofit Cloud gift transactions, all off until turned on), **Volunteers** (jobs, shifts, sign-ups and hours), **Programs** (programs, services, enrollments, attendance, service plans and referrals), **Logic Model Builder** (logic models with indicators and results), **Grants** (grants received, their requirements, payments and restricted funds) and **Grantmaking (Scholarships and Awards)** (programs that give money, with applications, reviews, awards and disbursements recorded only; BarnCRM moves no money). It also holds the Nonprofit Cloud migration kits. |
| **BarnCRM Forms and Portals** | Both | **Form Builder**: multi-step forms filled in by staff or, on the org's Salesforce Site, by the public, matched to existing people and organizations. **Portal Builder**: portals on the organization's own website for people verified against their BarnCRM record, with a minimal WordPress plugin and no Experience Cloud. For self-service, a signed Site page is the simple no-website option for a link sent to one person about one thing; the Portal is for people who sign in to see all their own records ([Public Site](admin-guide/public-site.md)). |
| **BarnCRM Events** | Both | Events with tickets, an agenda, speakers, sponsors, registrations, check-in, seating and badges. |
| **BarnCRM Payments** | Both | Online payments through the organization's own Stripe or PayPal account on the processor's hosted checkout page, used by the other modules to take money. BarnCRM holds no money and stores no card data. |
| **BarnCRM Memberships** | Both | Members (people, households and organizations) with one record per membership term, levels, renewals, lapse handling and a member directory portal template. Not built on Opportunity. |
| **BarnCRM Projects** | Both | Projects of any kind, with phases, tasks, milestones, time, budgets and health; the professional services parts and requests, each off until turned on. |
| **BarnCRM Integration Builder** | Both | Connections to other apps' HTTPS REST APIs, with keys saved straight into Salesforce credentials, and recipes that move data between BarnCRM and those apps on a schedule, on a record change or from a webhook. In beta. |
| **BarnCRM Admin and Data Management** | Both | **Org Optimizer** (Data Quality, Field Usage, Data Dictionary with the AI-Readiness Export, Errors and Access Explorer), **Advanced Reporting** (dashboards inside BarnCRM, in beta), **Address Verification** (United States addresses checked with the organization's own Smarty account; no paid service is bundled), the **Migration Assistant** (moving into BarnCRM from another product in the same org), Backup Sets, Archive Rules, Auto-Merge and Merge Records. |

## What an Org Gets Today

Install Core and run Getting Started, and you can:

- Keep households and the people in them, with household names and greetings built for you and a warning when someone you are adding is already in BarnCRM, merge and split households, and record relationships, affiliations, addresses (including seasonal ones), several email addresses and a preferred phone.
- Bring in a spreadsheet (CSV or Excel) with a preview, matching rules and one-click undo, find and export records (and keep a search to run again), change many records at once, delete many records with a way back, or archive old ones to a file in Files. Bring documents and attachments from another system into Files from a zip. Map fields once in the Field Mapper and reuse the saved map.
- Review duplicates, inspect every readable field of a record with the Record Inspector, keep the history of chosen fields beyond Salesforce's 20-field limit (Field History), see which BarnCRM setup uses a field before you retire it (Where Used), and run Org Checkup, with an Error Log that nothing fails silently into.
- Load data in bulk safely: when BarnCRM's automation fails on one record of a save, only that record is refused and the rest are saved; and let an integration user's saves skip automation while everyone else's run, all set on the [Automation Control](admin-guide/automation-control.md) tab.
- See every data job, merge, migration and long run on one Job History tab.
- Control who sees what with ready-made roles (BarnCRM Admin, Team Member and Read Only) and a short list of extra permissions that each work alone, load realistic sample data to try things out, and erase a person's personal data when you must. Access always comes from these roles and permission sets: Start BarnCRM takes BarnCRM's permissions off every profile except System Administrator, and Org Checkup reports any that come back.

Add the Admin and Data Management package to check what needs attention in Org Optimizer, see who can see or change what and why in Access Explorer, keep Backup Sets of saved searches in Files, and move old records with archive rules.

Add Fundraising and you can also record and receipt gifts, run appeals and stewardship, import gifts from NPSP or Nonprofit Cloud exports or from DonorPerfect, Bloomerang, Little Green Light, Neon, CiviCRM or Raiser's Edge NXT, and watch the Fundraising dashboard. Add Volunteers and you can schedule shifts and approve hours.

BarnCRM runs on Platform-only licenses, Sales and Service Cloud, an org with NPSP installed, and an org on Agentforce Nonprofit. In an org with NPSP, BarnCRM can adopt NPSP's existing households in place, with a preview and an undo, and BarnCRM's own Households feature waits until NPSP has stopped making households, so the two never both make one for the same person. When another app you are moving from is in the same org, the [Migration Assistant](admin-guide/migration-assistant.md) moves its records and setup into BarnCRM step by step, with a preview, a check that the numbers match, undo, and a checklist of the old app's automations to switch off. It never changes the old app.

## Where to Read Next

| If you want to | Read |
|---|---|
| Set up and run BarnCRM | [Admin Guide](admin-guide/README.md) |
| Use BarnCRM every day (enter gifts, look people up, manage households, log volunteer hours) | [User Guide](user-guide/README.md) |
| Check a build, step by step, in a test org | [Testing Guide](testing-guide/README.md) |
| See every feature and its status | [Feature catalog](barncrm-features.md) |
| Build or contribute | [CONTRIBUTING.md](../CONTRIBUTING.md) |

## Report a Bug or Give Feedback

Open an issue at https://github.com/Nonprofit-Collaborative/BarnCRM/issues/new/choose (a free GitHub account is needed). See [SUPPORT.md](../SUPPORT.md) for which template to use and what to include, and never post personal or donor data. Report security problems privately, as described in [SECURITY.md](../SECURITY.md).
