# BarnCRM Form Builder and Portals

One package with two modules, each with its own catalog row and switch. **Form Builder**: forms
staff build once and fill in many times, public or internal, matching people through Core and
creating or updating BarnCRM records; other modules reuse it through Core's
`FormAttachmentExtension` seam. **Portal Builder**: logged-in portals on the organization's own
website, with no Salesforce license per person. The portal client lives in `portal-client/` at the
repository root (not deployed to Salesforce) and calls this package's person-scoped REST API;
module actions such as signing up for a shift come through Core's `PortalActionExtension` seam.

## Depends On

- BarnCRM Core

## Links

- Admin Guide: [Form Builder](../../docs/admin-guide/forms.md),
  [Portal Builder](../../docs/admin-guide/portal-builder.md),
  [Public Site](../../docs/admin-guide/public-site.md)
- Feature catalog: [Form Builder](../../docs/barncrm-features.md#form-builder),
  [Portal Builder](../../docs/barncrm-features.md#portal-builder)
- Contributor guide: [CI](../../docs/contributor-guide/ci.md),
  [Dynamic Apex](../../docs/contributor-guide/dynamic-apex.md)
