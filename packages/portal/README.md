# BarnCRM Portal Builder

## Purpose

Logged-in portals people use off-platform, with no Salesforce license per person. The portal client (in
`portal-client/` at the repository root, not deployed to Salesforce) signs in as one integration
user and calls this package's person-scoped API. Salesforce sends and checks the one-time code,
checks the optional authenticator code and issues sessions; every call returns or changes only
what the verified person's template allows.

## Templates

The volunteer, speaker and donor templates are in `portal-client/templates/`. Their module actions (`Volunteers.SignUp`, `Events.ApplyToSpeak` and
the like) are classes in Volunteers and Event Management that Core's `PortalActionExtensions`
finds by name; this package depends on neither.

## Depends on

- BarnCRM Core

Nothing in this package references another module. A template names only objects and fields, and
a module offers actions (such as signing up for a shift) through Core's `PortalActionExtension`
seam.

## Contents

- Objects: `Portal__c`, `Portal_Access__c`, `Portal_Session__c`. Settings: `Setting_Module.Portal` and the `Portal_*` Setting Definition rows,
  read with `ModuleSettings`.
- Apex REST API `PortalApi` (`/services/apexrest/<ns>/barncrm/portal/v1/*`, `<ns>/` absent in an unmanaged org), with `PortalAuth`
  (sign-in, sessions), `PortalData` (pages), `PortalTemplate` (template checks) and
  `PortalTokens` (hashes, codes, authenticator codes).
- Permission sets `Portal_Admin` (given to BarnCRM Admin holders by `PortalAccessSync`) and
  `Portal_Integration` (assigned by hand to the integration user only).
- No app: the Portal Builder Home, Portals and Portal Accesses tabs join
  BarnCRM Admin Console, before Error Log, through the catalog row's `Admin_Tabs__c` and `scripts/org/module-app-tabs.py`.
- Settings in the Portals section of BarnCRM Settings.
