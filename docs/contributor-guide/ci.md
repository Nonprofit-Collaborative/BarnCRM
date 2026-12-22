# Continuous Integration

This page lists the checks every change must pass, how to run them, how the org tests run, and
the rules for deploys, package versions and commit sign-off.

The workflow (`.github/workflows/ci.yml`) never touches a Salesforce org and holds no org
credential: it sets `permissions: contents: read` (the one job that posts a status adds
`statuses: write`). Apex tests run on a contributor's machine through
`scripts/org/run-org-tests.sh`, which posts the required `Org tests (local)` status. To run the
gates and package builds from a new machine, see the [fresh machine runbook](fresh-machine-runbook.md).

## Required Checks

The `main` ruleset requires three checks on a pull request: `Static checks`, `DCO sign-off check`
and the commit status `Org tests (local)`.

Testing is done in batches:

1. **A feature pull request gets no org gate.** It runs `Static checks` and `DCO sign-off check`
   on GitHub, and its author runs Jest and the offline checks locally before pushing (see
   [Running the Checks Locally](#running-the-checks-locally)).
2. **The integrator builds one integration batch.** Every ready feature branch is merged into
   one `landing/batch-N` branch, and conflicts are resolved there.
3. **The incremental org gate runs on the batch head** (see [The Incremental Gate](#the-incremental-gate)).
   Failures are fixed on the batch branch and the gate reruns on the new head.
4. **The batch pull request is squash-merged only after the gate passes.** The feature pull
   requests it carried are then closed as landed.
5. **Once a version's development is done and integrated, the release gate runs** (see
   [The Release Gate](#the-release-gate)): every test, every org shape, the coverage floor.

## Workflow Jobs

### Static Checks

Job `static`, on every pull request and push to `main`. No org is needed. In order:

1. `npm ci`, then `npm run prettier:verify`.
2. `npm run lint` (ESLint). Besides the LWC rules:
   - Each file in `PURE_MODULES` at the top of `eslint.config.js` fails lint if it imports `lwc`,
     `lightning/*` or `@salesforce/*`. A pure module is a helper in a component bundle (its file
     name differs from the bundle's) or a shared service module that works on plain values only.
     Add each new one to the list; the config refuses to load if a listed file no longer exists.
   - `toISOString().slice(0, 10)` (and `substring`, `substr`, `split('T')`) is refused anywhere
     in LWC code, tests included: `toISOString()` is UTC, so an evening user west of Greenwich
     gets tomorrow. Use `isoDate()` from `c/barnFormat` for today or any local day, and
     `utcIsoDate()` for the UTC day of a UTC timestamp. `barnFormat.js` is the one file exempt.
3. `npm run lint:slds`: Salesforce's SLDS linter (`@salesforce-ux/slds-linter`, pinned in
   `package.json`) over every component's HTML and CSS. It fails on any SLDS 2 finding: a
   hard-coded color, spacing, font size, shadow or radius instead of a `--slds-g-*` styling hook,
   a deprecated `--lwc-*` token, a private or unsupported hook, an override of an SLDS class, a
   retired class name, or the modal close button issue. The script passes only when the linter
   prints "No SLDS Violations found", because the CLI exits 0 on warnings.
   `npx slds-linter lint packages --fix` applies the safe fixes; review each one.
4. `npm run test:unit:coverage`: Jest with the `coverageThreshold` in `jest.config.js`. Raise the
   floor as coverage rises; never lower it to land a change. Each component test calls
   `expectAccessible(element)` from `barn/a11y` (`packages/core/test/jest-helpers/a11y.js`).
5. Every `scripts/ci` check, described in [Check Reference](#check-reference).
6. The migration kit tests (`python3 -m unittest discover -s scripts/migration/tests`, see
   [Migration kit](migration-kit.md)) and the check scripts' own tests (`scripts/ci/tests`).
7. A scan that fails if any tracked file contains an em dash character.
8. The offline Apex compile check (see [Offline Apex Checking](#offline-apex-checking)).
9. Code Analyzer, twice (see [Code Analyzer](#code-analyzer)), with the results uploaded as a
   build artifact even when the job fails.

### Org Tests Not Needed

Job `org-tests-not-needed`, on pull requests only. When a pull request changes nothing under
`packages/`, `scripts/org/`, `config/` or `sfdx-project.json`, it posts `Org tests (local)` as a
success, since no org run could catch anything. A pull request that changes deployable source
gets nothing from this job and stays blocked until someone runs the org gate on its head. A
pull request from a fork gets a read-only token and cannot post the status this way, so a
maintainer runs the gate for it.

### DCO Sign-Off Check

Job `dco`. Checks that every commit in a pull request (or every pushed commit, on a push to
`main`) carries a `Signed-off-by:` trailer, and lists the commits that do not. Merge commits are
exempt. See [Signing Off Commits](#signing-off-commits-dco).

## Running the Checks Locally

```
bash scripts/ci/run-offline-checks.sh [--fast] [--analyzer]
```

Runs every check that needs no org, in CI's order: each `scripts/ci/*.py`, each
`scripts/ci/check-*.sh`, the offline Apex compile check, the OpenAPI check, the migration kit and
data generator tests, the em dash scan, `npm run lint`, `npm run prettier:verify`,
`npm run lint:slds` and Jest. It prints one `PASS` or `FAIL` line per check and, for a failure,
the last 30 lines of its output; the exit status is non-zero if anything failed. It stops and
asks for `npm ci` when `node_modules` is missing.

- `--fast` skips Jest, the `scripts/ci/tests` suite and Code Analyzer.
- `--analyzer` also runs Code Analyzer (Recommended, AppExchange and Security rules,
  `--severity-threshold 2`) on the Apex and JavaScript files changed against `origin/main`.
  It needs the Salesforce CLI with the `code-analyzer` plugin. Run it before you push: zero high
  or critical findings is required before merge.

`package.json` also has `npm run check:<name>` shortcuts for single checks.

## Check Reference

Every check below runs in `Static checks` and in `run-offline-checks.sh`. Each failure message
names the file and the fix. Where a check has an allowlist or baseline, an entry carries its
reason, a stale entry fails, and a baseline only shrinks.

### Edition and Package Independence

Core must install on a Platform-only org and alone, with no module.

- `check-namespace.sh`: a hard-coded namespace prefix (`barncrm__`, or `ns__Name__c` on a custom
  component) under `packages/`, or a non-empty `namespace` in `sfdx-project.json`. Write names
  without a prefix.
- `check-standard-objects.sh`: a reference to Opportunity, Campaign, Lead, Case,
  OpportunityContactRole, CampaignMember, a Person Account name or an Industries or Nonprofit
  Cloud object (including `PartyRelationshipGroup`, `AccountContactRelation` and the contact
  point objects) anywhere outside the gift mirror and Nonprofit Cloud files of
  `packages/nonprofit` and the Nonprofit Cloud household source in `packages/admindata`. In
  those files the names may appear only in Apex string literals and comments (read with both
  blanked, so a static reference still fails) and in text a person reads. Object and field files
  under `packages/nonprofit/**/objects/` are checked as declarations: a lookup, formula or field
  on one of those objects refuses the install where the object is absent, so a folder named after
  one fails, as does the name anywhere outside a file's prose. See
  [Detection-Only Exemptions](#detection-only-exemptions).
- `check-object-allowlist.py`: a standard object named in Apex or an `objects/` folder that is
  not on the allowlist in the script. This is the allowlist half of the rule: an unknown name
  always fails. A static reference to an object a subscriber org lacks is a compile error that
  refuses the whole package. Add a name only with its reason on its own line in the script. A
  line carrying `// detection-only:` is skipped.
- `check-person-account-fields.py`: a static reference to a Person Account field
  (`IsPersonAccount`, `PersonEmail`, any `__pc` or `__pr` field) anywhere under `packages/`: a
  field token, a static SOQL query, an `@salesforce/schema` import, a `field-name` attribute or
  a permission set field grant. Apex comments, string literals and custom metadata records are
  ignored, since holding the name as text and resolving it through describe is the allowed seam
  ([Dynamic Apex](dynamic-apex.md)). There is no exemption marker.
- `check-core-names-no-module.py`: Core naming a class, component, object, field, label, tab, app
  or permission set another package ships. Core reaches a module only by name at run time
  through its resolvers (`ModuleExtensions`, `NightlyJobs`, `RollupEngineExtensions` and the
  rest). The files allowed to hold module names as data are listed in the script.
- `check-field-references.py`: Apex, a component or metadata naming one of BarnCRM's own custom
  fields or objects that no package defines. Long-lived test orgs keep every field ever deployed
  to them, so only this check or a clean org catches a reference to a removed field.
  - `Object.Field__c` on an object the repo defines must name a field of that object; a static
    SOQL query on a repo object names only its fields (a subquery is checked against its own
    FROM). Any other unnamespaced custom name must exist somewhere in the repo.
  - Skipped: namespaced names, fields on objects the repo does not define, Apex comments and
    string literals, Jest tests, metadata prose and XML comments. In JavaScript only
    `@salesforce/schema` imports and strings that are exactly `Object.Field__c` count; in HTML,
    `field-name` and `object-api-name` values.
  - Custom metadata records are checked too: each `<field>` must be a field of the record's type.
  - A justified exception goes in `field-references-allowlist.txt` as `path token  # reason`.

#### Detection-Only Exemptions

Detecting that a standard or Industries object exists is not depending on it. Org Checkup and
household membership detection hold such names in String constants and read them through
describe, so nothing binds at compile time. An Apex line carrying

```
// detection-only: <reason>
```

is exempt from `check-standard-objects.sh` and `check-object-allowlist.py`.

- The marker works only in Apex (`*.cls`, `*.trigger`), and only on its own line.
- Use it on constant declarations. A constant is inert; an expression is not.
- Write the reason for a reviewer: what the constant detects and what reads it.
- Every exempted line is printed on every run under "Detection-only exemptions". If the list
  grows, something is wrong.
- The marker does not make a compile-time reference legal: `Opportunity.Name` with the marker
  still stops Core deploying on a Platform-only org.

#### Import Template Column Headings

A shipped import template (`customMetadata/Import_Template_Default.*.md-meta.xml`) is exempt as
a whole file from `check-standard-objects.sh`, and from the prefixed-name half of
`check-namespace.sh` (its `barncrm__` check still applies). Its mapping names the columns of a
file exported from another system, such as `GiftTransaction.OriginalAmount` or
`npe01__Opportunity__r.Campaign.Name`, which the importer compares with a header row as text.
Both checks print these files on every run. The exemption is decided on the file's path, so a
line in any other file that names such a path is still checked. It is safe only while the type
has no MetadataRelationship field; if it gains one, revisit the exemption. Test classes get no
exemption: a migration template test reads the headings from the shipped mapping.

### Metadata an Org Would Refuse

- `check-custom-metadata.py`: a custom metadata record that names a field its type does not
  define, uses the `xsd:` prefix without declaring `xmlns:xsd`, or has a missing label or one over
  40 characters; a migration import template whose headings differ from its sample export in
  `docs/admin-guide/samples/`; Setting Definition rows of one section that disagree on group, icon
  or order, or a page where some rows name a box and others do not (see
  [Module settings](module-settings.md)).
- `check-mdt-required-fields.py`: a custom metadata record that leaves a required field of its
  type empty ("Required fields are missing" at deploy).
- `check-labels.py`: a custom label whose name or short description is over 80 characters, whose
  value is over 1,000, or that lacks any of them.
- `check-metadata-lengths.py`: the other limits only an org reports: a description over 255
  characters on a custom permission, permission set, group, FlexiPage, component bundle, tab or
  app; a field label over 40, inline help over 510, a field or object description over 1,000; two
  layout actions with the same sort order or name; a record page visibility rule that tests a
  lookup field itself (test a field across it, such as `{!Record.Donor_Account__r.Name}`); a
  dynamic related list column naming several fields; an Apex type named after a reserved one
  (Page, Package, Type, Object, Limit, Group, Case, Sort, Select, Trigger, System, Schema,
  Database). Lengths count inner line breaks and indentation, so leave room in a wrapped
  description.
- `check-deploy-readiness.py`: a Core folder not named in `CORE_STAGED` in
  `scripts/org/deploy-packages.sh`; a custom object whose `enableSharing`, `enableBulkApi` and
  `enableStreamingApi` differ, or that lacks `nameField`, `label` or `pluralLabel`; a permission
  set granting Create on a platform event without Read. The rules are in its header.
- `check-layout-standard-actions.py`: a packaged layout listing the standard `LogACall`,
  `NewTask` or `NewEvent` action, which fails a managed install. List the layout on its module's
  catalog row (`BarnCRM_Module__mdt.Activity_Layouts__c`) instead; Core adds the actions after
  install.
- `check-fallback-layouts.py`: a tabbed custom object with no `layouts/X__c-*.layout-meta.xml` in
  its package (the New and Edit windows read it).
- `check-list-views.py`: a tabbed custom object without an All view (`filterScope` Everything)
  and a My view (Mine). A master-detail child needs the All view only.
- `check-custom-object-count.py`: 200 or more custom objects and custom settings across all
  packages (the Enterprise Edition limit); warns from 190.
- `check-label-budget.py`: a label total over the budget in the script, a label referenced
  nowhere, or a label that reads as help prose. A source deploy counts every label against the
  org's 5,000 and never deletes one. Reuse a label of the same text and meaning (the
  `Core_Shared_*` words, the `Core_Format_*` patterns such as `{0} ({1})`) before adding one.
  Help and guidance prose goes in the help catalog ([UX kit](ux-kit.md), Help Text), never in a
  label.
- `check-label-protection.py`: a label with `<protected>false</protected>` that no other package
  uses. An unprotected label becomes subscriber-visible API once packaged; unprotect a label only
  when another package reads it.
- `check-symlinks.sh`: a tracked symlink pointing outside the repository or at an absolute path,
  which resolves only on the machine that committed it.

### Permissions

- `check-permission-sets.py`: a packaged permission set granting a class, tab, app, custom
  permission, object, record type or field the repo does not ship, or a permission set group
  holding a missing set. A dangling grant refuses the whole deployment. It also holds the list of
  optional sets only a Salesforce license can hold.
- `check-generated-permission-sets.py`: a role trio's Admin or Read Only set that differs from
  its Staff set plus its delta in `scripts/permission-sets/deltas/<Prefix>.json`. Change the
  Staff set or the delta, then run `python3 scripts/permission-sets/generate.py`.
  `--bootstrap <Prefix>` writes the delta that reproduces a trio's current sets.
- `check-shipped-permission-sets.py`: a permission set outside Core named with Core's `BarnCRM_`
  prefix, which makes the module's access sync throw. Module sets use the module's name.
- `check-aura-class-access.py`: an Apex class with an `@AuraEnabled` method a component imports
  that no permission set of the class's or the component's package grants. A deliberate
  exception goes in `aura-class-access-allowlist.txt` as `Class  reason`.
- `check-test-standard-access.py`: `StandardAccessNeeds` out of step with the standard access the
  permission sets declare. The Access page checks people against it, and tests grant from it (see [Tests Run as a User They Create](#tests-run-as-a-user-they-create)).
  `--print` writes the class to copy in.

### Settings, Help and Automations

- `check-setting-defaults.py`: a Setting Definition `Default_Value__c` that is not a JSON literal,
  a module Checkbox, Number or Picklist row with no default, a DeveloperName or group plus key
  repeated across packages, module picklist values that overrun the short read, a hierarchy
  custom setting that ships a checkbox on, or non-test code saving the record
  `getOrgDefaults()` returned. An unsaved setting reads only its shipped default, so a missing one
  switches a feature off on every new install.
- `check-setting-object-explicit.py`: a Setting Definition record without `Settings_Object__c`. A
  custom metadata default applies only when a record is created, so an omitted field can keep
  pointing at an object that does not exist.
- `check-help-links.py`: a Setting Definition `Help_Path__c` that points at a missing page. The
  Settings console appends it to a base already ending in `docs/admin-guide/`, so store
  `access.md`, not `admin-guide/access.md`. Never rename or delete a page a link points at.
- `check-help-text.py`: the `BarnHelp_<Package>.json` catalogs. Every key a `helpText`,
  `BarnHelp.text` or `help-key` names is in its package's catalog and written as a literal; every
  catalog key is used and is not also a label; translations hold only English keys; no text holds
  an em or en dash; code reads only its own package's and Core's help.
- `check-help-text-apostrophes.py`: a help text that Apex fills in with `String.format` and that
  has a lone apostrophe, which `String.format` drops along with the placeholder. Write each
  apostrophe in such a text twice (`''`). Texts read without arguments keep single apostrophes.
- `check-flow-templates.py`: a switchable Core automation with neither a Flow template
  (`Template_<registry name>`) nor a row on `docs/admin-guide/flow-templates.md` saying why, or a
  template that ships active or not marked as a template.
- `check-module-objects.py`: an object a module's package ships that is missing from
  `ModuleManagerService.ownedObjects`, which the uninstall report counts. Custom settings and
  custom metadata types are left out.

### Apex Rules

- `check-apex-access-modes.py`: packaged Apex (tests excepted) that leaves its sharing or access
  mode to the default: a class with no `with`, `without` or `inherited sharing` (an inner class
  only when it touches the database), an inline query with no `WITH USER_MODE` or
  `WITH SYSTEM_MODE`, DML with no `as user` or `as system`, or a `Database` or `Search` method with
  no `AccessLevel`. A query string that carries its own `WITH` clause is marked with an
  `// Access mode:` comment on the call's line or the line above.
- `check-auraenabled-guards.py`: an entry point (an `@AuraEnabled` or `@InvocableMethod` method, a
  method of a `@RestResource` class, or any `global` method) that does something risky and calls
  no permission guard. Risky means its own body runs in system mode, sends email, makes a callout,
  deletes in bulk, saves settings or enqueues a metadata deployment
  (`Metadata.Operations.enqueueDeployment`); email, callouts, metadata deployments, system-mode
  writes and bulk deletes are also followed into same-class helpers (a deployment also through a
  same-class seam called on a variable, `deployer.deploy(...)`) and other packaged classes, up to
  four levels, stopping at a method that guards itself (`ErrorLogWriter` is not followed). A guard is
  `FeatureManagement.checkPermission`, `BarnCRMPermissions.*`, or a `require*`, `canManage*`,
  `canSave*`, `canRun*` or `assert*Permission*` call in the method or a same-class helper (up to
  three levels). A risky method that needs no gate goes in `auraenabled-guard-allowlist.txt` as
  `Class.method | reason`.
- `check-aura-lds.py`: an `@AuraEnabled` method that is one user-mode query over one object, or
  one single-record DML statement, with no aggregate, describe, service call or system-mode work.
  The component reads or writes that with a GraphQL wire or `uiRecordApi`. Existing matches are in
  `aura-lds-allowlist.txt` as `Class.method`, each marked keep (with the reason) or convert (with
  the target); remove a line when its method is converted.
- `check-aura-param-types.py`: an `@AuraEnabled` method taking an Apex class of the packages, an
  inner class, interface or enum, or a collection of one. In a namespaced org such a parameter
  arrives empty or the call fails. Take `String <thing>Json`, read it with `JSON.deserialize`, and
  send `JSON.stringify(...)` from the component ([UX kit](ux-kit.md)). A justified exception goes
  in `aura-param-types-allowlist.txt` as `Class.method | reason`.
- `check-aura-namespace-accessible.py`: a member that is both `@AuraEnabled` and
  `@NamespaceAccessible`, which the platform refuses. Add a separate `@NamespaceAccessible` getter
  or wrapper that is not `@AuraEnabled`.
- `check-trigger-handler-records.py`: a `TriggerHandler` subclass reading `Trigger.new`,
  `Trigger.old`, `Trigger.newMap` or `Trigger.oldMap`. Use `newRecords()`, `oldRecords()`,
  `newRecordsById()` and `oldRecordsById()`: the dispatcher narrows them and reruns a handler on
  the rest after a failure.
- `check-trigger-static-state.py`: a handler's `before` method assigning a new collection to, or
  clearing, a static `Map`, `Set` or `List` field. A save of more than 200 rows or a dispatcher
  retry runs the before again and would drop the first chunk's state. Add to it keyed by record Id
  and remove what the after event used; give each such handler a test that saves or deletes more
  than 200 rows. A deliberate reset goes in `trigger-static-state-allowlist.txt` with its reason.
- `check-global-describe.py`: packaged Apex other than `NamespaceUtil` calling
  `Schema.getGlobalDescribe()`. Use `NamespaceUtil.globalDescribe()`, which keeps one copy per
  transaction and user. Tests are exempt.
- `check-async-starter.py`: packaged Apex calling `Database.executeBatch` or `System.enqueueJob`
  outside `AsyncStarter` and the counts in `async-starter-allowlist.txt`. Start work with
  `AsyncStarter.batch(work, scope, context)` or `AsyncStarter.queue(work, context)`, which refuse
  when the flex queue is nearly full and throw `AsyncStarter.BusyException` with a try-again
  message. Lower an allowlist count as a call moves over.
- `check-shadowed-constants.py`: a local, parameter or loop variable named like a `static final`
  constant of its class (ignoring case) where the constant's spelling is read. Rename the
  variable; a deliberate one goes in `shadowed-constants-allowlist.txt` as
  `ClassName.name # reason`.
- `check-log-in-loop.py`: an `ErrorLogger.log*(` call inside a loop over partial save results,
  which writes one Error Log event per failed row. Collect the failures and log once after the
  loop (`ErrorLogger.logFailures`, `logMessages` or one `logMessage`). A call that must stay goes
  in `log-in-loop-allowlist.txt` as `ClassName.methodName # reason`.
- `check-apex-budget.py`: the full suite's non-test Apex (Core and every module together) over
  the org limit of 6,000,000 characters, or one class or trigger over the platform's limit of
  1,000,000 characters. Above 5,000,000 it passes with a warning. The full-suite size is measured
  as an org counts it: every character but comments, after the indentation strip below. There
  are no per-package caps. `--report` prints each package's size and largest classes.
  - **Apex is indented with tabs** (`"useTabs": true` for `*.{cls,trigger}` in `.prettierrc`).
    Format with Prettier and the repository configuration.
  - **Deploys and package builds strip leading indentation.**
    `scripts/packaging/strip-apex-indent.py --stage DIR` copies the project into `DIR` with every
    `.cls` and `.trigger` line's leading whitespace removed (a line that starts inside a string
    literal is left alone; newlines stay, so line numbers match). `deploy-packages.sh` (and so
    `run-org-tests.sh` and `create-scratch-org.sh`), `seed-sample-data.sh`, `create-versions.sh`
    and `package-upgrade-test.sh` stage once and run `sf` from the staged copy.
    `STRIP_APEX_INDENT=0` deploys the source as written. A hand-run `sf project deploy start` from
    the repository sends the raw source.

### Packages and Namespaces

Every package shares one namespace but is its own 2GP package. Unmanaged deploys put everything
in one bucket, so these defects surface only at package build or in a namespaced org.

- `check-cross-package-visibility.py`: Apex (tests included) reaching a class, member, inner type
  or constructor of a package it depends on that is not `@NamespaceAccessible`. `@TestVisible`
  does not cross a package boundary.
- `check-module-isolation.py`: a module package naming something a sibling module owns (an Apex
  class, custom object, field it adds, Lightning web component, Lightning page, tab or quick
  action) in its Apex, tests included, its LWC or its metadata. A module depends on Core alone.
  Comments, string literals (other than LWC import sources), Jest tests, custom metadata records
  and static resources are not read, so a class built by name or an object read through describe,
  which is how Core's seams reach a module, stays allowed.
- `check-dynamic-class-visibility.py`: a class built by name across a package boundary (trigger
  handlers in `Automation_Registry__mdt`, extensions in `BarnCRM_Module__mdt.Extensions__c`,
  resolver string constants) that is not `public` and `@NamespaceAccessible` with an explicit
  `@NamespaceAccessible` no-argument constructor. See [Dynamic Apex](dynamic-apex.md).
- `check-namespace-readiness.py`: a component used across packages that is not a dependency, not
  exposed or missing the page's target; another package's label that is protected; a literal
  `c__` page state key in LWC; a packaged object, field or tab name written as a literal in LWC;
  and `sfdx-project.json` not ready for a version build (see
  [Creating Package Versions](#creating-package-versions)).
- `check-aura-same-package.py`: a component importing an Apex method of a class in another
  package, which a version build refuses. Call a class of the component's own package, which calls
  a `@NamespaceAccessible` twin in the other.
- `check-lwc-namespace.py`: a component handing the platform a custom API name as text (a quoted
  `X__c` near `objectApiName`, `fieldApiName`, `fields`, `getFieldValue`, `getObjectInfo`,
  `createRecord` and the like, in a `*FIELDS` or `*OBJECTS` constant, in a gql query, or in a
  template's `object-api-name` or `field-name`). Use an `@salesforce/schema` import, which carries
  the namespace; read SObject keys an Apex method returns through `withoutNamespace` from
  `c/barnFormat`. Exceptions go in `lwc-namespace-allowlist.txt` as `path: literal`; `--list`
  prints every match. It also fails, with no allowlist, on a dynamic import with a `c/`
  specifier: import the component statically.
- `check-lwc-apex-params.py`: a component calling an Apex method with an object whose keys are not
  that method's parameter names (the platform passes null for an unknown key, silently).
- `check-api-surface.py` and `check-unused-namespace-accessible.py`: see
  [Global and Namespace-Accessible API](#global-and-namespace-accessible-api).

### Components and Pages

- `check-components-reachable.py`: an `isExposed` component that is on no FlexiPage, in no quick
  action, nested in no other component and not named in the Settings console's import switch. An
  unreachable component is a feature nobody can open.
- `check-record-pages-assigned.py`: a packaged record page no `actionOverrides` assignment names,
  or an app that assigns one for some of its form factors and not the others.
- `check-record-page-copies.py`: a module copy of Core's `Contact_Record_Page` or
  `Account_Record_Page` that lacks a component Core's page has. A copy may add panels, never drop
  one.
- `check-visual-standard.py`: a look the suite visual standard replaced (`slds-text-title_caps`, a
  solid `slds-box slds-theme_*` message, a `slds-table` that does not stack on a phone unless it
  carries `data-wide-table`, a `<table>` with no accessible name, an inverse badge). Earlier
  screens are counted in `visual-standard-baseline.txt`. See [UX kit](ux-kit.md#visual-standard).
- `check-jest-a11y.py`: a component with a template that has no test calling `expectAccessible`
  and is not in `jest-a11y-baseline.txt`.

### Tests

These hold the rules in [Writing Apex Tests](#writing-apex-tests).

- `check-tests-run-as.py`: an `@IsTest` or `@TestSetup` method (the vendored rollup engine
  excepted) that never calls `System.runAs` and has no `// runs-as: deploying user (reason)`
  comment (a `@TestSetup` that only calls `TestUsers` is fine), or a `TestUsers` call made in two
  or more test methods of a class that is not also made in a `@TestSetup`.
- `check-aura-non-admin-tests.py`: a class with an `@AuraEnabled` method that no test calls as a
  non-admin user (`TestDataFactory.createUser`, `TestUsers.standardUserWith`, `peopleReaderWith`,
  `minimumAccessUserWith` and the like), unless `aura-non-admin-allowlist.txt` lists it as
  `# admin only: reason` or `# not yet` (those only shrink). Write the staff test as a Standard
  User holding the package's Staff or Read Only set, with records the user owns where the object
  is private.
- `check-test-relevance.py`: a test class with neither `@IsTest(testFor=...)` nor
  `@IsTest(critical=true)` that is not in `test-relevance-cross-cutting.txt`, or a `testFor`
  naming a class or trigger that is not in `packages/`.
- `check-test-data-factory.py`: more bare `new Contact(` or `new Account(` constructions in test
  classes than its `BASELINE`. Lower `BASELINE` whenever the count falls; `--list` prints every
  counted line.

### Other Checks

- `check-openapi.js`: `docs/api/inbound-gift-api.openapi.yaml` does not parse, is not OpenAPI
  3.1, has a dangling `$ref`, an operation without a unique `operationId` or a response without a
  description, or has drifted from `InboundGift`, `InboundGiftResult` (properties, `outcome` and
  `errorCode` values) or `InboundGiftRequest` (length limits).
- `check-public-terms.sh`: a tracked file naming an internal planning document, a decision record
  number or a private organization. Explain the reason in words instead.

## Offline Apex Checking

`scripts/ci/check-apex-offline.sh` (`npm run check:apex`) compiles every package's Apex with no
org, using `CheckForIssues` from `apex-ls` (`io.github.apex-dev-tools:apex-ls` on Maven Central)
and the root `sfdx-project.json`. The first run resolves the jar through Maven and caches it under
`.tools/` (ignored by git); later runs need no network. It needs Java 21 or later, and Maven for the
first run. It prints each error with file, line and column and exits non-zero on any.

It catches syntax errors, type errors and references to unknown classes, methods and variables.
It does not catch unknown fields in SOQL (`check-field-references.py` covers BarnCRM's own objects)
or anything enforced only at run time (sharing, field access, limits, order of execution).

## Code Analyzer

`Static checks` runs `sf code-analyzer run --workspace packages --severity-threshold 2` twice: with
`--rule-selector Recommended`, then with
`--rule-selector "(pmd,eslint,regex,retire-js,flow,cpd):(AppExchange,Security)"`, the rules an
AppExchange security reviewer runs. The second run happens even when the first failed. The Graph
Engine (`sfge`) is left out because it needs its own setup; `scripts/org/release-gate.sh` runs it
once per version.

**Severity policy.** Either run fails on any finding of severity 1 (Critical) or 2 (High). Never
raise the threshold to pass a build: fix the finding, or, for a false positive, suppress that
specific rule with a written reason.

**Reading results.** Each run's Summary page has a `code-analyzer-results` artifact holding
`code-analyzer-results.html` and `.json`, and `code-analyzer-appexchange.html` and `.json`. Each
finding gives a severity (1 Critical to 5 Info), the rule, the file and line, and a description.

## Org Tests

### Connecting a Dev Hub

Every contributor who runs org tests needs a Dev Hub. Any org can be one, including a free
Developer Edition, and its edition does not constrain the scratch orgs it creates. Use a
development org, never a production org with real data: the CLI login grants full API access.

1. **Enable Dev Hub** in Setup (Dev Hub, Enable Dev Hub). It cannot be turned off again.
2. **Install the Salesforce CLI**: `npm install -g @salesforce/cli`, then `sf --version`.
3. **Log in and set it as the default Dev Hub**:
   `sf org login web --alias <your alias> --set-default-dev-hub`.
4. **Check it**: `sf org list` shows the Dev Hub marker; `sf org display --target-org <your alias>`
   shows the expected username and instance.
5. **Prove it can create a scratch org**: `scripts/org/create-scratch-org.sh platform-only smoke --days 1`,
   then `scripts/org/delete-scratch-org.sh smoke`.

Never commit, paste or share an `sfdxAuthUrl` (from `sf org display --verbose`): it carries a
refresh token. To revoke a login, revoke the connected app session in the org (Setup, Connected
Apps OAuth Usage).

### The Test Org

The gate deploys into one long-lived scratch org you name by alias; it creates and deletes
nothing. The shapes and the script default aliases are in [Environment](environment.md#test-org-shapes-and-snapshots).

- **A long-lived org accumulates.** A deploy removes nothing, so a deleted class or field stays
  there and a test can pass because of it. When a result looks surprising, recreate the org first.
- **It expires after at most 30 days.** Every run prints the days left and warns from a week out
  (`scripts/org/check-org-expiry.sh`, which never fails a run).
- **One org is one shape.** A run proves the shape the org was created from and no other. No
  scratch org lacks the standard objects, so Platform-only compatibility is proven only by the
  static checks and review, and Core alone without modules is not exercised by any org run.
- **One deploy or test run per org at a time.** The gate takes a lock per org, so a second run
  waits. Cancelling a deploy partway leaves half a package in the org.

#### Creating the Test Org

1. Create it, for 30 days, from the shape you want:
   `SF_TARGET_DEV_HUB=<devhub> scripts/org/create-scratch-org.sh person-accounts <alias> --days 30 --replace`.
   This deploys Core, assigns the permission sets and seeds sample data.
2. Run `scripts/org/run-org-tests.sh <alias> --release` on a pushed commit.
3. Check the shape line the run prints (read from the org before anything deploys): it is the
   only record of which definition the org came from.

Refresh it monthly with the same command (`--replace`). Anything typed into the org by hand is lost.

A person-accounts org needs the System Administrator profile to hold a person account record
type, or person account tests fail with `PersonAccountTestShape.NO_PERSON_TYPE_FOR_USER`.
`create-scratch-org.sh` does this for the `person-accounts` and `nonprofit-cloud` shapes; for an
older org, run `scripts/org/grant-person-record-type.sh <alias>` once.

### The Org Test Gate

Both gates post `Org tests (local)` from your machine:

| | Incremental gate | Release gate |
| --- | --- | --- |
| When | Every integration batch | Once a version's development is done and integrated |
| Command | `scripts/org/run-org-tests.sh <alias>` | `scripts/org/release-gate.sh` (runs `run-org-tests.sh <alias> --release` per org) |
| Deploy | Packages unchanged since the last deploy to that org are skipped | Every package |
| Tests | Changed and affected test classes, plus the `critical=true` classes | Every test class in the commit's source |
| Coverage floor | No | Yes |
| Status description | Starts "Incremental:" | Starts "Release:" |

Run the gate from a clean, detached worktree at the pushed head.

**Status rules.**

- **It belongs to one commit.** A new push has no status until the gate runs again.
- **It refuses a dirty working tree** and **an unpushed commit**, checked before deploying.
- **A success never hides another org's failure.** Before posting success, the script reads the
  newest `Org tests (local)` status on the commit; if it is a failure naming a different org, it
  posts nothing and prints "Held". A failure always posts.

**Both gates probe the Error Log after the deploy.** `scripts/org/probe-error-log.sh` publishes
one Info entry through `ErrorLogger`, waits up to two minutes for its `Error_Log__c` row and
deletes it. No row fails the gate before any test runs. The fix is to restart the subscription
(Setup, Platform Events, Error Log Event, Suspend then Resume, or deploy `ErrorLogEventTrigger`
Inactive then Active); redeploying it unchanged does not.

**Test classes run in parallel**, each as a user it creates. The few tests marked
`// runs-as: deploying user` share the running user, so they must not assign a permission set to
that user or save a file to its library (both collide across parallel classes), and they must
need no BarnCRM permission set, since the gate assigns none. A test that saves a receipt, letter
or logo file runs as `ReceiptTestDataFactory.issuer()`.

### The Incremental Gate

`scripts/org/run-org-tests.sh <alias>` deploys the checked-out commit with
`scripts/org/deploy-packages.sh`, then runs `sf apex run test --test-level RunSpecifiedTests` over
the classes `scripts/org/select-org-tests.py` picks for the changes since the merge base with
`origin/main` (`RELEVANT_BASE` to change it):

- every test class changed in that range;
- every test class whose `@IsTest(testFor=...)` names a changed class or trigger;
- every test class that mentions a changed class by name (comments ignored), including the users
  of a changed test utility such as `TestDataFactory`;
- every `critical=true` class;
- every test class that names changed metadata: a changed custom object or anything under it by
  API name (on a standard object, the field's API name); a permission set, group or custom
  permission by name; a flow by name and the object it starts on; a custom metadata record by
  type and record name. A test utility that names the metadata counts as changed, so a change to
  an admin permission set selects every test that runs as that admin.

The vendored rollup engine's tests are never selected. No coverage is checked. Results go to
`test-results/org-tests.json`. Jest is not part of the gate (`Static checks` runs it). To see what
a range selects without an org: `python3 scripts/org/select-org-tests.py <base> [<head>]`.
`--full-deploy` deploys every package even when unchanged.

The selection can miss a test that reaches changed code indirectly (a flow on a standard object,
a field read only through describe) and selects nothing for a changed label, layout or help text.
The `testFor` and `critical` annotations narrow the gap; the release gate closes it.

### The Release Gate

```
scripts/org/release-gate.sh [--multi-currency <alias>] [--analyzer-only]
```

1. It runs Code Analyzer over every package with the AppExchange selector and the Graph Engine
   (needs Java 11 or later) and stops on any High or Critical finding.
2. It runs `run-org-tests.sh <alias> --release` on each org in `RELEASE_ORGS` (one per shape: Sales
   Cloud, Person Accounts, Platform-only, NPSP), each from its own detached worktree under its own
   lock, with logs in `test-results/release-gate/`. It never creates an org: an alias not
   authenticated on the machine stops it before any deploy, so set `RELEASE_ORGS` to the orgs that
   exist and name a missing shape in the version notes. `--multi-currency <alias>` adds a
   multi-currency org (`config/scratch-defs/multi-currency.json`), once per version.
3. Then run the OWASP ZAP baseline scan (passive, Docker) on the test org's Site for the guest
   surfaces (Form Builder, Events public pages, Payments webhooks, Portal login):
   `scripts/org/zap-baseline.sh <site URL> [<form Id>] [<event Id>]`. A FAIL stops the version;
   each WARN is reviewed by a maintainer.

A release run deploys every package, runs every Apex test class in the commit's source (not every
test in the org, since another branch's deploy can leave its own test classes behind) and
excludes the vendored rollup engine's tests, which test the upstream project. `--release` is a
flag on purpose, so nobody runs the long gate for an increment by accident.

**Coverage floor.** Tests are enqueued with coverage on, polled every `TEST_POLL_SECONDS` (15) for
up to `TEST_WAIT_MINUTES` (90), fetched without coverage, and coverage is read from the org's
per-class totals (`ApexCodeCoverageAggregate`). Only Apex in the commit's source counts. The run
fails, with every test passed, when:

- total coverage is under `COVERAGE_TOTAL_FLOOR` (75%), or
- a class is under `COVERAGE_CLASS_FLOOR` (75%), unless `scripts/org/coverage-floor-exceptions.txt`
  lists it, in which case it may not fall below the figure there. Raise a figure when tests
  improve it, and remove the line once the class reaches 75% (the run says which have).

Per-class figures go to `test-results/coverage.tsv`.

### When a Run Fails

- **No results returned.** When `sf apex run test` returns no results and names
  `UNKNOWN_EXCEPTION` or a platform or network error (or is empty), the script waits
  `TEST_RETRY_WAIT_SECONDS` (300) and runs once more. A run with any result is never retried.
- **"sf CLI crashed, rerun", exit 3.** The CLI crashed, returned unreadable output, or the run was
  still going after `TEST_WAIT_MINUTES`. No status is posted. Rerun the gate.
- **`ALREADY_IN_PROCESS`, exit 3.** A test run is already in progress on that alias: wait for it
  or abort it, then rerun.
- **Every run fails at once with `UNKNOWN_EXCEPTION`.** The org's daily test class limit
  (`DailyAsyncApexTests` in `sf org list limits`) is used up. One class at a time still runs with
  `sf apex run test --synchronous`.
- **`DuplicateServiceTest.theStandardRuleForPeopleFindsIdenticalTwinsOnce` alone fails** on a
  change that does not touch duplicates: it depends on Salesforce's own matching service. Rerun.

While iterating, run one class with `sf apex run test --class-names <Class> --target-org <alias>`.

### After a Source Deploy: Run Setup

A source deploy runs no install handler, and `run-org-tests.sh` skips the setup steps
(`SOURCE_POST_INSTALL=0`) because the tests assume an org that has never saved BarnCRM Settings.
Before QA or UX testing on a gate org, run Core's setup, then each module's setup the org has
(the list is `SETUP_MODULES` in `deploy-packages.sh`, which runs the same block unless told not to):

```
echo 'CorePostInstall.runAsSourceDeploy();' | sf apex run -o <alias>
echo 'new GivingPostInstall().runSetup(UserInfo.getUserId());' | sf apex run -o <alias>
```

Until then the upgrade test cases in the Testing Guide cannot pass, and the nightly run is not
scheduled. It is safe to run twice. Do the same after deploying to any other org.

## Writing Apex Tests

### Tests Survive an Org's Own Customizations

Unmanaged, BarnCRM's tests are the org's local tests: they run beside the org's own validation
rules, required fields, duplicate rules, flows and other packages' triggers. The shared test data
handles what it can:

- **Duplicate rules:** `TestDataFactory.pastDuplicateRules(record)` saves past them.
- **Required fields:** the same call fills every custom field the org requires that the test left
  empty (`TestDataFactory.fillOrgRequiredFields`). Values the test set are kept; standard and
  `__pc` fields are left to the test.
- **Access:** tests run as a user they create (below).

**The rule:** a test class never inserts a bare `new Contact(...)` or `new Account(...)`. Build
records through the factories (`HouseholdTestDataFactory.newContact`, `newHousehold`,
`RelationshipTestDataFactory`, `AddressTestDataFactory`, `AccountKindsTestData.organization`), or
wrap a hand-built record in `TestDataFactory.person(...)`, `TestDataFactory.organization(...)` or
`TestDataFactory.household(...)`. A bare `new Contact(Id = ...)` that only updates a row is fine. A
construction that must stay raw (never saved, a test of the factory, a test of a raw insert)
carries `// factory-ok: reason` on its line. `check-test-data-factory.py` enforces this.

No test can handle an active validation rule, a required lookup field or an org's own failing
flow or trigger; the install guide and pre-check report those instead.

### Tests Run as a User They Create

From API version 67.0 a query or DML statement with no access mode runs in user mode, including
the plain `insert` and `[SELECT ...]` in a test. A test that runs as whoever deploys it passes only
where that person holds the BarnCRM permission sets. So every test is self-contained:

- Every `@IsTest` and `@TestSetup` method runs its body inside `System.runAs(TestUsers.admin())`
  in Core, or `System.runAs(TestUsers.adminWith('<Module>_Admin'))` in a module (for example
  `Fundraising_Admin`). `TestUsers` (Core, `@IsTest`, namespace accessible) creates a user on the test
  profile and assigns the packaged permission sets by bare name; `withPermissionSets(names)` takes
  any other list. It keeps one user per list of sets per transaction and finds a `@TestSetup`
  user again in each test method.
- A class whose test methods use a `TestUsers` user in more than one method creates it once in a
  `@TestSetup` (a method whose body is just `TestUsers.admin();` needs no `runAs`).
- A Core test whose code calls into installed modules runs as
  `TestUsers.adminWithInstalledModules()`.
- The test profile holds no BarnCRM permission (Minimum Access - Salesforce, or the first
  Salesforce license profile without Modify All Data or View Setup). A least-privilege test builds
  its own user with `TestDataFactory.createUser` on the Standard User profile, inside the outer
  `runAs`.
- A packaged permission set loses its standard object, standard field and user permissions.
  `StandardAccessNeeds` (generated) mirrors them per set, and every `TestUsers` builder
  grants them from a permission set built in the test. `TestUsers.grantStandardAccess(user, sets)`
  and `grantRoleStandardAccess(user, role)` do the same for a user assigned sets by hand;
  `grantAccess(user, entries)` gives access no set declares; `withCopyWithoutFields(name, set, fields)`
  gives a copy of a set without some fields, for a test about missing field access.
- `TestUsers` also grants Read (and Edit where allowed) on every permissionable standard account
  and contact field to `admin()`, `adminWith`, `withPermissionSets`, `onRunningProfileWith` and
  `TestDataFactory.createUser` users, because a real org's profile may hide some. The
  `standardUser*` helpers, `minimumAccessUserWith` and `peopleReaderWith` never get it.
- `onRunningProfileWith` keeps the running user's profile, only for tests that need the org's own
  standard access; never for a test about a missing BarnCRM permission.
- Test data the user's access does not cover (tasks, files, users, assignments) is written
  `as system` and read back `WITH SYSTEM_MODE`, unless the access is what the test proves.
- No user holds the Household record type, so test data inserts households with
  `Database.insert(household, AccessLevel.SYSTEM_MODE)`; a test of what a person may create uses
  `HouseholdTestDataFactory.insertHouseholds`.
- Users and permission set assignments are setup objects: create more people inside a nested
  `System.runAs(new User(Id = UserInfo.getUserId()))`.
- A test that touches no data and no permission-dependent code (a parser, an in-memory
  calculation) may run as the deploying user and says so with
  `// runs-as: deploying user (reason)` above the class or inside the method.

The gate assigns no permission set, so run it as a user who holds none of the BarnCRM permission
sets, to see what a subscriber's administrator would see.

### Relevant Tests

A name match finds tests that call a changed class directly, not a test that reaches it through a
trigger, the automation registry or `Type.forName`. Every test class carries one of two class-level
parameters:

- `@IsTest(testFor='ApexClass:HouseholdService, ApexClass:HouseholdMergeService')` selects the class
  whenever a named class (or `ApexTrigger:Name`) changed. Name the classes the test exercises, not
  every class it passes through.
- `@IsTest(critical=true)` runs the class on every incremental gate. One smoke test per core path
  carries it (`SettingsControllerTest`, `HouseholdServiceTest`, `GiftRealTimeRollupTest`,
  `ImportProcessorBatchTest`, `FindControllerTest`). Add another only for a path that must be
  proven on every change.

A test class no Apex change should select (a test of validation rules or of a test utility) is
listed in `scripts/ci/test-relevance-cross-cutting.txt` with its reason. Test utilities with no
test method are skipped.

## Deploys

`scripts/org/run-org-tests.sh` prints the days the org has left and its actual shape
(`scripts/org/report-org-shape.sh`), then deploys with `scripts/org/deploy-packages.sh <alias>
[--core-only] [--full]`.

**Stages.** Core goes first (its objects, then custom metadata, labels, static resources and custom
permissions, then Apex, flows, and everything that wires them together: permission sets, layouts,
FlexiPages, apps, tabs, quick actions, components), then the modules in dependency order
(`--core-only` leaves them out). A failed stage prints its component failures. The script fails
before the first stage if a folder under `packages/core/main/default` is in no stage.

**Setup steps after the deploy.** Once Core is in, the script runs
`CorePostInstall.runAsSourceDeploy()` (Core's install steps; safe on an org that already has
BarnCRM, which it treats as an upgrade). After the last stage it runs the rollup defaults, each
module's `runSetup` (`SETUP_MODULES`), `TabAccessService.requestSync()` and
`ModuleAccessSyncs.requestAll()`. `SOURCE_POST_INSTALL=0` skips the install and setup steps.

**Opaque failures.** An `UNKNOWN_EXCEPTION` with zero component errors usually means a file the
metadata API could not parse (for example custom metadata using an undeclared `xsd` prefix):
look for a malformed file before suspecting the platform. If none is found, quote the ErrorId to
Salesforce support. If the fault persists, run with `STAGE_PAUSE_SECONDS=15
DATA_MODEL_STAGES=per-object CONFIG_STAGES=separate MODULE_STAGES=separate`, split the stage that
failed narrower on what it carried (never another same-content split), and record what the run
showed in the script's header.

**Stalled Deploys.** Each stage is submitted with `--async` and polled every `POLL_SECONDS` (5). A
job still Pending with no start after `STALL_SECONDS` (300) is logged as `STALLED DEPLOY`,
cancelled and resubmitted once; a second stall fails the stage. A started job keeps the
`DEPLOY_WAIT_MINUTES` (30) limit. A report call is abandoned after `REPORT_TIMEOUT_SECONDS` (60); a
transient client error on a submit or report is retried, and after a submit error the newest
recent DeployRequest is followed so a stage never deploys twice. `REPORT_FAILURE_LIMIT` (20)
unreadable reports in a row fail the stage.

**Settings** (environment variables):

| Variable | Default | Effect |
| --- | --- | --- |
| `STAGE_PAUSE_SECONDS` | 0 | Pause between stages |
| `DATA_MODEL_STAGES` | `combined` | Core objects in one request, falling back to one object per stage on an opaque failure; `per-object` always splits |
| `CONFIG_STAGES` | `combined` | Core config in one request, with the same fallback; `separate` always splits |
| `MODULE_STAGES` | `combined` | Modules in one request, with the same fallback; `separate` deploys one per stage |
| `DEPLOY_SHOW_COMPONENTS` | 0 | 1 lists every deployed component after a successful stage |
| `DEPLOY_APEX_ALWAYS` | 1 | Deploy Apex even for an unchanged package (the release gate's coverage relies on it; the incremental gate passes 0) |
| `DEPLOY_STATE_DIR` | `~/.local/state/barncrm/deploy-state` | Where skip records live |
| `DEPLOY_FULL` | 0 | 1 deploys every package (`--full`, `run-org-tests.sh --full-deploy`) |
| `STRIP_APEX_INDENT` | 1 | 0 deploys the source as written |

**Skipping unchanged packages.** A package whose source matches what the last successful run put
in the same org is not deployed again.

- The record is one JSON file per org id in `DEPLOY_STATE_DIR`, outside every worktree, holding
  each package's git tree id, a fingerprint of `sfdx-project.json`, `.forceignore` and
  `scripts/org`, and the org's newest DeployRequest id.
- Any doubt means a full deploy: no or unreadable record, another org id, a changed fingerprint, a
  DeployRequest newer than the recorded one, uncommitted or untracked files under `packages/` or
  the deploy inputs, or `--full`.
- The record is deleted before the first stage and written only after every stage deployed.
- A change made by hand in Setup to packaged metadata is not detected: run with `--full-deploy` or
  delete the record.
- `deploy-packages.sh <alias> --adopt <deploy id>` keeps a record valid after a deploy that resent
  Apex already in the org from the same commit, when nothing else deployed in between.

### Release Destructive Manifest

A source deploy never deletes a component. Every release to a long-lived org (a test org, a
sandbox, an organization's own org) carries a destructive manifest for what was removed since the
version that org has:

```
python3 scripts/org/build-destructive-manifest.py <org's version> <release> \
  --packages core,nonprofit --out release-<version>/destructive
```

- Both versions are git refs. `--packages` names the packages the org has. A component that moved
  to another package is not removed.
- An org that does not sit on one version gets the union of the manifests from each version in use
  (a member an org never had is a warning, accepted by `--ignore-warnings`).
- It writes an empty `package.xml` and `destructiveChangesPost.xml` and prints the count per type.
  A removed record type (the Metadata API cannot delete one: deactivate and delete it in Setup) or
  a removed file of an unmapped type is printed instead, and makes the exit status 1.
- Deploy it with the release: add `--post-destructive-changes <dir>/destructiveChangesPost.xml
  --ignore-warnings` to `sf project deploy start`.
- Deploy it first, on its own (`sf project deploy start --manifest <dir>/package.xml
  --post-destructive-changes <dir>/destructiveChangesPost.xml --ignore-warnings`), when removed
  labels must free room before the release adds labels, or when a stale component would fail to
  compile against the release. A removed class that an old class the release changes still calls
  stays in the release deploy.
- Abort BarnCRM's scheduled jobs before a manifest deletes a schedulable class, and schedule them
  again after (`deploy-packages.sh` does this for its own deploys).
- Before QA, compare the org's `Setting_Definition__mdt` names with the repo's: a definition the
  repo lacks shows a setting nothing reads.
- Record the member count with the release.

**What a redeploy overwrites.** Each shipped component is replaced whole: an object's sharing
setting, record pages, layouts, list views, permission sets and groups, picklist values on shipped
fields, validation rules, labels, flow templates and shipped custom metadata records. Records,
saved BarnCRM Settings and the organization's own components are kept. The Admin Guide tells
administrators to clone a shipped component rather than edit it.

## Package Versions

### Creating Package Versions

BarnCRM ships as 2GP managed packages. This public repository keeps `namespace` empty in
`sfdx-project.json`, so it never creates a package version itself; package versions are built from
a separate build copy that sets the namespace. The rest of `sfdx-project.json` is shared by both:

- **Version numbers.** Every package starts at `1.0.0.NEXT` (`versionName` `v1.0`); a package moves
  to its own number once it ships a change the others do not.
- **Dependencies** name `<that package's major.minor.patch>.LATEST`. Raising a package's
  `versionNumber` means raising every pin on it; `check-namespace-readiness.py` fails until they
  match.
- **`postInstallScript`** names each package's InstallHandler class (`<Module>PostInstall`); the
  check fails when one is missing or names a class that is not one. An install handler runs at
  install and every upgrade, never throws (failures go to the Error Log), is safe to run twice
  and never changes what an administrator chose. A package holding several areas runs each
  area's own `<Area>PostInstall` from its handler, one area's failure never stopping the others,
  and each area records itself in Core's setup marker so Finish Setup can run it by name. An
  area whose setup is only the marker and its access sync ships no class: its handler calls
  `ModuleSetups.runDefault`, and Finish Setup runs the same for a catalog area with no class. Each
  package creates its own rollup definitions and Automation switch rows: Core installs first, so
  its handler skips rows whose objects are not in the org yet.
- **`definitionFile`** gives every build org the Enterprise shape
  (`config/scratch-defs/sales-cloud.json`); in the default build org a dependency with a
  post-install script fails to install.
- **`packageAliases`** is empty. `sf package create` prints a `0Ho` id per package; it also rewrites
  `sfdx-project.json`, dropping dependencies, post-install scripts and version numbers, so restore
  the file from git and paste only the ids. Ids are never invented: `create-versions.sh` refuses
  while one is missing and prints the command.
- **`ancestorVersion`** is set to `"HIGHEST"` on every package after the first promoted version; a
  managed upgrade needs it.
- **No component moves both ways between two packages in one version.** A subscriber upgrade
  cannot remove a component from one package while the other still holds it. A move goes one way
  per version.
- **Install tests run in an org without a namespace.** Create install test orgs from a checkout
  with the namespace empty and check `SELECT NamespacePrefix FROM Organization` returns null.
- **Packaged layouts never list `LogACall`, `NewTask` or `NewEvent`** (see
  `check-layout-standard-actions.py`).

**Less common metadata.** Confirm each row against the Salesforce Metadata Coverage Report (API
67.0, "Second-Generation Managed Packages") before the first `create-versions.sh` run; a type the
report does not mark fails at version create, not at deploy.

| Type (package) | Expected in 2GP managed | Notes |
| --- | --- | --- |
| `Group` (core, nonprofit) | No | Not shipped: `ProgramsSharing` and `PaymentsSharing` create their groups at install and in the nightly Role Access Check; tests make their own |
| `Queue` `Project_Requests` (projects) | No | Not shipped: the first install's job creates it (`ProjectRequestsQueue`); tests make their own |
| `PlatformEventSubscriberConfig` (core) | Yes | Names no running user, only the batch size |
| `Prompt`, 4 (core) | Yes | In-App Guidance prompts |
| `ExternalCredential` (core, admindata) | Yes | Principals are set per org after install; check the principal-access permission set entries survive packaging |
| `CustomNotificationType`, 4 (core, nonprofit, projects) | Yes | |
| `ContentAsset`, 15 (7 packages) | Yes | Check the asset still works after an upgrade replaces the file |
| `GlobalValueSet` (projects) | Yes | Values a subscriber adds stay; values an upgrade removes stay in the org |
| `ApexPage` `FormsPublic` (forms) | Yes | Its name gains the prefix (`barn__FormsPublic`): the Site setup step names it as the org shows it |
| `RemoteSiteSetting` (nonprofit) | Yes | A subscriber may deactivate it; the callout then fails with an Error Log entry |

**The script.** `scripts/packaging/create-versions.sh` builds one version of each chosen package in
dependency order (read from `sfdx-project.json` through `package-upgrade-helper.py`) from a staged
copy with Apex indentation removed. It prints the Dev Hub's `Package2VersionCreates` limit first,
refuses (exit 2) while the namespace is empty, a `0Ho` id is missing or too few creates are left,
and **never promotes**: promotion is permanent and the maintainer's decision, one
`sf package version promote` per version. It writes `<key> <04t id>` lines to
`test-results/package-versions/<run id>.txt`, the file `package-upgrade-test.sh --from/--to`
takes. It retries the "An unknown error occurred" dependency install failure, and only that one,
twice, five minutes apart. A stopped run resumes with `--start-at <key>`.

```
scripts/packaging/create-versions.sh --plan --devhub <devhub>        # no org, no Dev Hub
scripts/packaging/create-versions.sh --devhub <devhub> --packages nonprofit
```

`--no-code-coverage` skips the test run, but a version built that way can never be promoted.

### Package Install and Upgrade Test

`scripts/org/package-upgrade-test.sh` installs real package versions into new scratch orgs, one per
shape, and upgrades them. It needs the namespace, a Dev Hub linked to it and every package created;
until the namespace is set it exits 2 unless `--plan` is given.

**What one run does.** It reads the namespace, packages and dependency order from
`sfdx-project.json`, then:

1. Builds N-1 from `--from` and N from `--to` (each a git ref, built in a temporary worktree with
   `--code-coverage`), or reads `<package key> <04t>` lines from a file for either side.
2. For each shape (`--shapes platform,sales,npsp,npc`, default all four): creates a scratch org with
   `--no-namespace`, installs NPSP for `npsp` (`scripts/org/install-npsp.sh`), and installs N-1 in
   dependency order.
3. Checks N-1: installed versions, Org Checkup with no error finding, no Error Log row.
4. Loads sample data (`seed-sample-data.sh <alias> --namespace <ns>`) and records the counts.
5. Upgrades every package to N and checks again: versions, Org Checkup, Error Log, counts
   unchanged, and the smoke assertions in `scripts/org/package-upgrade-test/smoke-<package>.apex`
   (run as the admin, rolled back).
6. With `--uninstall-check[=<key>]` (default `nonprofit`; a module nothing chosen depends on): uninstalls that module and checks
   nothing of it remains and Org Checkup and the Core smoke assertion still pass.
7. Deletes each org unless `--keep-orgs`, and writes the report.

After a failed step the rest of that shape is skipped; the org is still deleted.

**Managed or unlocked** (`--type`, default `managed`, checked against `sf package list`):

| | N-1 from a git ref | N-1 from a `04t` file | Post-install |
| --- | --- | --- | --- |
| `managed` | Refused (a managed beta cannot be upgraded), unless `--promote-from` promotes each N-1 build: **permanent, needs the maintainer's approval**, and N must carry a higher version | Must be released versions | Each package's `postInstallScript` |
| `unlocked` | Unpromoted versions install in scratch orgs | Any versions | The script calls `<ns>.BarnInstallCheck.finishSetup('<Module>')` after every install and upgrade |

**Before it can run** (each a MISSING line in the readiness list `--plan` prints):

- The namespace set in `sfdx-project.json`, at `--from` and `--to` too.
- A Dev Hub linked to the namespace, named with `--devhub`, with every package created and its
  `0Ho` id in `packageAliases`.
- For a managed upgrade, `ancestorVersion` or `ancestorId` on every package.
- The Apex the checks call from anonymous Apex is `global`. The templates call only Core's
  `BarnInstallCheck` (`runHealthCheck()`, `loadSampleData()`, `finishSetup(packageKey)`); keep it to
  these three, since global signatures are permanent.
- `--yes-create-orgs`, the record that you meant to create one org per shape.
- Enough Dev Hub limits (`sf limits api display --target-org <devhub>`: `ActiveScratchOrgs`,
  `DailyScratchOrgs`, `Package2VersionCreates`); narrow with `--packages` or `--shapes`.
- The `npsp` shape needs verified NPSP ids in `install-npsp.sh`; the `npc` shape needs an entitled
  Dev Hub ([Scratch orgs](scratch-orgs.md)).

```
scripts/org/package-upgrade-test.sh --plan --from <ref> --to main --shapes platform,npc
scripts/org/package-upgrade-test.sh --devhub <devhub> --from released-n1.txt --to main \
  --yes-create-orgs --uninstall-check
scripts/org/package-upgrade-test.sh --devhub <devhub> --type unlocked --from <ref> --to main \
  --packages nonprofit --shapes platform --keep-orgs --yes-create-orgs
```

`--packages` takes package keys (folder names under `packages/`) and adds what they need.

**Reading the report.** `--report <dir>` (default `test-results/package-upgrade/<run id>`) gets
`summary.md` and `summary.json`: each step per shape with PASS, FAIL or SKIP, seconds and a detail;
`logs/<shape>-<step>.log` holds each step's sf JSON. Read the first FAIL in a shape. Exit 0 means
every step passed, 1 a step failed, 2 it refused to start. The script never prints an auth URL or
token. The checks by hand after an upgrade are in the Testing Guide,
[Installing](../testing-guide/installing.md).

### Tags, Version Ledger and Push Upgrades

**Tags.** Tag every published version on the commit it was built from as
`<package-dir>-v<version>` (for example `core-v1.0.0-1`) and push the tag. An unpublished version
gets no tag.

**Ledger.** Add a row to [Versions](../versions.md) in the change that publishes a version:
package, version, kind (Beta or Released), date and install link.

**What may go in a push upgrade.** Only a patch version that fixes a bug or a security issue, with:

- no new required field and no new validation rule on existing objects;
- no new permission requirement and no change to what a role can do;
- no changed default and no setting turned on or off;
- a post-install script safe to run unattended and twice (deletes nothing, changes no admin
  setting, reports problems to the Error Log instead of failing);
- no removed or renamed component a subscriber's customizations may use.

**Before pushing:** upgrade a sandbox with the previous version and sample data to the candidate
(`package-upgrade-test.sh`); open the pages the fix touches, Org Checkup and the Error Log; confirm
settings are unchanged; read the diff against the list above. Announce the change in plain words in
the [Version Notes](../version-notes.md) and the ledger at least seven days before the push (a
security fix may go sooner, announced at the same time).

### Global and Namespace-Accessible API

Once a managed version is promoted, a `global` signature can never be removed or changed, and an
`@NamespaceAccessible` one is what every other package compiles against. From the first promoted
version on, **deprecate for one release, never remove**: mark the member `@Deprecated` (`global`)
or say so in its doc comment, stop calling it, and keep it working. Keep the `global` surface
small: `BarnInstallCheck`, the invocable actions, the REST resources, `InboundGift` and
`InboundGiftResult`, and Rollup Builder's `RollupApi` and `RollupInstantTrigger`. Add
`@NamespaceAccessible` only where another package calls the member.

`check-api-surface.py` keeps every `global` and `@NamespaceAccessible` signature in
`scripts/ci/api-surface.txt` (`<package>/<file> | <signature>`). It fails when a snapshot line no
longer matches the source and when the source has a signature the snapshot lacks. For an addition,
run `python3 scripts/ci/check-api-surface.py --update` and commit the snapshot with the change; it
refuses while anything was removed. A removal the maintainer approves before the first promoted
version uses `--reset`, in the same pull request, so the reviewer sees each removed line. After
merging branches that each added signatures, run `--update` once on the batch branch.

`check-unused-namespace-accessible.py` warns, without failing, about each annotated member no other
package names (a module's `<Module>PostInstall` class and classes named in their own package's
strings or custom metadata count as used).

## Signing Off Commits (DCO)

BarnCRM uses the Developer Certificate of Origin. Every commit carries a `Signed-off-by:` trailer
certifying you have the right to submit it under the project's license.

```
git commit -s -m "Your commit message"
git rebase --signoff main && git push --force-with-lease   # sign off an existing branch
git config --global alias.ci "commit -s"                    # then use git ci
```

A `prepare-commit-msg` hook that appends the trailer works too. Merge commits are exempt (the job
passes `--no-merges`); every commit a merge brings in is still checked.

## Forks, Credentials and Pinned Actions

The workflow uses no repository secret and no org credential, so a fork gets the same
`Static checks` and `DCO sign-off check` as anyone. Only `Org tests (local)` needs someone to run
the gate on the pull request's head with their own Dev Hub and org.

Every third-party action in `.github/workflows/` is pinned to a full commit SHA with the release
tag in a trailing comment. Dependabot (`github-actions`, weekly) opens the pull requests that move
the pins; review each bump's diff. The one vendored third-party script, the QR code library
(`BarnQrCode.js`, listed in `NOTICE`), is reviewed once a year for a newer release and known
issues.
