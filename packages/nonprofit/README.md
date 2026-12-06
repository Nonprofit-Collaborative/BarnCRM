# BarnCRM Nonprofit

The nonprofit tools of the Nonprofit Edition, in one package with six areas. Each area has its
own module catalog row, settings section, permission sets, help catalog and post-install class,
so each is turned on and off on its own in Module Manager:

| Area                                  | Catalog key    | App                                     |
| ------------------------------------- | -------------- | --------------------------------------- |
| Fundraising                           | `Giving`       | BarnCRM Fundraising                     |
| Volunteers                            | `Volunteers`   | BarnCRM Volunteers                      |
| Programs                              | `Programs`     | BarnCRM Programs                        |
| Logic Model Builder                   | `LogicModels`  | none (record pages and BarnCRM Console) |
| Grants                                | `Funders`      | BarnCRM Grants                          |
| Grantmaking (Scholarships and Awards) | `Scholarships` | BarnCRM Grants                          |

Every user-visible place calls the Giving area BarnCRM Fundraising (short name Fundraising) and the
Funders area BarnCRM Grants; API names, class names and developer names keep `Giving` and
`Funders`. Standard objects (Opportunity, Campaign) and Nonprofit Cloud objects are reached only by
name through describe, so the package installs on a Platform-only org.

## Depends On

- BarnCRM Core
- BarnCRM Rollup Builder

Install it after both.

## Links

- Admin Guide: [Fundraising Settings](../../docs/admin-guide/fundraising-settings.md),
  [Funds](../../docs/admin-guide/funds.md), [Receipts](../../docs/admin-guide/receipts.md),
  [Opportunity Sync](../../docs/admin-guide/opportunity-mirror.md),
  [Campaign Sync](../../docs/admin-guide/campaign-sync.md),
  [Gift Transaction Sync](../../docs/admin-guide/gift-transaction-mirror.md),
  [Volunteers](../../docs/admin-guide/volunteers.md), [Programs](../../docs/admin-guide/programs.md),
  [Logic Models](../../docs/admin-guide/logic-models.md), [Grants](../../docs/admin-guide/funders.md),
  [Scholarships and Awards](../../docs/admin-guide/scholarships.md); the inbound gift API contract
  is [docs/api/inbound-gift-api.md](../../docs/api/inbound-gift-api.md)
- Feature catalog: [Fundraising](../../docs/barncrm-features.md#fundraising),
  [Gift Syncs](../../docs/barncrm-features.md#gift-syncs),
  [Volunteers](../../docs/barncrm-features.md#volunteers),
  [Programs](../../docs/barncrm-features.md#programs),
  [Grants](../../docs/barncrm-features.md#grants),
  [Grantmaking](../../docs/barncrm-features.md#grantmaking-scholarships-and-awards)
- Contributor guide: [CI](../../docs/contributor-guide/ci.md),
  [Dynamic Apex](../../docs/contributor-guide/dynamic-apex.md),
  [Migration kit](../../docs/contributor-guide/migration-kit.md),
  [Repeating schedules](../../docs/contributor-guide/repeating-schedules.md)
