# BarnCRM Admin and Data Management

The administrator's tools beyond Core, in one optional package for both editions: Org Optimizer
(with Archive and Backup and Advanced Duplicates), Advanced Reporting, Address Verification and the
Migration Assistant. Each area keeps its own catalog row, setup class (`<Area>PostInstall`, run by
the package's `OrgOptimizerPostInstall` and by Finish Setup) and permission sets. Without the
package, Core runs and hides its links to these tools.

## Depends On

- BarnCRM Core

## Links

- Admin Guide: [Org Optimizer](../../docs/admin-guide/org-optimizer.md),
  [Backup Sets](../../docs/admin-guide/backup-sets.md),
  [Archive Rules](../../docs/admin-guide/archive-rules.md),
  [Advanced Reporting](../../docs/admin-guide/advanced-reporting.md),
  [Address Verification](../../docs/admin-guide/address-verification.md),
  [Migration Assistant](../../docs/admin-guide/migration-assistant.md)
- Feature catalog: [Admin and Data Management](../../docs/barncrm-features.md#admin-and-data-management)
- Contributor guide: [CI](../../docs/contributor-guide/ci.md),
  [Dynamic Apex](../../docs/contributor-guide/dynamic-apex.md),
  [Migration kit](../../docs/contributor-guide/migration-kit.md),
  [Migration Assistant kits](../../docs/contributor-guide/migration-assistant-kits.md)
