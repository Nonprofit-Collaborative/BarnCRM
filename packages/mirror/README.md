# BarnCRM Mirror

## Purpose

Bridges from BarnCRM to Nonprofit Cloud, which needs no nonprofit module: the Nonprofit Cloud
households and relationships migration kits. References to Industries objects live only here
(and, for the gift mirrors, in BarnCRM Fundraising, `packages/giving`), and only behind dynamic
Apex, so Mirror installs cleanly where those objects do not exist and degrades gracefully.

The gift features (Opportunity mirror, Campaign sync, Gift Transaction mirror, the inbound gift
API, the accounting export and the gift migration kits) are part of **BarnCRM Fundraising**
(`packages/giving`).

## Depends on

- BarnCRM Core

No nonprofit module is required. Offered in both editions.

## Status

- **Nonprofit Cloud households and relationships.** `NpcHouseholdSource` (the
  conversion's source and the drift finding in `MirrorHealthCheckExtension`) and
  `NpcRelationsKit`, with the `NPC_Households` and `NPC_Relations` migration kits and their two
  import templates. See `docs/admin-guide/nonprofit-cloud-households.md`.
- `MirrorPostInstall` marks the module's setup as run.

## How to test it alone

Deploy Core and then Mirror (`sf project deploy start --source-dir packages/mirror`), then run
`NpcHouseholdSourceTest`, `NpcRelationsKitTest` (which also covers `MirrorHealthCheckExtension`)
and `MirrorPostInstallTest`. None needs Fundraising or Rollup Builder.
