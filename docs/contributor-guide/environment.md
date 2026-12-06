# Contributor environment

## Tool Versions

The versions the checks are run with:

- Salesforce CLI (`sf`) 2.150.6
- Salesforce Code Analyzer plugin 5.16.0
- `@salesforce/sfdx-plugin-lwc-test` 1.2.1
- Node v22.22.2 (npm 10.9.7)
- git 2.43.0
- OpenJDK 21.0.10
- Python 3.11.15

## Requirements

- **Node**: the current Node LTS line (CI uses 22). Older lines are not tested.
- **Java 21 or newer**: the offline Apex compile check needs 21; Code Analyzer's PMD engine needs
  11 or newer. Maven is needed the first time the offline Apex check runs.
- **Python 3**, for the `scripts/ci` checks.
- **Salesforce CLI**, for the org gates (see [CI](ci.md), "The Org Test Gate"). The
  `@IsTest(testFor=...)` and `@IsTest(critical=true)` annotations the incremental gate reads need
  API 66.0 or later; `sfdx-project.json` sets 67.0.

## Install

```bash
npm install -g @salesforce/cli
sf plugins install code-analyzer
npm ci
```

`npm ci` installs the devDependencies pinned in `package.json` and `package-lock.json` (ESLint,
Prettier, `@salesforce/sfdx-lwc-jest`, husky, lint-staged and their Salesforce plugins).

## Verify the Toolchain

```bash
bash scripts/ci/run-offline-checks.sh --fast
```

Every check should pass on a clean checkout of `main`. See [CI](ci.md), "Running the Checks
Locally".

## Namespace Registration

The namespace is not registered yet: `sfdx-project.json` ships an empty namespace and no source
may contain a prefix literal. The mirror image of that rule matters as much, and
`scripts/ci/check-namespace.sh` cannot catch it: a name written without a prefix works in the
unmanaged scratch orgs and stops resolving once the namespace exists.

For anything whose API name gains a prefix when a package is namespaced (custom tabs,
Visualforce and Lightning pages, custom objects and fields, and Lightning page state keys):

- A Lightning web component never writes such a name itself, neither prefixed nor bare. No
  `apiName: 'BarnCRM_Settings'`, no `state: { c__section: ... }`.
- It obtains the name from Apex, on the response it already reads, and uses it verbatim.
- Apex builds it through `NamespaceUtil`, which asks the running package what its namespace is:
  `NamespaceUtil.prefix()` returns `mynamespace__` or an empty string, `qualify(apiName)` puts it
  in front of a packaged API name, and `stateKey(name)` returns the page state key, `c__name`
  with no namespace and `mynamespace__name` with one.

Worked example: `HealthCheckService.Report` carries `settingsTabApiName` and `sectionStateKey`,
both computed in its constructor, and `healthCheckPanel` navigates with the two values the report
gave it.

Apex referring to its own packaged metadata does not need any of this: the compiler resolves
`BarnCRM_Automation_Control__c` inside the package regardless of namespace. Only names that cross
into strings, URLs, page state or metadata lookups do.

## Test Org Shapes and Snapshots

Five test org shapes are in use, each created from a Dev Hub that allows enough scratch orgs (the
scripts take it from `SF_TARGET_DEV_HUB`). The aliases below are the script defaults; scratch orgs
last up to 30 days, so recreate an expired one from its definition.

| Alias           | Shape                             | Definition                                   | Notes             |
| --------------- | --------------------------------- | -------------------------------------------- | ----------------- |
| `barn-pa`       | Person Accounts                   | `config/scratch-defs/person-accounts.json`   |                   |
| `barn-sales`    | Sales Cloud                       | `config/scratch-defs/sales-cloud.json`       |                   |
| `barn-platform` | Platform-only (Developer edition) | `config/scratch-defs/platform-only.json`     |                   |
| `barn-npsp`     | NPSP installed                    | `config/scratch-defs/npsp.json`              |                   |
| `barn-ns`       | Sales Cloud, namespaced (`barn`)  | namespaced Sales Cloud (pre-packaging tests) | Created on demand |

A scratch org snapshot saves a prepared org (BarnCRM deployed, permission sets assigned, sample
data seeded) so a new org of that shape is created in minutes instead of by a full deploy. It is a
local convenience: nothing in CI creates or uses one. Snapshot definitions are
`config/scratch-defs/person-accounts-snapshot.json` (snapshot `BarnPA`) and
`platform-only-snapshot.json` (snapshot `BarnPlatform`).

```bash
scripts/org/create-snapshot.sh <source-alias> <snapshot-name>     # creates, or refreshes an existing one
scripts/org/create-org-from-snapshot.sh <shape> [alias] --days 7 [--replace]
sf org list snapshot                                              # status and names
```

- **The Dev Hub needs Scratch Org Snapshots enabled** (Setup, Dev Hub). Salesforce limits the
  snapshot count and each snapshot's lifetime; check `sf org list snapshot` and Salesforce's
  documentation before relying on an old one. The source must be an active scratch org of that
  Dev Hub.
- **Refresh a snapshot after any change under `packages/`** the next test run needs, after a
  Salesforce release changes the shape, and before the snapshot expires. A snapshot is frozen at
  the metadata it was taken from; refresh it from an org deployed at current `main`.
  `create-org-from-snapshot.sh` warns when `packages/` changed after the snapshot date.
- **After creating an org from a snapshot**, run `scripts/org/run-org-tests.sh <alias> --release`
  once and check the shape line it prints, as for any new org.
