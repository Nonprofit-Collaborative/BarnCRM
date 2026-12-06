# BarnCRM Rollup Builder

The rollup engine and the Rollup Builder: totals on households, people, organizations and module
records, calculated from definitions an administrator creates in the app, instantly, every night
or both, with a retry queue and a full nightly run. Core's saves and merges call it through
Core's `RollupEngineExtension` seam and do nothing when it is not installed.

## Depends On

- BarnCRM Core

Install it after Core and before BarnCRM Nonprofit, which depends on it.

## Links

- Admin Guide: [Rollups](../../docs/admin-guide/rollups.md)
- Feature catalog: [Automation and Rollups](../../docs/barncrm-features.md#automation-and-rollups)
- Contributor guide: [CI](../../docs/contributor-guide/ci.md),
  [Dynamic Apex](../../docs/contributor-guide/dynamic-apex.md)
