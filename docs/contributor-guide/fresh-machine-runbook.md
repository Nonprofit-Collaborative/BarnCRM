# Running the Gates and Builds From a Fresh Machine

How to reproduce the org test gates and package version builds on a machine that has never run them. The details of each gate are in the [CI guide](ci.md); this page is the order of steps.

## 1. Install the Tools

- Git, Node 22 or later (with npm), Python 3, and Java 21 (Code Analyzer's PMD needs it).
- The Salesforce CLI: `npm install -g @salesforce/cli`, then `sf --version`.
- The GitHub CLI (`gh`), signed in: `gh auth login`. The org gate posts its result as a commit status, so it needs `gh`.
- The Code Analyzer plugin: `sf plugins install code-analyzer`.

## 2. Get the Source

```bash
git clone https://github.com/Nonprofit-Collaborative/BarnCRM.git
cd BarnCRM
npm install
```

## 3. Sign In to a Dev Hub

Use a development org with Dev Hub enabled, never a production org. Follow [Connecting a Dev Hub](ci.md#connecting-a-dev-hub), which ends with `sf org login web --alias <your alias> --set-default-dev-hub`. Never share the `sfdxAuthUrl` the CLI can print.

## 4. Create Scratch Orgs

Definitions are in `config/scratch-defs/` (see [Scratch orgs](scratch-orgs.md) for what each shape verifies):

```bash
scripts/org/create-scratch-org.sh platform-only <alias> --days 30
```

Shapes: `platform-only`, `sales-cloud`, `npsp`, `person-accounts`, `multi-currency`, and `nonprofit-cloud` (needs a Dev Hub with the Nonprofit Cloud entitlement). Scratch orgs expire (at most 30 days), so recreate them when `sf org list` shows one gone. To recreate faster, see "Scratch org snapshots" in the [CI guide](ci.md).

## 5. Run the Gates

Run from a clean checkout of a pushed commit. The script refuses a dirty tree or an unpushed commit.

```bash
scripts/org/run-org-tests.sh <alias>                 # incremental gate
scripts/org/run-org-tests.sh <alias> --release       # every test and the coverage floor
scripts/org/run-org-tests.sh <alias> --full-deploy   # deploy every package even if unchanged
```

For the whole version run across every org shape, set `RELEASE_ORGS` to your org aliases and run `scripts/org/release-gate.sh`. It never creates an org. Its Code Analyzer step needs no org.

Run the offline checks first, with no org: `bash scripts/ci/run-offline-checks.sh --fast`.

## 6. Build Package Versions

```bash
scripts/packaging/create-versions.sh --devhub <your dev hub alias> --plan   # show what would be built
scripts/packaging/create-versions.sh --devhub <your dev hub alias>
```

The package ids and namespace come from `sfdx-project.json`. Building a version needs a Dev Hub linked to the packaging namespace. Promotion is permanent and is done only by the project owner.

## 7. Where State Lives

- **Deploy state:** one JSON file per org, named by org id, in `~/.local/state/barncrm/deploy-state/` (set `DEPLOY_STATE_DIR` to move it). It lets the next gate skip packages unchanged since the last deploy. It is outside the repository, so a new machine starts with none and does a full deploy first. Delete a file to force a full deploy.
- **Package ids and versions:** `sfdx-project.json` (`packageAliases` and each package's `versionNumber`), committed to the repository.
- **Org logins:** the Salesforce CLI's own store on that machine (`sf org list`). Nothing is kept in the repository.
- **Gate results:** a commit status named `Org tests (local)` on the tested commit in GitHub.
