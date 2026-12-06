# BarnCRM Core

Core is the foundation package: people, households, relationships, affiliations and addresses,
the BarnCRM apps, BarnCRM Settings, Module Manager, imports, Record Finder and bulk tools,
duplicate review, Org Checkup, the Error Log, Governance Hub, Sample Data, and the trigger,
settings, document template and rollup seams every module builds on. It runs on a Platform-only
org and names no module: it reaches a module only by name at run time.

## Depends On

Nothing. Every other package depends on Core, so it installs first.
`scripts/org/deploy-packages.sh <alias> --core-only` deploys it alone.

## Links

- Admin Guide: [Index](../../docs/admin-guide/README.md),
  [Getting Started](../../docs/admin-guide/getting-started.md),
  [BarnCRM Settings](../../docs/admin-guide/barncrm-settings.md),
  [Module Manager](../../docs/admin-guide/module-manager.md)
- Feature catalog: [Core](../../docs/barncrm-features.md#core)
- Contributor guide: [CI](../../docs/contributor-guide/ci.md),
  [Dynamic Apex and the trigger framework](../../docs/contributor-guide/dynamic-apex.md),
  [Module settings](../../docs/contributor-guide/module-settings.md),
  [UX kit](../../docs/contributor-guide/ux-kit.md),
  [Repeating schedules](../../docs/contributor-guide/repeating-schedules.md)
