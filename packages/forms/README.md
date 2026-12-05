# BarnCRM Form Builder and Portals

## Purpose

One package with two modules, each with its own catalog row and switch:

- **Form Builder**: forms staff build once and fill in many times: multi-step forms, conditional
  questions, matching to existing people and organizations through Core's matchers, and records
  created or updated in BarnCRM. The engine other modules reuse: Events
  registrations, volunteer sign-up, the donation page and Scholarships applications. Forms can be
  public, on a Salesforce Site, with file upload and save and resume.
- **Portal Builder**: logged-in portals people use off-platform, with no Salesforce license per
  person. The portal client (in `portal-client/` at the repository root, not deployed to
  Salesforce) signs in as one integration user and calls this package's person-scoped API.
  Salesforce sends and checks the one-time code, checks the optional authenticator code and
  issues sessions; every call returns or changes only what the verified person's template allows.

## Depends on

- BarnCRM Core

Nothing in this package references another module. A module attaches a form to its own records
through Core's `FormAttachmentExtension` seam and holds the form's record identifier as text. A
portal template names only objects and fields, and a module offers actions (such as signing up
for a shift) through Core's `PortalActionExtension` seam.

## Portal Templates

The volunteer, donor and other templates are in `portal-client/templates/`. Their module actions
(`Volunteers.SignUp`, `Giving.PayOnline` and the like) are classes in BarnCRM Nonprofit that
Core's `PortalActionExtensions` finds by name; this package depends on none of them.

## Contents

- Form Builder objects: `Form__c`, `Form_Version__c`, `Form_Submission__c`. A submission is a lookup of
  its form, set null on delete, so it outlives the form; `FormDeleteGuard` lets only a holder of
  `Forms_Manage` (in Form Builder Admin) delete a form or version that submissions answer, and
  `FormSubmissionNames` stores the form name and version number on each submission and its Queue
  Key, by which `FormPublicProcessor` reads the waiting ones.
- Portal objects: `Portal__c`, `Portal_Access__c`, `Portal_Session__c`. Settings:
  the `Portal_*` Setting Definition rows (group `Portal_Settings__c`), read with `ModuleSettings`.
- Apex REST API `PortalApi` (`/services/apexrest/<ns>/barncrm/portal/v1/*`, `<ns>/` absent in an
  unmanaged org), with `PortalAuth` (sign-in, sessions), `PortalData` (pages), `PortalTemplate`
  (template checks) and `PortalTokens` (hashes, codes, authenticator codes).
- Permission sets `Forms_Admin`, `Forms_Staff`, `Forms_Read_Only`, given by role through
  `FormsAccessSync`; `Portal_Admin` (given to BarnCRM Admin holders by `PortalAccessSync`) and
  `Portal_Integration` (assigned by hand to the integration user only).
- Install steps: `FormsPostInstall` is the package's post-install script and runs Portal
  Builder's `PortalPostInstall` steps too; each module still marks its own setup for Finish Setup.
- No app: Forms and Form Submissions join BarnCRM Console through the Form Builder catalog row's
  `Staff_Tabs__c`; Form Builder Home and Forms, and the Portal Builder Home, Portals and Portal Accesses
  tabs, join BarnCRM Admin Console through each row's `Admin_Tabs__c`, both by
  `scripts/org/module-app-tabs.py`. The Form and Form Submission record pages are each object's
  org default.
- Portal settings are in the Portals section of BarnCRM Settings.
